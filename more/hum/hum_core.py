"""Hum core: local library, MusicBrainz search, audio lookup and playback."""
import collections
import contextlib
import errno
import functools
import glob
import http.client
import json
import os
import random
import re
import shutil
import socket
import sqlite3
import subprocess
import threading
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
import zlib
from pathlib import Path

import gi

gi.require_version("Gst", "1.0")
from gi.repository import Gst  # noqa: E402

APP_DIR = Path(__file__).resolve().parent
DATA_DIR = Path(os.environ.get("HUM_DATA_DIR", APP_DIR / "data"))
YTDLP = APP_DIR / "venv" / "bin" / "yt-dlp"
PIP = APP_DIR / "venv" / "bin" / "pip"
USER_AGENT = "Hum/0.1 (personal music player)"
SPOTUBE_DB = (
    Path.home() / ".var/app/com.github.KRTirtho.Spotube/data/spotube/db.sqlite"
)
# Tags that say nothing about how music sounds.
VAGUE_TAGS = {
    "seen live", "favorites", "favourites", "american", "british", "english",
    "usa", "uk", "male vocalists", "female vocalists", "singer-songwriter",
    "music", "good", "awesome", "soundcloud",
}
HOME_MAX_AGE_SECONDS = 12 * 60 * 60
FOLLOW_WEIGHT = 20
CACHE_DIR = DATA_DIR / "audio-cache"
CACHE_LIMIT_BYTES = 1024 ** 3
COVER_DIR = DATA_DIR / "covers"
DOWNLOAD_DIR = DATA_DIR / "downloads"
PLAYLIST_COVER_DIR = DATA_DIR / "playlist-covers"
COVER_RETRY_SECONDS = 7 * 24 * 60 * 60
# Words that usually mean a video is not the plain studio track.
UNWANTED = (
    "live", "cover", "remix", "karaoke", "instrumental", "sped up", "slowed",
    "reverb", "nightcore", "reaction", "tutorial", "lyrics explained",
)


# Everything a dropped connection or a cut-off answer can raise.
NET_ERRORS = (OSError, http.client.HTTPException, ValueError)


class HumError(Exception):
    """A failure with a message that is fit to show the user."""


class VideoGone(HumError):
    """This video can't be played any more, but another upload might."""


# ---------------------------------------------------------------- library


