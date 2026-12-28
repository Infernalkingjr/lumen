"""Files friends give each other: a taste file for a Blend, and shared playlists.

There is no account and no server; a file goes over by hand. Files from others are
not trusted: only the exact format below is read, in limited sizes, and all it can
hold is plain text and numbers. Song IDs, paths and links are never taken from one.

A shared playlist keeps, for each song, how often it was added or removed ("edit")
and moved ("moved"). When two people changed it apart from each other, the higher
number wins for each song, so everyone ends up with the same list in whatever order
the files are opened.
"""
import hashlib
import json
import os
import re
import unicodedata
import uuid
from pathlib import Path

import hum_browse
import hum_search
from hum_core import HumError

MAX_BYTES = 3 * 1024 ** 2
MAX_SONGS = 5000
MAX_TASTE = 200
TASTE_SONGS = 100
MAX_TEXT = 300
MAX_NAME = 60
MAX_COUNT = 1_000_000
MAX_PLACE = 2 ** 53
MAX_MS = 24 * 60 * 60 * 1000
GAP = 2 ** 20  # room between two songs for later ones
BLEND_SONGS = 40
LOOK_UP = 300  # songs looked up at most; the rest still play, only without a cover
FOREIGN = re.compile("[\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069\ufeff]")  # turn text around
NOT_OURS = "This isn't a file from hum, or it's damaged"


# ------------------------------------------------------------------ text


def clean(text, limit=MAX_TEXT):
    """Plain text on one line, without anything that could disguise it."""
    text = FOREIGN.sub("", str(text))
    text = "".join(
        " " if unicodedata.category(c) in ("Cc", "Cs", "Co", "Cn", "Zl", "Zp") else c
        for c in text
    )
    return " ".join(text.split())[:limit].strip()


def number(value, low, high):
    if type(value) is not int or not low <= value <= high:
        raise ValueError("not a fitting number")
    return value


def words(value, limit=MAX_TEXT, empty=False):
    if type(value) is not str or len(value) > limit * 4:
        raise ValueError("not a fitting text")
    value = clean(value, limit)
    if not value and not empty:
        raise ValueError("empty text")
    return value


def plain_song(track):
    return {
        "title": clean(track["title"]) or "Unknown",
        "artist": clean(track["artist"]) or "Unknown artist",
        "album": clean(track.get("album") or ""),
        "ms": min(max(int(track.get("duration_ms") or 0), 0), MAX_MS),
    }


def key_of(song):
    """The same for one song in everyone's file. "copy" is for one that's in twice."""
    title, artist = hum_search.song_key(song)
    return f"{title}\n{artist}\n{song.get('copy', 1)}"


# ------------------------------------------------------- reading a file


def _no_doubles(pairs):
    found = dict(pairs)
    if len(found) != len(pairs):
        raise ValueError("a name twice")
    return found


def _refuse(_text):
    raise ValueError("not a whole number")


def _exactly(value, *names):
    if type(value) is not dict or set(value) != set(names):
        raise ValueError("not the right fields")
    return value


def read(data):
    """What's in a file: {"kind": "taste", ...} or {"kind": "playlist", ...}."""
    if len(data) > MAX_BYTES:
        raise HumError("This file is too big to be from hum")
    try:
        found = json.loads(
            data.decode("utf-8"), object_pairs_hook=_no_doubles,
            parse_float=_refuse, parse_constant=_refuse,
        )
        if type(found) is dict and type(found.get("version")) is int and found["version"] > 1:
            raise HumError("This file is from a newer hum. Update hum to open it.")
        kind = found.get("hum") if type(found) is dict else None
        if kind == "taste":
            return _read_taste(found)
        if kind == "playlist":
            return _read_playlist(found)
    except (ValueError, TypeError, RecursionError):  # also wrong letters and wrong JSON
        pass
    raise HumError(NOT_OURS)


def read_file(path):
    path = Path(path)
    if not path.is_file():
        raise HumError("That isn't a file")
    try:
        with open(path, "rb") as file:
            return read(file.read(MAX_BYTES + 1))
    except OSError:
        raise HumError("Couldn't open that file")


