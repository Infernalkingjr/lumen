"""What Hum's library can do on top of hum_core: order, folders, taste, private session, daylist.

Everything is kept in tables of its own. The tables an older Hum knows are never
changed, so going back to an older version keeps working.
"""
import collections
import json
import random
import time

import hum_core
import hum_search
import hum_share

PARTS = {"morning": range(5, 11), "afternoon": range(11, 17), "evening": range(17, 22)}
NIGHT = (22, 23, 0, 1, 2, 3, 4)
DAYLIST_SONGS = 30
DAYLIST_LEAST = 8  # with fewer songs there is nothing to tell
DAYLIST_DAYS = 180
SAME_LENGTH_MS = 10_000


def day_part(hour):
    return next((name for name, hours in PARTS.items() if hour in hours), "night")


def part_hours(part):
    return tuple(PARTS.get(part, NIGHT))


def move(items, start, to):
    """Takes the item at start out and puts it at to, in place."""
    items.insert(to, items.pop(start))


def moved_index(index, start, to):
    """Where the item at index ends up when another one moves from start to to."""
    if index == start:
        return to
    if start < index <= to:
        return index - 1
    if to <= index < start:
        return index + 1
    return index


class Library(hum_core.Library):
    def __init__(self, path=None):
        super().__init__(path)
        self.db.executescript(
            """
            CREATE TABLE IF NOT EXISTS folders (
                id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
                closed INTEGER NOT NULL DEFAULT 0);
            CREATE TABLE IF NOT EXISTS folder_playlists (
                playlist_id INTEGER PRIMARY KEY
                    REFERENCES playlists(id) ON DELETE CASCADE,
                folder_id INTEGER NOT NULL REFERENCES folders(id) ON DELETE CASCADE);
            CREATE TABLE IF NOT EXISTS left_out (
                kind TEXT NOT NULL, item TEXT NOT NULL, PRIMARY KEY (kind, item));
            CREATE TABLE IF NOT EXISTS shared_playlists (
                playlist_id INTEGER PRIMARY KEY
                    REFERENCES playlists(id) ON DELETE CASCADE,
                share_id TEXT NOT NULL UNIQUE, state TEXT NOT NULL);
            CREATE TABLE IF NOT EXISTS song_credits (
                track_id TEXT PRIMARY KEY, data TEXT NOT NULL,
                fetched_at INTEGER NOT NULL);
            """
        )
        self.db.commit()
        self.private = self.setting("private_session") == "1"

    # Private session
    def set_private(self, on):
        self.private = on
        self.set_setting("private_session", "1" if on else "0")

    def add_history(self, track):
        if not self.private:
            super().add_history(track)

    def save_progress(self, track, position, duration, finished=False):
        if not self.private:
            super().save_progress(track, position, duration, finished)

    def note_played(self, track):
        """Saves a song that starts playing. In a private session it would turn up
        in searches of the library, so only songs that are saved already are kept."""
        if not self.private:
            self.save_track(track)

    # Order
    def move_in_playlist(self, playlist_id, track_id, start, to):
        """Moves one song. Returns False if it isn't at start any more."""
        rows = self.db.execute(
            """SELECT track_id, position FROM playlist_tracks
               WHERE playlist_id = ? ORDER BY position""", (playlist_id,)
        ).fetchall()
        ids = [row["track_id"] for row in rows]
        if ids[start:start + 1] != [track_id] or not 0 <= to < len(ids):
            return False
        move(ids, start, to)
        now = {row["track_id"]: row["position"] for row in rows}
        self.db.executemany(
            "UPDATE playlist_tracks SET position = ? WHERE playlist_id = ? AND track_id = ?",
            [(place, playlist_id, i) for place, i in enumerate(ids) if now[i] != place],
        )
        self._commit()
        return True

    # Many songs at once
    def add_many(self, playlist_id, tracks):
        """Adds songs to the end of a playlist. Returns the ones that weren't in it."""
        there = self.playlist_ids(playlist_id)
        place = self.db.execute(
            "SELECT COALESCE(MAX(position), -1) FROM playlist_tracks WHERE playlist_id = ?",
            (playlist_id,),
        ).fetchone()[0]
        new = []
        with self.batch():
            for track in tracks:
                if track["id"] not in there:
                    there.add(track["id"])
                    new.append(track)
                    self.save_track(track)
            self.db.executemany(
                "INSERT INTO playlist_tracks VALUES (?, ?, ?)",
                [(playlist_id, t["id"], place + 1 + i) for i, t in enumerate(new)],
            )
        return new

    def remove_many(self, playlist_id, track_ids):
        with self.batch():
            self.db.executemany(
                "DELETE FROM playlist_tracks WHERE playlist_id = ? AND track_id = ?",
                [(playlist_id, i) for i in track_ids],
            )

    def like_many(self, tracks, liked):
        """Likes or unlikes songs. Ones that are liked already keep their place."""
        done = self.liked_ids()
        with self.batch():
            for track in reversed(tracks):
                if (track["id"] in done) != liked:
                    self.set_liked(track, liked)

    def liked_ids(self):
        return {r[0] for r in self.db.execute("SELECT track_id FROM likes")}

    def playlist_ids(self, playlist_id):
        return {r[0] for r in self.db.execute(
            "SELECT track_id FROM playlist_tracks WHERE playlist_id = ?", (playlist_id,)
        )}

    def already_in(self, playlist_id, tracks):
        """(songs that are in the playlist, songs that are in it as another copy).

        Catalogues give one song different IDs, so title, artist and length decide."""
        there, same, copies = {}, [], []
        ids = set()
        for row in self.playlist_tracks(playlist_id):
            ids.add(row["id"])
            there.setdefault(hum_search.song_key(row), []).append(row["duration_ms"])
        for track in tracks:
            if track["id"] in ids:
                same.append(track)
            elif any(
                not length or not track["duration_ms"]
                or abs(length - track["duration_ms"]) <= SAME_LENGTH_MS
                for length in there.get(hum_search.song_key(track), ())
            ):
                copies.append(track)
        return same, copies

    # Folders
    def folders(self):
        return [dict(r) for r in self.db.execute(
            "SELECT id, name, closed FROM folders ORDER BY name COLLATE NOCASE, id"
        )]

    def folder_of(self):
        """{playlist id: folder id} for the playlists that are in one."""
        return dict(self.db.execute(
            "SELECT playlist_id, folder_id FROM folder_playlists"
        ).fetchall())

    def create_folder(self, name):
        cursor = self.db.execute("INSERT INTO folders (name) VALUES (?)", (name,))
        self._commit()
        return cursor.lastrowid

    def rename_folder(self, folder_id, name):
        self.db.execute("UPDATE folders SET name = ? WHERE id = ?", (name, folder_id))
        self._commit()

    def close_folder(self, folder_id, closed):
        self.db.execute("UPDATE folders SET closed = ? WHERE id = ?", (int(closed), folder_id))
        self._commit()

    def delete_folder(self, folder_id):
        """Its playlists stay; they are just not in a folder any more."""
        self.db.execute("DELETE FROM folders WHERE id = ?", (folder_id,))
        self._commit()

    def put_in_folder(self, playlist_id, folder_id):
        """folder_id None takes the playlist out of its folder."""
        self.db.execute("DELETE FROM folder_playlists WHERE playlist_id = ?", (playlist_id,))
        if folder_id is not None:
            self.db.execute(
                "INSERT INTO folder_playlists VALUES (?, ?)", (playlist_id, folder_id)
            )
        self._commit()

    # Taste
    LEFT_OUT = """(SELECT item FROM left_out WHERE kind = 'song' UNION
                   SELECT pt.track_id FROM playlist_tracks pt JOIN left_out o
                     ON o.kind = 'playlist' AND o.item = CAST(pt.playlist_id AS TEXT))"""

    def is_left_out(self, kind, item):
        return self.db.execute(
            "SELECT 1 FROM left_out WHERE kind = ? AND item = ?", (kind, str(item))
        ).fetchone() is not None

    def leave_out(self, kind, item, out):
        """kind is 'song' or 'playlist'. A playlist stands for the songs in it."""
        if out:
            self.db.execute("INSERT OR IGNORE INTO left_out VALUES (?, ?)", (kind, str(item)))
        else:
            self.db.execute(
                "DELETE FROM left_out WHERE kind = ? AND item = ?", (kind, str(item))
            )
        self._commit()

    def left_out_ids(self):
        return {r[0] for r in self.db.execute(f"SELECT * FROM {self.LEFT_OUT}")}

    def delete_playlist(self, playlist_id):
        super().delete_playlist(playlist_id)
        self.leave_out("playlist", playlist_id, False)

    def top_artists(self, limit=6):
        """As before, without the songs left out of your taste."""
        plays, ids = collections.Counter(), {}
        for row in self.db.execute(
            f"""SELECT t.artist, t.artist_id, h.plays FROM tracks t
                JOIN (SELECT track_id, COUNT(*) AS plays, MIN(id) AS first
                      FROM history GROUP BY track_id) h ON h.track_id = t.id
                WHERE t.id NOT IN {self.LEFT_OUT} ORDER BY h.first"""
        ):
            name = hum_core.first_artist(row["artist"])
            plays[name] += row["plays"]
            if row["artist_id"]:
                ids[name] = row["artist_id"]
        top = []
        for name, count in plays.most_common(limit):
            known = None if ids.get(name) else self.artist_named(name)
            top.append({
                "id": ids.get(name) or (known["id"] if known else None),
                "name": name, "plays": count,
            })
        return top

    def most_played(self, limit=10):
        return self._tracks(
            f"""SELECT t.*, COUNT(h.id) AS plays FROM tracks t
                JOIN history h ON h.track_id = t.id
                WHERE t.id NOT IN {self.LEFT_OUT}
                GROUP BY t.id ORDER BY plays DESC, MAX(h.played_at) DESC LIMIT ?""",
            (limit,),
        )

    def favourites(self, limit):
        """The songs that say most about your taste: plays, and a bit for a like."""
        return self._tracks(
            f"""SELECT t.*, COALESCE(h.plays, 0) + (l.track_id IS NOT NULL) * 3 AS score
                FROM tracks t
                LEFT JOIN (SELECT track_id, COUNT(*) AS plays FROM history
                           GROUP BY track_id) h ON h.track_id = t.id
                LEFT JOIN likes l ON l.track_id = t.id
                WHERE t.podcast_id IS NULL AND score > 0 AND t.id NOT IN {self.LEFT_OUT}
                ORDER BY score DESC, t.id LIMIT ?""",
            (limit,),
        )

    # Daylist
    def daylist(self, now=None):
        """A mix of what you usually play at this time of day, or None when you
        haven't played enough at these hours. The same until the next part of the day."""
        now = time.time() if now is None else now
        here = time.localtime(now)
        part = day_part(here.tm_hour)
        # After midnight it's still the same night.
        day = time.localtime(now - 5 * 3600)
        weekend = day.tm_wday >= 5
        hours = part_hours(part)
        # Only plays from before this part of the day began, so listening now
        # doesn't change the list under you.
        began = time.mktime((*day[:3], hours[0], 0, 0, 0, 0, -1))
        scores = collections.Counter()
        for track_id, played_at in self.db.execute(
            f"""SELECT track_id, played_at FROM history
                WHERE played_at BETWEEN ? AND ?
                  AND CAST(strftime('%H', played_at, 'unixepoch', 'localtime') AS INTEGER)
                      IN ({','.join(map(str, hours))})
                  AND track_id NOT IN {self.LEFT_OUT}""",
            (int(began - DAYLIST_DAYS * 86400), int(began)),
        ):
            age = (began - played_at) / 86400
            same_kind = (time.localtime(played_at - 5 * 3600).tm_wday >= 5) == weekend
            scores[track_id] += 0.5 ** (age / 45) * (1.5 if same_kind else 1)
        if len(scores) < DAYLIST_LEAST:
            return None
        dice = random.Random(time.strftime("%Y-%m-%d", day) + part)
        order = sorted(scores, key=lambda i: (-scores[i] * dice.uniform(0.5, 1.5), i))
        tracks, per_artist = [], collections.Counter()
        found = {}
        for start in range(0, len(order), 500):
            ids = order[start:start + 500]
            found.update((t["id"], t) for t in self._tracks(
                f"SELECT * FROM tracks WHERE id IN ({','.join('?' * len(ids))})", ids
            ))
        for track_id in order:
            track = found.get(track_id)
            artist = track and hum_core.first_artist(track["artist"]).casefold()
            if track and per_artist[artist] < 4:
                per_artist[artist] += 1
                tracks.append(track)
                if len(tracks) == DAYLIST_SONGS:
                    break
        if len(tracks) < DAYLIST_LEAST:  # nearly all by one artist
            used = {t["id"] for t in tracks}
            tracks += [found[i] for i in order if i not in used][:DAYLIST_LEAST - len(tracks)]
        dice.shuffle(tracks)
        date = time.strftime("%Y%m%d", day)
        return {
            "id": f"daylist:{date}:{part}", "title": f"{time.strftime('%A', day)} {part}",
            "subtitle": "What you play at this time of day",
            "cover_url": tracks[0].get("cover_url"), "tracks": tracks,
        }

    # Shared playlists
    def shared_state(self, playlist_id):
        """What this playlist looks like to friends, with every change made since."""
        row = self.db.execute(
            "SELECT state FROM shared_playlists WHERE playlist_id = ?", (playlist_id,)
        ).fetchone()
        name = self.db.execute(
            "SELECT name FROM playlists WHERE id = ?", (playlist_id,)
        ).fetchone()["name"]
        state = json.loads(row["state"]) if row else hum_share.new_state(name)
        state = hum_share.note_changes(state, name, self.playlist_tracks(playlist_id))
        self.save_shared_state(playlist_id, state)
        return state

    def save_shared_state(self, playlist_id, state):
        self.db.execute(
            """INSERT INTO shared_playlists VALUES (?, ?, ?)
               ON CONFLICT(playlist_id) DO UPDATE SET state = excluded.state""",
            (playlist_id, state["id"], json.dumps(state)),
        )
        self._commit()

    def shared_playlist(self, share_id):
        """The playlist a friend's file belongs to, or None for a new one."""
        row = self.db.execute(
            "SELECT playlist_id FROM shared_playlists WHERE share_id = ?", (share_id,)
        ).fetchone()
        return row["playlist_id"] if row else None

    def saved_copies(self, songs):
        """{key: track} for the songs of a file that you have already."""
        wanted = {hum_search.song_key(song) for song in songs}
        have = {}
        for row in self._tracks(
            f"""SELECT * FROM tracks WHERE podcast_id IS NULL AND id IN {self.YOURS}
                ORDER BY id IN (SELECT track_id FROM likes) DESC,
                         id IN (SELECT track_id FROM downloads) DESC, id"""
        ):
            key = hum_search.song_key(row)
            if key in wanted:
                have.setdefault(key, []).append(row)
        found = {}
        for song in songs:
            for row in have.get(hum_search.song_key(song), ()):
                if (not song["ms"] or not row["duration_ms"]
                        or abs(row["duration_ms"] - song["ms"]) <= SAME_LENGTH_MS):
                    found[hum_share.key_of(song)] = row
                    break
        return found

    def apply_shared(self, playlist_id, state, tracks):
        """Makes a playlist (None for a new one) match a state. tracks has a Hum track
        for the key of every song that isn't in the playlist yet. Returns its ID."""
        songs = hum_share.in_order(state["songs"])
        with self.batch():
            if playlist_id is None:
                playlist_id = self.create_playlist(state["name"])
            name = next(p["name"] for p in self.playlists() if p["id"] == playlist_id)
            if hum_share.clean(name, hum_share.MAX_NAME) != state["name"]:
                self.rename_playlist(playlist_id, state["name"])
            there, used, order = self.playlist_ids(playlist_id), set(), []
            used.update(s["track_id"] for s in songs if s.get("track_id") in there)
            for song in songs:
                if song.get("track_id") not in there:
                    track = tracks.get(hum_share.key_of(song)) or hum_share.as_track(song)
                    if track["id"] in used:
                        track = hum_share.as_track(song)
                    self.save_track(track)
                    used.add(track["id"])
                    song["track_id"] = track["id"]
                order.append(song["track_id"])
            self.db.execute("DELETE FROM playlist_tracks WHERE playlist_id = ?", (playlist_id,))
            self.db.executemany(
                "INSERT INTO playlist_tracks VALUES (?, ?, ?)",
                [(playlist_id, i, place) for place, i in enumerate(order)],
            )
            self.save_shared_state(playlist_id, state)
        return playlist_id

    # Credits
    def saved_credits(self, track_id):
        row = self.db.execute(
            "SELECT data FROM song_credits WHERE track_id = ?", (track_id,)
        ).fetchone()
        return json.loads(row["data"]) if row else None

    def save_credits(self, track_id, data):
        self.db.execute(
            "INSERT OR REPLACE INTO song_credits VALUES (?, ?, ?)",
            (track_id, json.dumps(data), int(time.time())),
        )
        self._commit()