class Library:
    """SQLite store. Use from the main thread only."""

    def __init__(self, path=None):
        DATA_DIR.mkdir(parents=True, exist_ok=True)
        self.db = sqlite3.connect(path or DATA_DIR / "library.sqlite")
        self.db.row_factory = sqlite3.Row
        self._batches = 0
        self.db.executescript(
            """
            PRAGMA foreign_keys = ON;
            CREATE TABLE IF NOT EXISTS tracks (
                id TEXT PRIMARY KEY, title TEXT NOT NULL, artist TEXT NOT NULL,
                album TEXT NOT NULL DEFAULT '', duration_ms INTEGER NOT NULL DEFAULT 0,
                video_id TEXT);
            CREATE TABLE IF NOT EXISTS playlists (
                id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL);
            CREATE TABLE IF NOT EXISTS playlist_tracks (
                playlist_id INTEGER NOT NULL REFERENCES playlists(id) ON DELETE CASCADE,
                track_id TEXT NOT NULL REFERENCES tracks(id),
                position INTEGER NOT NULL,
                PRIMARY KEY (playlist_id, track_id));
            CREATE TABLE IF NOT EXISTS likes (
                track_id TEXT PRIMARY KEY REFERENCES tracks(id),
                liked_at INTEGER NOT NULL);
            CREATE TABLE IF NOT EXISTS history (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                track_id TEXT NOT NULL REFERENCES tracks(id),
                played_at INTEGER NOT NULL);
            CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT);
            CREATE TABLE IF NOT EXISTS artists (
                id TEXT PRIMARY KEY, name TEXT NOT NULL,
                detail TEXT NOT NULL DEFAULT '');
            CREATE TABLE IF NOT EXISTS follows (
                artist_id TEXT PRIMARY KEY REFERENCES artists(id),
                followed_at INTEGER NOT NULL);
            CREATE TABLE IF NOT EXISTS downloads (
                track_id TEXT PRIMARY KEY REFERENCES tracks(id),
                path TEXT NOT NULL, size INTEGER NOT NULL,
                downloaded_at INTEGER NOT NULL);
            CREATE TABLE IF NOT EXISTS podcasts (
                id TEXT PRIMARY KEY, name TEXT NOT NULL,
                author TEXT NOT NULL DEFAULT '', feed_url TEXT, cover_url TEXT,
                followed_at INTEGER NOT NULL);
            CREATE TABLE IF NOT EXISTS episode_progress (
                track_id TEXT PRIMARY KEY REFERENCES tracks(id),
                position REAL NOT NULL, duration REAL NOT NULL,
                finished INTEGER NOT NULL, updated_at INTEGER NOT NULL);
            """
        )
        columns = [row["name"] for row in self.db.execute("PRAGMA table_info(tracks)")]
        # audio_url and podcast_id are only set on podcast episodes.
        for column in ("artist_id", "cover_url", "audio_url", "podcast_id"):
            if column not in columns:
                self.db.execute(f"ALTER TABLE tracks ADD COLUMN {column} TEXT")
        self.db.commit()

    def _commit(self):
        if not self._batches:
            self.db.commit()

    @contextlib.contextmanager
    def batch(self):
        """Saves everything done inside it in one go. Every save waits for the
        disk, so a hundred songs saved one by one would freeze the window."""
        self._batches += 1
        try:
            yield
        finally:
            self._batches -= 1
            self._commit()

    def save_track(self, track):
        self.db.execute(
            """INSERT INTO tracks (id, title, artist, album, duration_ms, artist_id,
                                   cover_url, audio_url, podcast_id)
               VALUES (:id, :title, :artist, :album, :duration_ms, :artist_id,
                       :cover_url, :audio_url, :podcast_id)
               ON CONFLICT(id) DO UPDATE SET
                 title = excluded.title, artist = excluded.artist,
                 album = excluded.album,
                 duration_ms = MAX(tracks.duration_ms, excluded.duration_ms),
                 artist_id = COALESCE(excluded.artist_id, tracks.artist_id),
                 cover_url = COALESCE(excluded.cover_url, tracks.cover_url),
                 audio_url = COALESCE(excluded.audio_url, tracks.audio_url),
                 podcast_id = COALESCE(excluded.podcast_id, tracks.podcast_id)""",
            {"artist_id": None, "cover_url": None, "audio_url": None,
             "podcast_id": None, **track},
        )
        self._commit()

    def use_saved(self, songs, key):
        """Swaps search results for songs you already have, so hearts, downloads
        and play counts stay with one copy. key(track) says what counts as the same."""
        saved = {}
        for row in self._tracks(
            """SELECT t.* FROM tracks t WHERE t.podcast_id IS NULL
               ORDER BY t.id IN (SELECT track_id FROM likes) DESC,
                        t.id IN (SELECT track_id FROM downloads) DESC,
                        (SELECT COUNT(*) FROM history WHERE track_id = t.id) DESC"""
        ):
            saved.setdefault(key(row), []).append(row)
        result, used = [], set()
        for song in songs:
            for row in saved.get(key(song), []):
                lengths = row["duration_ms"], song["duration_ms"]
                if not all(lengths) or abs(lengths[0] - lengths[1]) <= 10_000:
                    song = {**song, **{k: v for k, v in row.items() if v}}
                    break
            if song["id"] not in used:
                used.add(song["id"])
                result.append(song)
        return result

    # Songs that are yours. The tracks table also holds ones that only passed by.
    YOURS = """(SELECT track_id FROM likes UNION SELECT track_id FROM playlist_tracks
                UNION SELECT track_id FROM downloads UNION SELECT track_id FROM history)"""

    def find(self, query, limit=8):
        """(songs, how many there are) among the ones you've played or saved that
        match every word, best match first."""
        words = fold(query).split()
        if not words:
            return [], 0
        start, found = " ".join(words), []
        for row in self.db.execute(
            f"""SELECT id, title, artist, album FROM tracks
                WHERE podcast_id IS NULL AND id IN {self.YOURS}"""
        ):
            title = fold(row["title"])
            everything = f"{title} {fold(row['artist'])} {fold(row['album'])}"
            if all(word in everything for word in words):
                found.append((
                    not title.startswith(start),
                    not all(word in title for word in words), row["id"],
                ))
        if not found:
            return [], 0
        plays = dict(self.db.execute(
            "SELECT track_id, COUNT(*) FROM history GROUP BY track_id"
        ).fetchall())
        found.sort(key=lambda f: (*f[:2], -plays.get(f[2], 0), f[2]))
        ids, tracks = [f[2] for f in found[:limit]], {}
        for start in range(0, len(ids), 500):  # SQLite takes only so many at once
            some = ids[start:start + 500]
            tracks.update((t["id"], t) for t in self._tracks(
                f"SELECT * FROM tracks WHERE id IN ({','.join('?' * len(some))})", some
            ))
        return [tracks[i] for i in ids], len(found)

    # Podcasts
    def followed_podcasts(self):
        return self._tracks("SELECT * FROM podcasts ORDER BY name COLLATE NOCASE")

    def is_following_podcast(self, podcast_id):
        return self.db.execute(
            "SELECT 1 FROM podcasts WHERE id = ?", (podcast_id,)
        ).fetchone() is not None

    def set_following_podcast(self, show, following):
        if following:
            self.db.execute(
                """INSERT OR REPLACE INTO podcasts
                   VALUES (:id, :name, :author, :feed_url, :cover_url, :now)""",
                {"author": "", "feed_url": None, "cover_url": None, **show,
                 "now": int(time.time())},
            )
        else:
            self.db.execute("DELETE FROM podcasts WHERE id = ?", (show["id"],))
        self._commit()

    def save_progress(self, track, position, duration, finished=False):
        """Remembers where you are in an episode."""
        finished = finished or bool(duration and position >= duration - 30)
        self.save_track(track)
        self.db.execute(
            "INSERT OR REPLACE INTO episode_progress VALUES (?, ?, ?, ?, ?)",
            (track["id"], position, duration, int(finished), int(time.time())),
        )
        self._commit()

    def progress(self, track_id):
        """{'position', 'duration', 'finished'} for an episode, or None."""
        row = self.db.execute(
            "SELECT * FROM episode_progress WHERE track_id = ?", (track_id,)
        ).fetchone()
        return dict(row) if row else None

    def forget_progress(self, track_id):
        self.db.execute("DELETE FROM episode_progress WHERE track_id = ?", (track_id,))
        self._commit()

    def last_episode(self, podcast_id):
        """The episode of a show you listened to most recently, or None."""
        found = self._tracks(
            """SELECT t.* FROM tracks t JOIN episode_progress p ON p.track_id = t.id
               WHERE t.podcast_id = ? ORDER BY p.updated_at DESC, p.rowid DESC LIMIT 1""",
            (podcast_id,),
        )
        return found[0] if found else None

    def unfinished_episodes(self, limit=8):
        return self._tracks(
            """SELECT t.* FROM tracks t JOIN episode_progress p ON p.track_id = t.id
               WHERE NOT p.finished ORDER BY p.updated_at DESC LIMIT ?""",
            (limit,),
        )

    # Artists
    def save_artist(self, artist):
        self.db.execute(
            """INSERT INTO artists (id, name, detail) VALUES (:id, :name, :detail)
               ON CONFLICT(id) DO UPDATE SET name = excluded.name,
                 detail = CASE WHEN excluded.detail != '' THEN excluded.detail
                          ELSE artists.detail END""",
            {"detail": "", **artist},
        )
        self._commit()

    def is_following(self, artist_id):
        return (
            self.db.execute(
                "SELECT 1 FROM follows WHERE artist_id = ?", (artist_id,)
            ).fetchone()
            is not None
        )

    def set_following(self, artist, following):
        if following:
            self.save_artist(artist)
            self.db.execute(
                "INSERT OR REPLACE INTO follows VALUES (?, ?)",
                (artist["id"], int(time.time())),
            )
        else:
            self.db.execute("DELETE FROM follows WHERE artist_id = ?", (artist["id"],))
        self._commit()

    def following(self):
        return [
            dict(row)
            for row in self.db.execute(
                """SELECT a.* FROM artists a JOIN follows f ON f.artist_id = a.id
                   ORDER BY a.name COLLATE NOCASE"""
            )
        ]

    def artist_named(self, name):
        row = self.db.execute(
            "SELECT * FROM artists WHERE name = ? COLLATE NOCASE", (name,)
        ).fetchone()
        return dict(row) if row else None

    def top_artists(self, limit=6):
        """Most played artists. A shared credit counts for its first artist."""
        plays = collections.Counter()
        ids = {}
        rows = self.db.execute(
            """SELECT t.artist, t.artist_id, h.plays FROM tracks t
               JOIN (SELECT track_id, COUNT(*) AS plays, MIN(id) AS first
                     FROM history GROUP BY track_id) h ON h.track_id = t.id
               ORDER BY h.first"""
        )
        for row in rows:
            name = first_artist(row["artist"])
            plays[name] += row["plays"]
            if row["artist_id"]:
                ids[name] = row["artist_id"]
        top = []
        for name, count in plays.most_common(limit):
            known = self.artist_named(name)
            artist_id = ids.get(name) or (known["id"] if known else None)
            top.append({"id": artist_id, "name": name, "plays": count})
        return top

    def known_artists(self):
        """Every artist you have played or saved, to leave out of discovery."""
        ids, names = set(), set()
        for row in self.db.execute(
            "SELECT artist, artist_id FROM tracks WHERE podcast_id IS NULL"
        ):
            names.update(n.strip().casefold() for n in row["artist"].split(","))
            if row["artist_id"]:
                ids.add(row["artist_id"])
        for row in self.db.execute(
            "SELECT a.id, a.name FROM artists a JOIN follows f ON f.artist_id = a.id"
        ):
            ids.add(row["id"])
            names.add(row["name"].casefold())
        return ids, names

    def most_played(self, limit=10):
        return self._tracks(
            """SELECT t.*, COUNT(h.id) AS plays FROM tracks t
               JOIN history h ON h.track_id = t.id
               GROUP BY t.id ORDER BY plays DESC, MAX(h.played_at) DESC LIMIT ?""",
            (limit,),
        )

    def track_by_artist(self, artist_id):
        rows = self._tracks("SELECT * FROM tracks WHERE artist_id = ? LIMIT 1", (artist_id,))
        return rows[0] if rows else None

    def video_id(self, track_id):
        row = self.db.execute(
            "SELECT video_id FROM tracks WHERE id = ?", (track_id,)
        ).fetchone()
        return row["video_id"] if row else None

    def set_video_id(self, track_id, video_id):
        self.db.execute(
            "UPDATE tracks SET video_id = ? WHERE id = ?", (video_id, track_id)
        )
        self._commit()

    # Likes
    def is_liked(self, track_id):
        return (
            self.db.execute(
                "SELECT 1 FROM likes WHERE track_id = ?", (track_id,)
            ).fetchone()
            is not None
        )

    def set_liked(self, track, liked):
        if liked:
            self.save_track(track)
            self.db.execute(
                "INSERT OR REPLACE INTO likes VALUES (?, ?)",
                (track["id"], int(time.time())),
            )
        else:
            self.db.execute("DELETE FROM likes WHERE track_id = ?", (track["id"],))
        self._commit()

    def liked(self):
        return self._tracks(
            """SELECT t.* FROM tracks t JOIN likes l ON l.track_id = t.id
               ORDER BY l.liked_at DESC, t.title"""
        )

    # Playlists
    def playlists(self):
        return [
            dict(r)
            for r in self.db.execute(
                """SELECT p.id, p.name, COUNT(pt.track_id) AS count
                   FROM playlists p
                   LEFT JOIN playlist_tracks pt ON pt.playlist_id = p.id
                   GROUP BY p.id ORDER BY p.name COLLATE NOCASE"""
            )
        ]

    def create_playlist(self, name):
        cursor = self.db.execute("INSERT INTO playlists (name) VALUES (?)", (name,))
        self._commit()
        return cursor.lastrowid

    def delete_playlist(self, playlist_id):
        self.db.execute("DELETE FROM playlists WHERE id = ?", (playlist_id,))
        self._commit()
        playlist_cover(playlist_id).unlink(missing_ok=True)

    def rename_playlist(self, playlist_id, name):
        self.db.execute("UPDATE playlists SET name = ? WHERE id = ?", (name, playlist_id))
        self._commit()

    def all_playlist_tracks(self):
        return self._tracks(
            """SELECT DISTINCT t.* FROM tracks t
               JOIN playlist_tracks pt ON pt.track_id = t.id"""
        )

    # Downloads
    def save_download(self, track, path):
        self.save_track(track)
        self.db.execute(
            "INSERT OR REPLACE INTO downloads VALUES (?, ?, ?, ?)",
            (track["id"], str(path), Path(path).stat().st_size, int(time.time())),
        )
        self._commit()

    def download_path(self, track_id):
        """The saved file for a song, or None. Forgets files deleted from disk."""
        row = self.db.execute(
            "SELECT path FROM downloads WHERE track_id = ?", (track_id,)
        ).fetchone()
        if row is None:
            return None
        if not Path(row["path"]).exists():
            self.forget_download(track_id)
            return None
        return Path(row["path"])

    def downloaded_ids(self):
        return {r[0] for r in self.db.execute("SELECT track_id FROM downloads")}

    def downloads(self):
        return self._tracks(
            """SELECT t.* FROM tracks t JOIN downloads d ON d.track_id = t.id
               ORDER BY d.downloaded_at DESC, t.title"""
        )

    def download_bytes(self):
        return self.db.execute("SELECT COALESCE(SUM(size), 0) FROM downloads").fetchone()[0]

    def forget_download(self, track_id):
        """Deletes a saved file, unless another song shares it."""
        row = self.db.execute(
            "SELECT path FROM downloads WHERE track_id = ?", (track_id,)
        ).fetchone()
        self.db.execute("DELETE FROM downloads WHERE track_id = ?", (track_id,))
        self._commit()
        if row and not self.db.execute(
            "SELECT 1 FROM downloads WHERE path = ?", (row["path"],)
        ).fetchone():
            Path(row["path"]).unlink(missing_ok=True)

    def forget_all_downloads(self):
        for track_id in self.downloaded_ids():
            self.forget_download(track_id)

    def clear_history(self):
        self.db.execute("DELETE FROM history")
        self._commit()

    def add_to_playlist(self, playlist_id, track):
        """Returns False if the track was already in the playlist."""
        self.save_track(track)
        position = self.db.execute(
            """SELECT COALESCE(MAX(position), -1) + 1 FROM playlist_tracks
               WHERE playlist_id = ?""",
            (playlist_id,),
        ).fetchone()[0]
        cursor = self.db.execute(
            "INSERT OR IGNORE INTO playlist_tracks VALUES (?, ?, ?)",
            (playlist_id, track["id"], position),
        )
        self._commit()
        return cursor.rowcount == 1

    def remove_from_playlist(self, playlist_id, track_id):
        self.db.execute(
            "DELETE FROM playlist_tracks WHERE playlist_id = ? AND track_id = ?",
            (playlist_id, track_id),
        )
        self._commit()

    def playlist_tracks(self, playlist_id):
        return self._tracks(
            """SELECT t.* FROM tracks t
               JOIN playlist_tracks pt ON pt.track_id = t.id
               WHERE pt.playlist_id = ? ORDER BY pt.position""",
            (playlist_id,),
        )

    # History
    def add_history(self, track):
        self.save_track(track)
        self.db.execute(
            "INSERT INTO history (track_id, played_at) VALUES (?, ?)",
            (track["id"], int(time.time())),
        )
        self._commit()

    def history(self, limit=200):
        return self._tracks(
            """SELECT t.* FROM tracks t JOIN history h ON h.track_id = t.id
               ORDER BY h.played_at DESC, h.id DESC LIMIT ?""",
            (limit,),
        )

    # Settings
    def setting(self, key, default=None):
        row = self.db.execute(
            "SELECT value FROM settings WHERE key = ?", (key,)
        ).fetchone()
        return row["value"] if row else default

    def set_setting(self, key, value):
        self.db.execute(
            "INSERT OR REPLACE INTO settings VALUES (?, ?)", (key, str(value))
        )
        self._commit()

    def import_spotube_history(self, source=SPOTUBE_DB):
        """Copies play history from Spotube once. Reads only its history table."""
        if self.setting("spotube_imported") or not Path(source).exists():
            return 0
        spotube = sqlite3.connect(f"file:{source}?mode=ro&immutable=1", uri=True)
        count = 0
        try:
            rows = spotube.execute(
                """SELECT created_at, data FROM history_table
                   WHERE type = 'track' ORDER BY created_at, id"""
            ).fetchall()
        finally:
            spotube.close()
        for played_at, raw in rows:
            try:
                data = json.loads(raw)
                credits = data.get("artists", [])
                artists = ", ".join(a["name"] for a in credits)
                track = {
                    "id": data["id"],
                    "title": data["name"],
                    "artist": artists,
                    "album": (data.get("album") or {}).get("name", ""),
                    "duration_ms": int(data.get("durationMs") or 0),
                    "artist_id": credits[0].get("id") if credits else None,
                }
            except (KeyError, TypeError, ValueError):
                continue
            self.db.execute(
                """INSERT OR IGNORE INTO tracks
                     (id, title, artist, album, duration_ms, artist_id)
                   VALUES (:id, :title, :artist, :album, :duration_ms, :artist_id)""",
                track,
            )
            self.db.execute(
                "INSERT INTO history (track_id, played_at) VALUES (?, ?)",
                (track["id"], played_at),
            )
            count += 1
        self._commit()
        self.set_setting("spotube_imported", 1)
        return count

    def _tracks(self, sql, params=()):
        return [dict(r) for r in self.db.execute(sql, params)]