def _songs(value, most, *more):
    if type(value) is not list or len(value) > most:
        raise ValueError("too many songs")
    for song in value:
        _exactly(song, "title", "artist", "album", "ms", *more)
        yield song, {
            "title": words(song["title"]), "artist": words(song["artist"]),
            "album": words(song["album"], empty=True), "ms": number(song["ms"], 0, MAX_MS),
        }


def _read_taste(found):
    _exactly(found, "hum", "version", "name", "songs")
    number(found["version"], 1, 1)
    return {
        "kind": "taste", "name": words(found["name"], MAX_NAME),
        "songs": [song for _raw, song in _songs(found["songs"], MAX_TASTE)],
    }


def _read_playlist(found):
    _exactly(found, "hum", "version", "id", "name", "name_edit", "songs")
    number(found["version"], 1, 1)
    if type(found["id"]) is not str or not re.fullmatch(r"[0-9a-f]{32}", found["id"]):
        raise ValueError("not an ID")
    songs = {}
    for raw, song in _songs(found["songs"], MAX_SONGS, "copy", "here", "edit", "place", "moved"):
        if type(raw["here"]) is not bool:
            raise ValueError("not yes or no")
        song.update(
            copy=number(raw["copy"], 1, MAX_SONGS), here=raw["here"],
            edit=number(raw["edit"], 1, MAX_COUNT), moved=number(raw["moved"], 1, MAX_COUNT),
            place=number(raw["place"], -MAX_PLACE, MAX_PLACE),
        )
        key = key_of(song)
        if key in songs:
            raise ValueError("a song twice")
        songs[key] = song
    return {
        "kind": "playlist", "id": found["id"], "name": words(found["name"], MAX_NAME),
        "name_edit": number(found["name_edit"], 1, MAX_COUNT), "songs": songs,
    }


# ------------------------------------------------------- writing a file


def _write(head, songs):
    """JSON with a line for each song, so it can be read before it's sent."""
    line = lambda value: json.dumps(value, ensure_ascii=False)  # noqa: E731
    top = "".join(f" {line(k)}: {line(v)},\n" for k, v in head.items())
    body = ",\n".join("  " + line(song) for song in songs)
    return "{\n" + top + ' "songs": [\n' + body + "\n ]\n}\n"


def write_taste(name, tracks):
    return _write(
        {"hum": "taste", "version": 1, "name": clean(name, MAX_NAME) or "A friend"},
        [plain_song(t) for t in tracks[:TASTE_SONGS]],
    )


def write_playlist(state):
    fields = ("title", "artist", "album", "ms", "copy", "here", "edit", "place", "moved")
    return _write(
        {"hum": "playlist", "version": 1, "id": state["id"], "name": state["name"],
         "name_edit": state["name_edit"]},
        [{f: song[f] for f in fields} for song in in_order(state["songs"], removed=True)],
    )


def save_file(path, text):
    if len(text.encode("utf-8")) > MAX_BYTES:
        raise HumError("That's too much for one file")
    path = Path(path)
    partial = path.with_name(f".{path.name}.{os.getpid()}.part")
    try:
        partial.write_text(text, encoding="utf-8")
        partial.replace(path)
    except OSError:
        partial.unlink(missing_ok=True)
        raise HumError("Couldn't save the file there")


def file_name(name, kind):
    safe = " ".join(re.sub(r"[^\w\s-]", "", name).split())[:40] or "hum"
    return f"{safe}.hum-{kind}.json"


# ----------------------------------------------------- shared playlists


def new_state(name):
    return {"id": uuid.uuid4().hex, "name": clean(name, MAX_NAME) or "Playlist",
            "name_edit": 1, "songs": {}}


def in_order(songs, removed=False):
    """The songs of a state from first to last."""
    kept = [(s["place"], key, s) for key, s in songs.items() if s["here"] or removed]
    return [song for _place, _key, song in sorted(kept, key=lambda k: k[:2])]


