"""Hum's song search: several catalogues at once, most popular songs first.

Deezer knows how popular each song is, Apple is strong where Deezer isn't
(K-pop, Korean and Japanese titles), and MusicBrainz lists the small artists
the other two miss. One of them being down never breaks search.
"""
import re
import threading
import time
import urllib.parse

import hum_core
from hum_core import HumError

WAIT_SECONDS = 20  # a slow catalogue is left out rather than waited for
MAX_SONGS = 30
FEATURING = re.compile(r"\s*[(\[](?:feat|ft|with)\b[^)\]]*[)\]]", re.I)
# Rarely what you meant, unless you typed the word yourself.
KNOCKOFFS = (
    "karaoke", "tribute", "cover", "remix", "sped up", "slowed", "nightcore",
    "instrumental", "8d audio", "lullaby", "workout", "made famous",
    "originally performed", "in the style of", "kidz bop", "bass boosted",
    "acoustic version", "live at", "(live", "phonk", "jersey club",
)


def plain(text):
    return "".join(c for c in text.casefold() if c.isalnum())


def song_key(track):
    """The same for one song however each catalogue writes it."""
    artist = re.split(r",|&| feat\.? | ft\.? | x ", track["artist"], flags=re.I)[0]
    title = FEATURING.sub("", track["title"])
    return plain(title) or title, plain(artist) or artist


def deezer_track(item):
    album = item.get("album") or {}
    return {
        "id": f"deezer:{item['id']}",
        "title": item.get("title") or "Unknown",
        "artist": (item.get("artist") or {}).get("name") or "Unknown artist",
        "album": album.get("title") or "",
        "duration_ms": int(item.get("duration") or 0) * 1000,
        "cover_url": album.get("cover_medium"),
    }


def deezer(query):
    params = urllib.parse.urlencode({"q": query, "limit": 50})
    payload = hum_core.get_json(f"https://api.deezer.com/search?{params}", "Deezer")
    tracks = []
    for item in payload.get("data") or []:
        tracks.append({
            **deezer_track(item),
            "popularity": min((item.get("rank") or 0) / 1_000_000, 1),
        })
    return tracks


def apple_track(item):
    return {
        "id": f"itunes:{item['trackId']}",
        "title": item.get("trackName") or "Unknown",
        "artist": item.get("artistName") or "Unknown artist",
        "album": item.get("collectionName") or "",
        "duration_ms": item.get("trackTimeMillis") or 0,
        "cover_url": hum_core.apple_art(item.get("artworkUrl100")),
    }


def apple(query):
    params = urllib.parse.urlencode(
        {"term": query, "media": "music", "entity": "song", "limit": 50}
    )
    payload = hum_core.get_json(f"https://itunes.apple.com/search?{params}", "Apple")
    tracks = []
    for item in payload.get("results") or []:
        if not item.get("trackId"):
            continue
        tracks.append(apple_track(item))
    # Apple gives no numbers, but lists better known songs earlier.
    for place, track in enumerate(tracks):
        track["popularity"] = 0.7 * (1 - place / len(tracks))
        track["place"] = place
    return tracks


def means_artist(query, songs):
    """True for "drake", where the results are mostly by an artist of that name."""
    return sum(song_key(song)[1] == plain(query) for song in songs) >= 5


def rank(query, sources):
    """Merges the catalogues' lists into one, best match and most popular first."""
    wanted = plain(query)
    by_artist = means_artist(query, [t for tracks in sources[:2] for t in tracks])
    words = [w for w in (plain(w) for w in query.split()) if w]
    merged = {}
    for tracks in sources:
        counted = set()  # a song's other releases must not add up
        for track in tracks:
            key = song_key(track)
            popularity, place = track.get("popularity", 0), track.get("place", 99)
            track = {k: v for k, v in track.items() if k not in ("popularity", "place")}
            entry = merged.setdefault(key, {"track": track, "score": 0, "place": 99})
            entry["place"] = min(entry["place"], place)
            if key not in counted:
                counted.add(key)
                entry["score"] += popularity
            if track.get("artist_id") and not entry["track"].get("artist_id"):
                # MusicBrainz's own ID keeps covers, likes and artist pages linked.
                known = entry["track"]
                entry["track"] = {
                    **track,
                    "cover_url": known.get("cover_url") or track.get("cover_url"),
                    "album": known["album"] or track["album"],
                    "duration_ms": known["duration_ms"] or track["duration_ms"],
                }
    lowered = query.casefold()
    for (title, artist), entry in merged.items():
        track = entry["track"]
        everything = plain(f"{track['title']} {track['artist']}")
        # Apple finds IU from "아이유" although the letters never match, so trust
        # its best answers when the search isn't in Latin letters.
        translated = not query.isascii() and entry["place"] < 15
        if translated or (words and all(word in everything for word in words)):
            entry["score"] += 1
        exact = (artist,) if by_artist else (title, artist)
        if query.isascii() and wanted in (*exact, title + artist, artist + title):
            entry["score"] += 0.4
        described = f"{track['title']} {track['artist']} {track['album']}".casefold()
        if any(w in described and w not in lowered for w in KNOCKOFFS):
            entry["score"] -= 0.6
    ordered = sorted(merged.values(), key=lambda e: -e["score"])
    return [entry["track"] for entry in ordered[:MAX_SONGS]]