# ----------------------------------------------------------------- search


_mb_lock = threading.Lock()
_mb_last_call = 0.0


@functools.lru_cache(maxsize=50_000)
def fold(text):
    """Lowercase without accents, so "beyonce" finds Beyoncé."""
    split = unicodedata.normalize("NFKD", text.casefold())
    return unicodedata.normalize(
        "NFC", "".join(c for c in split if not unicodedata.combining(c))
    )


def is_episode(track):
    return bool(track and track.get("podcast_id"))


OFFLINE = "There's no internet right now"


def cant_reach(service, error):
    """The error to show when a service doesn't answer. Names it only when the
    connection itself is fine."""
    reason = getattr(error, "reason", error)
    offline = getattr(reason, "errno", None) in (errno.ENETUNREACH, errno.ENETDOWN)
    if isinstance(reason, socket.gaierror):
        offline = True
        for host in ("musicbrainz.org", "api.deezer.com", "itunes.apple.com"):
            try:
                socket.getaddrinfo(host, 443)
                offline = False
                break
            except OSError:
                pass
    return HumError(OFFLINE if offline else f"Can't reach {service}")


def open_url(url, timeout=20):
    """urlopen for addresses that come from outside: web links only, never files."""
    if not str(url).lower().startswith(("http://", "https://")):
        raise HumError("That isn't a web address")
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    return urllib.request.urlopen(request, timeout=timeout)