def _more(count):
    return min(count + 1, MAX_COUNT)


def _longest_rising(values):
    """The places in a list that form its longest rising run, the ones that can stay."""
    tails, tail_at, before = [], [], [None] * len(values)
    for i, value in enumerate(values):
        low, high = 0, len(tails)
        while low < high:
            half = (low + high) // 2
            if tails[half] < value:
                low = half + 1
            else:
                high = half
        before[i] = tail_at[low - 1] if low else None
        tails[low:low + 1], tail_at[low:low + 1] = [value], [i]
    keep, i = set(), tail_at[-1] if tail_at else None
    while i is not None:
        keep.add(i)
        i = before[i]
    return keep


def note_changes(state, name, tracks):
    """Brings a state up to date with the playlist as it is now. Each song's local
    copy is remembered as "track_id", which never goes into a file."""
    songs = {key: dict(song) for key, song in state["songs"].items()}
    state = {**state, "songs": songs}
    name = clean(name, MAX_NAME) or state["name"]
    if name != state["name"]:
        state["name"], state["name_edit"] = name, _more(state["name_edit"])
    ids = {t["id"] for t in tracks}
    known = {s["track_id"]: key for key, s in songs.items() if s.get("track_id") in ids}
    taken, order, back = set(known.values()), [], set()
    for track in tracks:
        key = known.get(track["id"])
        if key is None:
            song, copy = plain_song(track), 1
            while key_of({**song, "copy": copy}) in taken:
                copy += 1
            song["copy"] = copy
            key = key_of(song)
            taken.add(key)
            if key in songs:  # it was removed once
                songs[key]["track_id"] = track["id"]
            else:
                songs[key] = {**song, "here": True, "edit": 1, "moved": 0, "place": 0,
                              "track_id": track["id"]}
                back.add(key)
        if not songs[key]["here"]:
            songs[key].update(here=True, edit=_more(songs[key]["edit"]))
            back.add(key)
        order.append(key)
    present = set(order)
    for key, song in songs.items():
        if song["here"] and key not in present:
            song.update(here=False, edit=_more(song["edit"]))
    _place(songs, order, back)
    fit(songs)
    return state


def _place(songs, order, new):
    old = [key for key in order if key not in new]
    keep = _longest_rising([(songs[key]["place"], key) for key in old])
    stay = {old[i] for i in keep}

    def put(key, place):
        songs[key].update(place=place, moved=_more(songs[key]["moved"]))

    start = 0
    while start < len(order):
        if order[start] in stay:
            start += 1
            continue
        end = start
        while end < len(order) and order[end] not in stay:
            end += 1
        count = end - start
        low = songs[order[start - 1]]["place"] if start else None
        high = songs[order[end]]["place"] if end < len(order) else None
        if low is None:
            low = (high if high is not None else GAP * (count + 1)) - GAP * (count + 1)
        if high is None:
            high = low + GAP * (count + 1)
        step = (high - low) // (count + 1)
        if step < 1 or low < -MAX_PLACE or high > MAX_PLACE:
            for i, key in enumerate(order):  # no room left: number them all again
                put(key, (i + 1) * GAP)
            return
        for i in range(count):
            put(order[start + i], low + step * (i + 1))
        start = end


def fit(songs):
    """Forgets removed songs when there are too many for a file. They only matter to
    friends who still have them."""
    gone = sorted((s["edit"], key) for key, s in songs.items() if not s["here"])
    for _edit, key in gone[:max(len(songs) - MAX_SONGS, 0)]:
        del songs[key]