def sort_artists(artists, songs):
    """Artists whose songs rank high come first, then the search's own order."""
    places = {}
    for place, song in enumerate(songs):
        places.setdefault(song_key(song)[1], place)
    return sorted(artists, key=lambda a: places.get(plain(a["name"]), len(songs)))


def deezer_artist(credit):
    """Deezer's ID for an artist credit, or None. Tries all of it before its first
    name, as "Tyler, The Creator" is one artist and "Drake, Future" is two."""
    first = re.split(r",|&| feat\.? | ft\.? | x ", credit, flags=re.I)[0].strip()
    for name in dict.fromkeys((credit, first)):
        params = urllib.parse.urlencode({"q": name, "limit": 10})
        found = hum_core.get_json(
            f"https://api.deezer.com/search/artist?{params}", "Deezer"
        ).get("data") or []
        same = [a for a in found if plain(a["name"]) == plain(name)]
        if same:  # the well-known one, not a namesake with three fans
            return max(same, key=lambda a: a.get("nb_fan") or 0)["id"]
        if found and not name.isascii():
            return found[0]["id"]  # it lists 아이유 as IU
    return None


def similar(seeds, limit=25):
    """Songs that go well with the seed songs, from Deezer's artist radio.

    Uses the first seed whose artist has one. Safe on worker threads.
    """
    tried, used = set(), {song_key(seed) for seed in seeds}
    for seed in seeds:
        if seed["artist"] in tried:
            continue
        tried.add(seed["artist"])
        artist = deezer_artist(seed["artist"])
        if artist is None:
            continue
        radio = hum_core.get_json(
            f"https://api.deezer.com/artist/{artist}/radio?limit=40", "Deezer"
        )
        songs = []
        for item in radio.get("data") or []:
            track = deezer_track(item)
            key = song_key(track)
            if key not in used:
                used.add(key)
                songs.append(track)
        if songs:
            return songs[:limit]
    raise HumError("Couldn't find similar songs")


def search(query, early=None):
    """Returns (songs, artists). Safe on worker threads.

    The big catalogues answer in about a second and MusicBrainz can take many, so
    early(result) is called with the popular songs while MusicBrainz is still going.
    """
    def find_artists():
        try:
            return hum_core.search_artists(query)
        except HumError:  # MusicBrainz is often busy for a moment
            return hum_core.search_artists(query)

    jobs = {
        "deezer": lambda: deezer(query),
        "apple": lambda: apple(query),
        "artists": find_artists,
        "songs": lambda: hum_core.search(query),
    }
    found, errors = {}, []

    def run(name, work):
        try:
            found[name] = work()
        except HumError as error:
            errors.append(str(error))
        except Exception as error:  # an odd answer from one must not stop the rest
            errors.append(f"Search went wrong: {error}")

    def result():
        got = dict(found)  # a straggler may still add to found
        songs = rank(query, [got.get(n) or [] for n in ("deezer", "apple", "songs")])
        artists = sort_artists(got.get("artists") or [], songs)
        return songs, artists

    threads = {
        name: threading.Thread(target=run, args=(name, work), daemon=True)
        for name, work in jobs.items()
    }
    for thread in threads.values():
        thread.start()
    deadline = time.monotonic() + WAIT_SECONDS
    for name in jobs:  # the fast two are first
        threads[name].join(max(deadline - time.monotonic(), 0))
        if name == "apple" and early and (found.get("deezer") or found.get("apple")):
            early(result())
    if not found:
        if len(errors) == len(jobs) and all(e.startswith("Can't reach") for e in errors):
            raise HumError(hum_core.OFFLINE)  # four services aren't down at once
        raise HumError(errors[0] if errors else "Search took too long, try again")
    return result()