def get_json(url, service):
    try:
        with open_url(url) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        raise HumError(f"{service} returned error {error.code}")
    except NET_ERRORS as error:
        raise cant_reach(service, error)


def apple_art(url):
    """Apple's artwork links carry their size; ask for one that fits Hum's tiles."""
    return re.sub(r"/\d+x\d+bb\.\w+$", "/300x300bb.jpg", url) if url else None


def first_artist(credit):
    """'a, b' or 'a feat. b' becomes 'a'."""
    return credit.split(",")[0].split(" feat. ")[0].strip()


def _mb_get(path, **params):
    """MusicBrainz allows about one request a second, shared across all threads."""
    global _mb_last_call
    params["fmt"] = "json"
    url = f"https://musicbrainz.org/ws/2/{path}?{urllib.parse.urlencode(params)}"
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with _mb_lock:
        for attempt in range(3):
            wait = 1.1 - (time.monotonic() - _mb_last_call)
            if wait > 0:
                time.sleep(wait)
            _mb_last_call = time.monotonic()
            try:
                with urllib.request.urlopen(request, timeout=15) as response:
                    return json.load(response)
            except urllib.error.HTTPError as error:
                if error.code == 503 and attempt < 2:
                    time.sleep(1.5)
                    continue
                raise HumError(f"MusicBrainz returned error {error.code}")
            except NET_ERRORS as error:
                raise cant_reach("MusicBrainz", error)
    raise HumError("MusicBrainz is busy, try again in a moment")


def _lb_get(path, **params):
    query = urllib.parse.urlencode(params, doseq=True)
    request = urllib.request.Request(
        f"https://api.listenbrainz.org/1/{path}?{query}",
        headers={"User-Agent": USER_AGENT},
    )
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=25) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            if error.code >= 500 and attempt < 2:
                time.sleep(2)
                continue
            raise HumError(f"ListenBrainz returned error {error.code}")
        except NET_ERRORS as error:
            raise cant_reach("ListenBrainz", error)
    raise HumError("ListenBrainz is busy, try again in a moment")


def _parse_recordings(items):
    tracks, seen = [], set()
    for item in items:
        credits = item.get("artist-credit", [])
        artist = "".join(
            credit.get("name", "") + credit.get("joinphrase", "") for credit in credits
        )
        key = (item.get("title", "").casefold(), artist.casefold())
        if key in seen:
            continue
        seen.add(key)
        releases = item.get("releases") or [{}]
        group = releases[0].get("release-group") or {}
        tracks.append(
            {
                "id": item["id"],
                "title": item.get("title", "Unknown"),
                "artist": artist or "Unknown artist",
                "album": releases[0].get("title", ""),
                "release_id": releases[0].get("id"),
                "group_id": group.get("id"),
                "duration_ms": item.get("length") or 0,
                "artist_id": (
                    credits[0].get("artist", {}).get("id") if credits else None
                ),
            }
        )
    return tracks


def _parse_artist(item):
    tags = [t["name"] for t in sorted(
        item.get("tags", []), key=lambda t: -t.get("count", 0)
    )][:3]
    parts = [item.get("disambiguation"), item.get("country"), ", ".join(tags)]
    return {
        "id": item["id"],
        "name": item.get("name", "Unknown artist"),
        "detail": "  ·  ".join(part for part in parts if part),
    }


def search(query):
    """Searches songs. Everything down to recommend() is safe on worker threads."""
    payload = _mb_get("recording", query=query, dismax="true", limit=40)
    return _parse_recordings(payload.get("recordings", []))


def search_artists(query, limit=6):
    payload = _mb_get("artist", query=query, dismax="true", limit=limit)
    return [_parse_artist(item) for item in payload.get("artists", [])]


def artist_tracks(artist_id, limit=100):
    payload = _mb_get("recording", query=f"arid:{artist_id}", limit=limit)
    tracks = _parse_recordings(payload.get("recordings", []))
    tracks.sort(key=lambda t: (t["album"].casefold(), t["title"].casefold()))
    return tracks


def find_artist(name):
    """Finds the artist with exactly this name, or None."""
    for artist in search_artists(name, limit=5):
        if artist["name"].casefold() == name.casefold():
            return artist
    return None


def artist_tags(artist_id):
    payload = _mb_get(f"artist/{artist_id}", inc="genres+tags")
    names = [g["name"] for g in payload.get("genres", [])]
    names += [t["name"] for t in payload.get("tags", [])]
    return [n for n in dict.fromkeys(names) if n not in VAGUE_TAGS]


