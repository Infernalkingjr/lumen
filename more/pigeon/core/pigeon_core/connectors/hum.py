"""hum, the music player on this computer. Only looks, never plays or changes anything."""
import json
import os
import sqlite3
import subprocess
from contextlib import closing
from datetime import datetime
from pathlib import Path

from ..account import PigeonError
from .base import Connector, action

LIBRARY = Path.home() / ".local/share/hum/data/library.sqlite"
PLAYER = ("org.mpris.MediaPlayer2.hum", "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player")


class Hum(Connector):
    id, name, icon = "hum", "hum", "music_note"
    about = "What's playing, your playlists, likes and history."
    library = LIBRARY

    def connected(self):
        there = self.library.exists()
        return there, "" if there else "hum has no library here."

    def _ask(self, sql, *values):
        try:
            with closing(sqlite3.connect(f"{self.library.as_uri()}?mode=ro", uri=True, timeout=5)) as db:
                db.row_factory = sqlite3.Row
                return [dict(r) for r in db.execute(sql, values)]
        except sqlite3.Error:
            raise PigeonError("hum's library can't be read right now.") from None

    @staticmethod
    def _when(rows, key):
        for r in rows:
            stamp = r[key] / 1000 if r[key] > 1e11 else r[key]
            r[key] = datetime.fromtimestamp(stamp).strftime("%Y-%m-%dT%H:%M")
        return rows

    @staticmethod
    def _property(name):
        done = subprocess.run(["busctl", "--user", "--auto-start=no", "--json=short", "get-property", *PLAYER, name],
                              capture_output=True, text=True, timeout=5, env={**os.environ, "LC_ALL": "C"})
        return json.loads(done.stdout)["data"] if not done.returncode else None

    @action("What hum is playing now")
    def now(self):
        try:
            status, song = self._property("PlaybackStatus"), self._property("Metadata")
        except (OSError, ValueError, KeyError, subprocess.TimeoutExpired):
            status = song = None
        if not status:
            return {"open": False, "status": "hum isn't open"}
        song = {k: v.get("data") for k, v in (song or {}).items()}
        return {"open": True, "status": status.lower(), "title": song.get("xesam:title", ""), "artist": ", ".join(song.get("xesam:artist") or []),
                "album": song.get("xesam:album", "")}

    @action("Find songs in the library", words="part of a title, artist or album", limit="how many")
    def search(self, words: str, limit: int = 30):
        like = "%" + words.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"
        return self._ask("SELECT title, artist, album FROM tracks WHERE title || ' ' || artist || ' ' || album LIKE ? ESCAPE '\\' ORDER BY title LIMIT ?", like, limit)

    @action("The playlists")
    def playlists(self):
        return self._ask("SELECT p.name, count(t.track_id) AS songs FROM playlists p LEFT JOIN playlist_tracks t ON t.playlist_id = p.id GROUP BY p.id ORDER BY p.id")

    @action("The songs in one playlist", name="the playlist's name")
    def playlist(self, name: str):
        found = self._ask("SELECT id FROM playlists WHERE name = ? COLLATE NOCASE", name)
        if not found:
            raise PigeonError(f"hum has no playlist called {name}.")
        return self._ask("SELECT s.title, s.artist, s.album FROM playlist_tracks t JOIN tracks s ON s.id = t.track_id WHERE t.playlist_id = ? ORDER BY t.position", found[0]["id"])

    @action("Liked songs, newest first")
    def likes(self):
        return self._when(self._ask("SELECT s.title, s.artist, l.liked_at AS liked FROM likes l JOIN tracks s ON s.id = l.track_id ORDER BY l.liked_at DESC"), "liked")

    @action("What was played lately", limit="how many")
    def recent(self, limit: int = 20):
        return self._when(self._ask("SELECT s.title, s.artist, h.played_at AS played FROM history h JOIN tracks s ON s.id = h.track_id ORDER BY h.id DESC LIMIT ?", limit), "played")

    @action("The most played songs", days="how many days back; 0 for all time", limit="how many")
    def top(self, days: int = 30, limit: int = 15):
        newest = self._ask("SELECT max(played_at) AS t FROM history")[0]["t"] or 0
        unit = 1000 if newest > 1e11 else 1
        since = (datetime.now().timestamp() - days * 86400) * unit if days else 0
        return self._ask("SELECT s.title, s.artist, count(*) AS plays FROM history h JOIN tracks s ON s.id = h.track_id WHERE h.played_at >= ? "
                         "GROUP BY h.track_id ORDER BY plays DESC, s.title LIMIT ?", since, limit)