def merge(mine, theirs):
    """One state out of two. The same whichever comes first, and however often."""
    songs = {}
    for key in {*mine["songs"], *theirs["songs"]}:
        both = [s["songs"][key] for s in (mine, theirs) if key in s["songs"]]
        said = max(both, key=lambda s: (
            s["edit"], s["here"], s["title"], s["artist"], s["album"], s["ms"]))
        put = max(both, key=lambda s: (s["moved"], s["place"]))
        songs[key] = {**said, "place": put["place"], "moved": put["moved"]}
        songs[key].pop("track_id", None)
        if mine["songs"].get(key, {}).get("track_id"):
            songs[key]["track_id"] = mine["songs"][key]["track_id"]
    edit, name = max((s["name_edit"], s["name"]) for s in (mine, theirs))
    fit(songs)
    if len(songs) > MAX_SONGS:
        raise HumError(f"Together that's more than {MAX_SONGS} songs")
    return {"id": mine["id"], "name": name, "name_edit": edit, "songs": songs}


def differences(before, after):
    """What a merge changes: {"added", "removed", "moved", "name"}."""
    was = {k for k, s in before["songs"].items() if s["here"]}
    now = {k for k, s in after["songs"].items() if s["here"]}
    left = lambda state: [key_of(s) for s in in_order(state["songs"])  # noqa: E731
                          if key_of(s) in was & now]
    return {
        "added": [s for s in in_order(after["songs"]) if key_of(s) not in was],
        "removed": [s for s in in_order(before["songs"]) if key_of(s) not in now],
        "moved": left(before) != left(after),
        "name": after["name"] if after["name"] != before["name"] else None,
    }


# ---------------------------------------------------- songs from a file


def own_id(song):
    """An ID that can't belong to a song that is in the library already."""
    words = "\n".join((key_of(song), song["title"], song["artist"]))
    digest = hashlib.sha256(words.encode("utf-8", "replace")).hexdigest()
    return f"friend:{digest[:24]}"


def as_track(song):
    return {"id": own_id(song), "title": song["title"], "artist": song["artist"],
            "album": song["album"], "duration_ms": song["ms"]}


def look_up(songs):
    """Hum tracks for songs from a file, in order. A song no catalogue has keeps the
    file's words, like one from Spotify. Worker threads only."""
    tracks = [as_track(song) for song in songs]
    used, result = set(), []
    found = hum_browse._in_parallel(hum_browse.find_song, tracks[:LOOK_UP])
    for track, real in zip(tracks, found + [None] * len(tracks)):
        far = real and track["duration_ms"] and real["duration_ms"] and abs(
            real["duration_ms"] - track["duration_ms"]) > 10_000
        if real and not far and real["id"] not in used:
            track = real
        used.add(track["id"])
        result.append(track)
    return result


# ----------------------------------------------------------------- blend


def blend(mine, theirs, name):
    """(info, songs) out of both tastes: shared ones first in each round, then one of
    yours and one of theirs. Your own tracks keep their ID, theirs have none."""
    yours = {hum_search.song_key(t): t for t in reversed(mine)}
    friends = {hum_search.song_key(t): t for t in reversed(theirs)}
    artists = {k[1] for k in yours} & {k[1] for k in friends}
    shared = [yours[k] for k in map(hum_search.song_key, mine) if k in friends]

    def only(tracks, other):
        """Those the other doesn't have, artists you share first."""
        left = [t for t in tracks if hum_search.song_key(t) not in other]
        return sorted(left, key=lambda t: hum_search.song_key(t)[1] not in artists)

    piles = [list(dict.fromkeys(map(hum_search.song_key, pile))) for pile in
             (shared, only(mine, friends), only(theirs, yours))]
    chosen = []
    while any(piles) and len(chosen) < BLEND_SONGS:
        for pile in piles:
            if pile and len(chosen) < BLEND_SONGS:
                key = pile.pop(0)
                chosen.append(yours.get(key) or friends[key])
    same = len({hum_search.song_key(t) for t in shared})
    some = lambda n, word: f"{n} {word}" + ("" if n == 1 else "s")  # noqa: E731
    return {
        "id": f"blend:{hashlib.sha256(name.encode()).hexdigest()[:12]}",
        "title": f"You and {name}", "cover_url": None,
        "subtitle": f"{some(same, 'song')} and {some(len(artists), 'artist')} in common",
    }, chosen