def _songs_with_tags(tags, skip_ids, skip_names, count=15):
    """Songs carrying your tags, from artists you don't already know."""
    def lookup(wanted, operator):
        picks = _lb_get(
            "lb-radio/tags", tag=wanted, operator=operator,
            pop_begin=0, pop_end=100, count=100,
        )
        found = [p["recording_mbid"] for p in picks if p.get("recording_mbid")]
        random.shuffle(found)
        return found

    # Songs matching your two main tags together come first. They fit best, but
    # there can be few, so tags matched one at a time fill the rest.
    ids = lookup(tags[:2], "and") if len(tags) >= 2 else []
    if len(ids) < 50:
        ids += [i for i in lookup(tags[:3], "or") if i not in ids]
    if not ids:
        return []
    # ListenBrainz rejects large lookups, so ask in small batches. One failed
    # batch only costs a few songs.
    details, failure = {}, None
    for start in range(0, min(len(ids), 60), 20):
        try:
            details.update(
                _lb_get(
                    "metadata/recording",
                    recording_mbids=",".join(ids[start:start + 20]),
                    inc="artist release",
                )
            )
        except HumError as error:
            failure = error
    if not details and failure:
        raise failure
    tracks, per_artist = [], collections.Counter()
    for mbid in ids[:60]:
        info = details.get(mbid)
        if not info:
            continue
        artist = info.get("artist", {})
        name = artist.get("name") or ""
        credits = artist.get("artists") or [{}]
        artist_id = credits[0].get("artist_mbid")
        title = info.get("recording", {}).get("name")
        if not title or not name or artist_id in skip_ids:
            continue
        if first_artist(name).casefold() in skip_names or per_artist[name] >= 2:
            continue
        per_artist[name] += 1
        tracks.append(
            {
                "id": mbid,
                "title": title,
                "artist": name,
                "album": info.get("release", {}).get("name") or "",
                "release_id": (
                    info.get("release", {}).get("caa_release_mbid")
                    or info.get("release", {}).get("mbid")
                ),
                "duration_ms": info.get("recording", {}).get("length") or 0,
                "artist_id": artist_id,
            }
        )
        if len(tracks) >= count:
            break
    return tracks


def _artists_with_tags(tags, skip_ids, skip_names, count=8):
    def tag_query(wanted, joiner):
        return f" {joiner} ".join(
            'tag:"{}"'.format(t.replace('"', "")) for t in wanted
        )

    # Tags earlier in the list count for more, so a match on your main tag beats
    # a match on a broad one.
    points = {tag: len(tags) - index for index, tag in enumerate(tags)}
    queries = [tag_query(tags[:2], "AND")] if len(tags) >= 2 else []
    queries.append(tag_query(tags[:1], "AND"))
    scored, seen = [], set()
    for query in queries:
        payload = _mb_get("artist", query=query, limit=50)
        for item in payload.get("artists", []):
            name = item.get("name", "")
            if (item["id"] in seen or item["id"] in skip_ids
                    or name.casefold() in skip_names):
                continue
            seen.add(item["id"])
            score = sum(points.get(t["name"], 0) for t in item.get("tags", []))
            scored.append((score, random.random(), _parse_artist(item)))
        if len(scored) >= count * 2:
            break
    scored.sort(key=lambda entry: entry[:2], reverse=True)
    return [entry[2] for entry in scored[:count]]


def recommend(followed, top_artists, known_ids, known_names):
    """Builds Home from public data. A failed section never stops the others.

    MusicBrainz has no 'similar artists' data for many small artists, so taste
    comes from the genre tags of the artists you follow and play most.
    """
    result = {"tags": [], "followed": [], "tagged": [], "artists": [],
              "resolved": [], "errors": []}
    seeds = {a["id"]: a["name"] for a in followed}
    # How much each artist counts: plays for the ones you listen to, and a solid
    # fixed amount for a follow, so someone you just followed still matters.
    importance = {a["id"]: FOLLOW_WEIGHT for a in followed}
    for artist in top_artists[:5]:
        artist_id = artist["id"]
        if not artist_id:
            try:
                found = find_artist(artist["name"])
            except HumError as error:
                result["errors"].append(str(error))
                continue
            if not found:
                continue
            result["resolved"].append(found)
            artist_id = found["id"]
        seeds.setdefault(artist_id, artist["name"])
        importance[artist_id] = importance.get(artist_id, 0) + artist["plays"]

    weights = collections.Counter()
    for artist_id in list(seeds)[:8]:
        try:
            for rank, tag in enumerate(artist_tags(artist_id)[:6]):
                weights[tag] += (6 - rank) * importance.get(artist_id, 1)
        except HumError as error:
            result["errors"].append(str(error))
    tags = [tag for tag, _ in weights.most_common(3)]
    result["tags"] = tags

    tracks = []
    for artist in followed[:6]:
        try:
            songs = artist_tracks(artist["id"], limit=40)
            tracks += random.sample(songs, min(4, len(songs)))
        except HumError as error:
            result["errors"].append(str(error))
    random.shuffle(tracks)
    result["followed"] = tracks[:15]

    if tags:
        skip_ids = set(known_ids) | set(seeds)
        skip_names = set(known_names) | {n.casefold() for n in seeds.values()}
        try:
            result["tagged"] = _songs_with_tags(tags, skip_ids, skip_names)
        except HumError as error:
            result["errors"].append(str(error))
        try:
            result["artists"] = _artists_with_tags(tags, skip_ids, skip_names)
        except HumError as error:
            result["errors"].append(str(error))
    return result


# ------------------------------------------------------------------ covers


def cover_file(track):
    return COVER_DIR / f"{urllib.parse.quote(track['id'], safe='')}.jpg"


def _cover_urls(track):
    """Album art first; a video thumbnail is only the fallback."""
    urls = [track["cover_url"]] if track.get("cover_url") else []
    if track.get("group_id"):
        urls.append(f"https://coverartarchive.org/release-group/{track['group_id']}/front-250")
    if track.get("release_id"):
        urls.append(f"https://coverartarchive.org/release/{track['release_id']}/front-250")
    if track.get("video_id"):
        urls.append(f"https://i.ytimg.com/vi/{track['video_id']}/mqdefault.jpg")
    return urls


def _no_cover_known(path):
    missing = path.with_suffix(".none")
    return (
        missing.exists()
        and time.time() - missing.stat().st_mtime < COVER_RETRY_SECONDS
    )


def needs_cover_lookup(track):
    """True when finding the art takes a (rate limited) MusicBrainz request."""
    path = cover_file(track)
    return not (
        path.exists() or _no_cover_known(path)
        or track.get("cover_url") or track.get("group_id") or track.get("release_id")
    )


def with_cover_ids(track):
    """Adds the album IDs that cover art is filed under. When that can't be looked
    up right now, the song is marked so its cover isn't written off as missing."""
    try:
        payload = _mb_get(f"recording/{track['id']}", inc="releases+release-groups")
    except HumError:
        return {**track, "cover_unsure": True}
    release = (payload.get("releases") or [{}])[0]
    return {
        **track,
        "release_id": release.get("id"),
        "group_id": (release.get("release-group") or {}).get("id"),
    }


_album_locks = collections.defaultdict(threading.Lock)


def fetch_cover(track):
    """Returns the path of this song's cover, or None. Safe on worker threads.

    The archive can take ten seconds per image, so each album is fetched only once
    however many of its songs ask at the same time.
    """
    path = cover_file(track)
    if path.exists():
        return path
    if _no_cover_known(path):
        return None
    COVER_DIR.mkdir(parents=True, exist_ok=True)
    album = track.get("group_id") or track.get("release_id")
    if track.get("cover_url"):
        album = f"{zlib.crc32(track['cover_url'].encode()):08x}"
    if not album:
        return _download_cover(track, path)
    shared = COVER_DIR / f"album-{album}.jpg"
    with _album_locks[album]:
        if not shared.exists():
            if not _download_cover(track, shared):
                if _no_cover_known(shared):
                    path.with_suffix(".none").touch()
                return None
    shutil.copyfile(shared, path)
    return path


def _download_cover(track, path):
    unsure = track.get("cover_unsure", False)
    for url in _cover_urls(track):
        request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                data = response.read()
        except urllib.error.HTTPError as error:
            unsure = unsure or error.code == 429 or error.code >= 500
            continue
        except NET_ERRORS:
            return None  # offline: try again next time rather than remember a miss
        partial = path.with_suffix(f".{threading.get_ident()}.part")
        partial.write_bytes(data)
        partial.replace(path)
        return path
    if not unsure:
        path.with_suffix(".none").touch()
    return None


# ----------------------------------------------------------- audio lookup


# What yt-dlp says when a video itself is the problem, not the connection.
GONE = re.compile(
    r"video unavailable|video is not available|private video|video has been removed"
    r"|no longer available|account .*terminated|confirm your age", re.I
)


NO_ANSWER = re.compile(r"failed to resolve|name resolution|network is unreachable", re.I)


def _ytdlp(*args):
    if not YTDLP.exists():
        raise HumError("yt-dlp is missing from Hum's folder")
    command = [str(YTDLP), "--no-warnings", "--no-playlist"]
    # yt-dlp needs a JavaScript runtime to see every format. Apps started from
    # the desktop don't get nvm's PATH, so look there as well.
    nodes = sorted(glob.glob(str(Path.home() / ".nvm/versions/node/*/bin/node")))
    node = shutil.which("node") or (nodes[-1] if nodes else None)
    if node:
        command += ["--js-runtimes", f"node:{node}"]
    try:
        result = subprocess.run(
            command + list(args), capture_output=True, text=True, timeout=60
        )
    except subprocess.TimeoutExpired:
        raise HumError("YouTube took too long to answer")
    if result.returncode != 0:
        lines = result.stderr.strip().splitlines()
        detail = lines[-1] if lines else "unknown error"
        if NO_ANSWER.search(detail):
            raise HumError(OFFLINE)
        if GONE.search(detail) and "try again later" not in detail:
            raise VideoGone(f"Couldn't get audio: {detail[:160]}")
        raise HumError(f"Couldn't get audio: {detail[:160]}")
    return result.stdout


def pick_video(track, skip=()):
    """Finds the YouTube video that best matches a track, leaving out those in skip."""
    output = _ytdlp(
        "--flat-playlist",
        "--print", "%(id)s\t%(duration)s\t%(title)s",
        f"ytsearch5:{track['artist']} {track['title']} audio",
    )
    target = track["duration_ms"] / 1000
    wanted_title = track["title"].casefold()
    best, best_score = None, None
    for index, line in enumerate(output.splitlines()):
        parts = line.split("\t", 2)
        if len(parts) != 3:
            continue
        video_id, duration, title = parts
        if video_id in skip:
            continue
        try:
            difference = abs(float(duration) - target) if target else 0
        except ValueError:
            difference = 30
        lowered = title.casefold()
        unwanted = any(w in lowered and w not in wanted_title for w in UNWANTED)
        score = difference + index * 2 + (60 if unwanted else 0)
        if best_score is None or score < best_score:
            best, best_score = video_id, score
    if best is None:
        raise HumError(f"No audio found for {track['title']}")
    return best


def cached_audio(video_id):
    """Returns the cached file for a video, if there is a finished one."""
    for path in CACHE_DIR.glob(f"{glob.escape(video_id)}.*"):
        if path.suffix not in (".part", ".ytdl", ".temp", ".old"):
            return path
    return None


def fetch_audio(video_id, fresh=False):
    """Downloads a video's audio to the cache and returns the file's path.

    fresh replaces a cached file that wouldn't play, but only once the new one is here.
    """
    existing = cached_audio(video_id)
    if existing and fresh:
        aside = existing.with_name(existing.name + ".old")
        existing.replace(aside)
        try:
            path = fetch_audio(video_id)
        except BaseException:
            aside.replace(existing)
            raise
        aside.unlink(missing_ok=True)
        return path
    if existing:
        os.utime(existing)  # marks it recently used for prune_cache
        return existing
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    for tries_left in (2, 1, 0):
        try:
            output = _ytdlp(
                "-f", "bestaudio[acodec=opus]/bestaudio",
                "--no-simulate", "--no-progress", "--no-mtime",
                "-o", str(CACHE_DIR / "%(id)s.%(ext)s"),
                "--print", "after_move:filepath",
                f"https://www.youtube.com/watch?v={video_id}",
            )
            break
        except HumError as error:
            # YouTube refuses some links at random; asking again gets a new one.
            if not tries_left or "403" not in str(error):
                raise
            time.sleep(1)
    lines = output.strip().splitlines()
    if not lines or not Path(lines[-1]).exists():
        raise HumError("YouTube returned no audio")
    prune_cache(keep=Path(lines[-1]))
    return Path(lines[-1])


def find_audio(track, video_id=None, fresh=False):
    """Returns (video_id, path) for a song. Videos get taken down, so when the
    known one is gone this looks for another upload."""
    gone = set()
    while True:
        chosen = video_id if video_id and not gone else pick_video(track, gone)
        try:
            return chosen, fetch_audio(chosen, fresh)
        except VideoGone:
            gone.add(chosen)
            if len(gone) > 3:
                raise


def download_track(track, video_id=None):
    """Saves a song for offline listening. Returns (video_id, path).

    Downloads live apart from the audio cache, so pruning never removes them.
    """
    if is_episode(track):
        return None, _download_episode(track)
    video_id, source = find_audio(track, video_id)
    return video_id, keep_download(video_id, source)


def keep_download(video_id, source, replace=False):
    """Copies a cached song into downloads and returns the copy's path."""
    DOWNLOAD_DIR.mkdir(parents=True, exist_ok=True)
    target = DOWNLOAD_DIR / f"{video_id}{source.suffix}"
    if replace or not target.exists():
        partial = target.with_name(target.name + ".part")
        shutil.copyfile(source, partial)
        partial.replace(target)
    return target


def is_own_file(path):
    """Whether a download is a file the user picked, which must not be replaced."""
    return Path(path).name.startswith("own-")


def _download_episode(track):
    DOWNLOAD_DIR.mkdir(parents=True, exist_ok=True)
    suffix = Path(urllib.parse.urlparse(track["audio_url"]).path).suffix.lower()
    if suffix not in (".mp3", ".m4a", ".aac", ".ogg", ".opus", ".mp4"):
        suffix = ".mp3"
    target = DOWNLOAD_DIR / f"{track['id'].replace(':', '-')}{suffix}"
    partial = target.with_name(target.name + ".part")
    try:
        with open_url(track["audio_url"], timeout=30) as response:
            expected = int(response.headers.get("Content-Length") or 0)
            with open(partial, "wb") as file:
                shutil.copyfileobj(response, file, 256 * 1024)
        size = partial.stat().st_size
        if not size or (expected and size != expected):
            raise HumError("The episode's download was cut off")
        partial.replace(target)
    except (OSError, http.client.HTTPException) as error:
        raise HumError(f"Couldn't download the episode: {error}")
    finally:
        partial.unlink(missing_ok=True)
    return target


def import_audio(track, source):
    """Copies a file the user picked into downloads, to play for this song."""
    source = Path(source)
    if not source.is_file() or source.stat().st_size == 0:
        raise HumError("That file is empty or missing")
    DOWNLOAD_DIR.mkdir(parents=True, exist_ok=True)
    tag = f"{zlib.crc32(track['id'].encode()):08x}"
    target = DOWNLOAD_DIR / f"own-{tag}{source.suffix.lower()}"
    partial = target.with_name(target.name + ".part")
    shutil.copyfile(source, partial)
    partial.replace(target)
    return target


def folder_bytes(folder):
    if not folder.exists():
        return 0
    return sum(p.stat().st_size for p in folder.iterdir() if p.is_file())


def clear_cache():
    for path in CACHE_DIR.glob("*"):
        if path.is_file():
            path.unlink(missing_ok=True)


def playlist_cover(playlist_id):
    return PLAYLIST_COVER_DIR / f"{playlist_id}.png"


def prune_cache(keep=None):
    """Deletes the least recently played songs once the cache is over its limit."""
    if not CACHE_DIR.exists():
        return
    files = [p for p in CACHE_DIR.iterdir() if p.is_file()]
    total = sum(p.stat().st_size for p in files)
    for path in sorted(files, key=lambda p: p.stat().st_mtime):
        if total <= CACHE_LIMIT_BYTES:
            break
        if path != keep:
            total -= path.stat().st_size
            path.unlink(missing_ok=True)


def update_ytdlp():
    """Updates yt-dlp, the usual fix when playback stops working."""
    result = subprocess.run(
        [str(PIP), "install", "-q", "--disable-pip-version-check", "-U",
         "yt-dlp[default]"],
        capture_output=True, text=True, timeout=240,
    )
    if result.returncode != 0:
        raise HumError("Couldn't update yt-dlp")
    version = subprocess.run(
        [str(YTDLP), "--version"], capture_output=True, text=True, timeout=30
    )
    return version.stdout.strip()


# ----------------------------------------------------------------- player


class Player:
    """GStreamer audio player. Needs a running GLib main loop for its callbacks."""

    FLAG_AUDIO = 0x02
    FLAG_SOFT_VOLUME = 0x10

    def __init__(self, on_end, on_error):
        Gst.init(None)
        self.playing = False
        self.on_end = on_end
        self.on_error = on_error
        self.pipeline = Gst.ElementFactory.make("playbin", "player")
        if self.pipeline is None:
            raise HumError("GStreamer's playbin is missing")
        self.pipeline.set_property("flags", self.FLAG_AUDIO | self.FLAG_SOFT_VOLUME)
        # Play through external headphones (USB / Bluetooth) whenever they're plugged in
        self._sink = Gst.ElementFactory.make("pulsesink", "out")
        if self._sink is not None:
            self.pipeline.set_property("audio-sink", self._sink)
        self._build_bass_filter()
        bus = self.pipeline.get_bus()
        bus.add_signal_watch()
        bus.connect("message::eos", lambda *_: self.on_end())
        bus.connect("message::error", self._bus_error)

    def _bus_error(self, _bus, message):
        error, _debug = message.parse_error()
        position = self.position()
        self.playing = False
        self.pipeline.set_state(Gst.State.NULL)
        # The sound output failing says nothing about the song's file.
        output = self._sink is not None and message.src == self._sink
        self.on_error(error.message, output, position)

    @staticmethod
    def preferred_output():
        """The first external headphone output (USB or Bluetooth), or None for the system default."""
        try:
            out = subprocess.run(["pactl", "list", "short", "sinks"], capture_output=True,
                                 text=True, timeout=2).stdout
        except (OSError, subprocess.SubprocessError):
            return None
        names = [line.split("\t")[1] for line in out.splitlines() if line.count("\t") >= 1]
        for prefix in ("alsa_output.usb-", "bluez_output."):
            for name in names:
                if name.startswith(prefix):
                    return name
        return None

    def play_uri(self, uri, start=0.0):
        self.pipeline.set_state(Gst.State.NULL)
        if getattr(self, "_sink", None) is not None:
            self._sink.set_property("device", self.preferred_output())
        self.pipeline.set_property("uri", uri)
        self._anchor, self._anchor_pending = (0.0, 0.0), None
        self._pending_position = None
        if start or (getattr(self, "_layout", None) and self._rate() != 1.0):
            self._pending_position = start
        self.playing = True
        self.pipeline.set_state(Gst.State.PLAYING)

    def pause(self):
        self.playing = False
        self.pipeline.set_state(Gst.State.PAUSED)

    def resume(self):
        self.playing = True
        self.pipeline.set_state(Gst.State.PLAYING)

    def stop(self):
        self.playing = False
        self.pipeline.set_state(Gst.State.NULL)

    def starting(self):
        """Whether the song still has to jump to where it should start."""
        return self._pending_position is not None

    def is_playing(self):
        # Whether it's meant to be playing. GStreamer's own state dips to paused
        # during every seek, which would look like the user pausing.
        return self.playing

    def _resampling(self):
        layout = getattr(self, "_layout", None)
        return bool(layout and layout[0] == "resample")

    def _raw_position(self):
        ok, value = self.pipeline.query_position(Gst.Format.TIME)
        return value / Gst.SECOND if ok else 0.0

    def position(self):
        if not self._resampling():
            return self._raw_position()
        # The speed element reports stretched time, and not consistently across
        # seeks, so count song time from the last known point instead.
        if self._anchor_pending is not None:
            return self._anchor_pending
        song, raw = self._anchor
        return song + (self._raw_position() - raw) * self.effects["speed"]

    def duration(self):
        if self._resampling():
            # Ask upstream of the effects, where time isn't stretched.
            pad = self.pipeline.get_property("audio-filter").get_static_pad("sink")
            ok, value = pad.peer_query_duration(Gst.Format.TIME)
        else:
            ok, value = self.pipeline.query_duration(Gst.Format.TIME)
        return value / Gst.SECOND if ok and value > 0 else 0.0

    def seek(self, seconds):
        # A plain seek would reset the speed to 1x, so seek with the rate.
        self._apply_rate(seconds)

    def set_volume(self, value):
        self.pipeline.set_property("volume", value)

    def volume(self):
        return self.pipeline.get_property("volume")

    # ------------------------------------------------------ sound effects
    #
    # The effects run in a filter bin on playbin's "audio-filter", built from
    # only the parts in use, so normal playback goes through nothing at all.
    # Speed with the pitch kept uses scaletempo plus a playback-rate seek.
    # Speed with the pitch moving (the "nightcore"/"slowed" sound) uses the
    # speed element, which resamples properly; a rate seek without scaletempo
    # would leave it to the sound card sink, which skips and stutters.
    # playbin only takes a new bin while stopped, so a change in which parts
    # are needed restarts the song at the same spot.

    DEFAULT_EFFECTS = {
        "speed": 1.0, "keep_pitch": True, "bass": 0.0, "treble": 0.0,
        "reverb": 0.0, "karaoke": False,
    }
    # Equalizer bands: 29, 59, 119, 237, 474, 947, 1889, 3770, 7523, 15011 Hz.
    BASS_BANDS = ((0, 1.0), (1, 1.0), (2, 0.85), (3, 0.35))
    TREBLE_BANDS = ((6, 0.35), (7, 0.8), (8, 1.0), (9, 1.0))

    def _build_bass_filter(self):
        self.effects = dict(self.DEFAULT_EFFECTS)
        self._pending_position = None
        self._layout = None
        self._anchor = (0.0, 0.0)
        self._anchor_pending = None
        self.pipeline.get_bus().connect("message::async-done", self._prerolled)
        self.available = all(
            Gst.ElementFactory.find(name) for name in
            ("scaletempo", "speed", "equalizer-10bands", "audiokaraoke", "freeverb")
        )
        self._install_filter()

    def _wanted_layout(self):
        e = self.effects
        speed = None
        if abs(e["speed"] - 1.0) > 1e-6:
            speed = "tempo" if e["keep_pitch"] else "resample"
        return (speed, bool(e["bass"] or e["treble"]), e["karaoke"], e["reverb"] > 0)

    def _rate(self):
        return self.effects["speed"] if self._layout and self._layout[0] == "tempo" else 1.0

    def _install_filter(self):
        self._layout = self._wanted_layout()
        speed, eq, karaoke, reverb = self._layout
        self.equalizer = self.headroom = self.reverb = self.speeder = None
        extra = self._extra_elements()
        if not (extra or any(self._layout)) or not self.available:
            self.pipeline.set_property("audio-filter", None)
            return
        make = lambda name: Gst.ElementFactory.make(name, None)  # noqa: E731
        chain = [make("audioconvert"), *extra]
        if speed == "tempo":
            tempo = make("scaletempo")
            # Longer strides with more overlap sound smoother on music than the
            # speech-tuned defaults.
            tempo.set_property("stride", 60)
            tempo.set_property("overlap", 0.35)
            chain += [tempo, make("audioconvert")]
        elif speed == "resample":
            self.speeder = make("speed")
            chain += [self.speeder, make("audioconvert")]
        if eq:
            self.headroom = make("volume")
            self.equalizer = make("equalizer-10bands")
            chain += [self.headroom, self.equalizer]
        if karaoke:
            chain += [make("audiokaraoke")]
        if reverb:
            self.reverb = make("freeverb")
            chain += [make("audioconvert"), self.reverb]
        chain.append(make("audioconvert"))
        bin_ = Gst.Bin.new(None)
        for element in chain:
            bin_.add(element)
        for left, right in zip(chain, chain[1:]):
            left.link(right)
        bin_.add_pad(Gst.GhostPad.new("sink", chain[0].get_static_pad("sink")))
        bin_.add_pad(Gst.GhostPad.new("src", chain[-1].get_static_pad("src")))
        self.pipeline.set_property("audio-filter", bin_)
        self._apply_filter_settings()

    def _extra_elements(self):
        """What hum_mix's decks put before the effects."""
        return []

    def _apply_filter_settings(self):
        e = self.effects
        if self.speeder:
            self.speeder.set_property("speed", e["speed"])
        if self.equalizer:
            gains = [0.0] * 10
            for bands, db in ((self.BASS_BANDS, e["bass"]), (self.TREBLE_BANDS, e["treble"])):
                for band, share in bands:
                    gains[band] += db * share
            for band, gain in enumerate(gains):
                self.equalizer.set_property(f"band{band}", max(-24.0, min(12.0, gain)))
            # Turn everything down a little while boosting, or loud songs clip.
            boost = max(e["bass"], 0) * 0.6 + max(e["treble"], 0) * 0.4
            self.headroom.set_property("volume", 10 ** (-boost / 20))
        if self.reverb:
            self.reverb.set_property("level", e["reverb"] * 0.5)
            self.reverb.set_property("room-size", 0.4 + e["reverb"] * 0.4)
            self.reverb.set_property("damping", 0.5)

    def has_effects(self):
        return self.available

    def set_bass(self, db):
        self.set_effects(bass=db)

    def set_effects(self, **changes):
        """Change any of DEFAULT_EFFECTS' keys; takes effect right away."""
        if not self.available:
            return
        old_rate = self._rate()
        song_now = self.position()
        for key, value in changes.items():
            if key in ("bass", "treble"):
                value = max(-12.0, min(12.0, float(value)))
            elif key == "speed":
                value = max(0.5, min(2.0, float(value)))
            elif key == "reverb":
                value = max(0.0, min(1.0, float(value)))
            else:
                value = bool(value)
            self.effects[key] = value
        if self._wanted_layout() != self._layout:
            self._rebuild_while_playing(song_now)
            return
        self._apply_filter_settings()
        if self._resampling() and self._anchor_pending is None:
            self._anchor = (song_now, self._raw_position())
        if self._rate() != old_rate:
            self._apply_rate(self.position())

    def _rebuild_while_playing(self, position):
        _ok, state, _pending = self.pipeline.get_state(0)
        if state in (Gst.State.NULL, Gst.State.READY):
            self._install_filter()
            return
        # A song that hasn't jumped to its starting place yet still should.
        if self.starting():
            position = self._pending_position
        self.pipeline.set_state(Gst.State.NULL)
        self._install_filter()
        self._anchor, self._anchor_pending = (0.0, 0.0), None
        self._pending_position = position
        self.pipeline.set_state(Gst.State.PLAYING if self.playing else Gst.State.PAUSED)

    def _prerolled(self, *_):
        if self._anchor_pending is not None and self._pending_position is None:
            self._anchor = (self._anchor_pending, self._raw_position())
            self._anchor_pending = None
        # Only the first preroll of a new song or rebuilt bin; every seek also
        # ends in async-done, and re-seeking there would loop forever.
        position, self._pending_position = self._pending_position, None
        if position is not None:
            self._apply_rate(position)

    def _apply_rate(self, seconds):
        seconds = max(seconds, 0)
        if self._resampling():
            # The speed element maps a seek to (target × speed) in the song.
            self._anchor_pending = seconds
            self.pipeline.seek_simple(
                Gst.Format.TIME, Gst.SeekFlags.FLUSH | Gst.SeekFlags.ACCURATE,
                int(seconds / self.effects["speed"] * Gst.SECOND),
            )
            return
        self.pipeline.seek(
            self._rate(), Gst.Format.TIME,
            Gst.SeekFlags.FLUSH | Gst.SeekFlags.ACCURATE,
            Gst.SeekType.SET, int(seconds * Gst.SECOND),
            Gst.SeekType.NONE, -1,
        )
