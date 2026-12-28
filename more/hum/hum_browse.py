"""Albums, charts, mixes, new releases and Spotify playlists for Hum.

Albums come from Apple, which has K-pop and new songs that Deezer misses. Charts,
mixes and new releases come from Deezer, which allows many more requests. A "collection"
is {"id", "title", "subtitle", "cover_url"} plus a list of ordinary Hum tracks.
All functions here are safe on worker threads.
"""
import html
import json
import re
import threading
import time
import urllib.parse

import hum_core
import hum_search
from hum_core import HumError

API = "https://api.deezer.com"
NEW_RELEASE_DAYS = 60
MIXES = 6
MIX_SONGS = 40
# Deezer's genre numbers. 0 is everything.
CHARTS = (
    (0, "Top songs"), (132, "Pop"), (116, "Hip hop"), (165, "R&B"), (152, "Rock"),
    (85, "Alternative"), (16, "Asian music"), (106, "Electro"), (113, "Dance"),
    (464, "Metal"), (129, "Jazz"), (98, "Classical"), (466, "Folk"),
    (169, "Soul & funk"), (144, "Reggae"), (197, "Latin"), (173, "Films & games"),
    (95, "Kids"),
)
SPOTIFY = re.compile(
    r"(?:open\.spotify\.com/(?:intl-[\w-]+/)?(?:embed/)?|spotify:)(playlist|album)[/:]([A-Za-z0-9]{10,40})"
)


def _get(path, **params):
    query = f"?{urllib.parse.urlencode(params)}" if params else ""
    for wait in (2, 4, 0):
        payload = hum_core.get_json(f"{API}/{path}{query}", "Deezer")
        error = payload.get("error")
        if not error:
            return payload
        if error.get("code") != 4 or not wait:  # 4 means too many requests at once
            break
        time.sleep(wait)
    raise HumError("Deezer is busy or doesn't have this. Try again in a moment.")


def _apple(path, **params):
    query = urllib.parse.urlencode(params)
    return hum_core.get_json(f"https://itunes.apple.com/{path}?{query}", "Apple").get("results") or []


def _in_parallel(work, items, at_once=4):
    """Runs work(item) for each item. Keeps the order; a failed one gives None."""
    results, gate = [None] * len(items), threading.Semaphore(at_once)

    def run(place, item):
        with gate:
            try:
                results[place] = work(item)
            except Exception:  # one missing cover or artist must not stop the rest
                pass

    threads = [
        threading.Thread(target=run, args=pair, daemon=True) for pair in enumerate(items)
    ]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join(90)
    return results


# ---------------------------------------------------------------- albums


def _made(number, title, artist, kind, released, cover):
    return {
        "id": number, "title": title, "artist": artist,
        "subtitle": "  ·  ".join(part for part in (artist, kind, released[:4]) if part),
        "cover_url": cover, "released": released,
    }


def _apple_album(item):
    title, kind = item.get("collectionName") or "Unknown album", "Album"
    for ending in ("Single", "EP"):
        if title.endswith(f" - {ending}"):
            title, kind = title[:-len(ending) - 3], ending
    return _made(
        f"apple:{item['collectionId']}", title, item.get("artistName") or "", kind,
        (item.get("releaseDate") or "")[:10], hum_core.apple_art(item.get("artworkUrl100")),
    )


def _deezer_album(item, artist=""):
    kind = {"single": "Single", "ep": "EP"}.get(item.get("record_type"), "Album")
    return _made(
        f"album:{item['id']}", item.get("title") or "Unknown album",
        (item.get("artist") or {}).get("name") or artist, kind,
        item.get("release_date") or "", item.get("cover_medium"),
    )


def search_albums(query, limit=12):
    found = _apple("search", term=query, media="music", entity="album", limit=limit)
    return [_apple_album(item) for item in found if item.get("collectionId")]


def albums_by(artist_name):
    """An artist's albums first, then EPs and singles, each newest first."""
    items = [
        item for item in _apple("search", term=artist_name, media="music", entity="album",
                                attribute="artistTerm", limit=200)
        if item.get("collectionId") and item.get("artistName")
    ]

    def by_them(same):
        return [
            i for i in items if same(artist_name) in
            (same(i["artistName"]), same(re.split(r",|&", i["artistName"])[0].strip()))
        ]

    found = {}
    # Exact names first, so IU's page leaves out the band i///u.
    for item in by_them(str.casefold) or by_them(hum_search.plain):
        album = _apple_album(item)
        found.setdefault(hum_search.plain(album["title"]), album)
    newest = sorted(found.values(), key=lambda a: a["released"], reverse=True)
    return sorted(newest, key=lambda a: "Album" not in a["subtitle"].split("  ·  "))


def recent_releases(artist_name):
    """What Deezer lists for an artist. Cheap enough to ask for everyone you follow."""
    artist = hum_search.deezer_artist(artist_name)
    if artist is None:
        return []
    items = _get(f"artist/{artist}/albums", limit=50).get("data") or []
    return [_deezer_album(item, artist_name) for item in items]


def album(album_id):
    """(album, tracks) for an ID like "apple:123" or "album:123"."""
    source, number = str(album_id).split(":")
    number = int(number)
    if source == "apple":
        found = _apple("lookup", id=number, entity="song", limit=200)
        info = next((_apple_album(i) for i in found if i.get("wrapperType") == "collection"), None)
        tracks = [hum_search.apple_track(i) for i in found if i.get("kind") == "song"]
    else:
        info = _deezer_album(_get(f"album/{number}"))
        tracks = [
            {**hum_search.deezer_track(item), "album": info["title"],
             "cover_url": info["cover_url"]}
            for item in _get(f"album/{number}/tracks", limit=300).get("data") or []
        ]
    if not info or not tracks:
        raise HumError("This album has no songs listed")
    return info, tracks


def find_song(track):
    """Deezer's version of a song from elsewhere, or None."""
    artist = re.split(r",|&| feat\.? | ft\.? ", track["artist"], flags=re.I)[0].strip()
    title = hum_search.FEATURING.sub("", track["title"])
    wanted = hum_search.song_key(track)
    for item in _get("search", q=f"{artist} {title}", limit=15).get("data") or []:
        known = hum_search.deezer_track(item)
        if hum_search.song_key(known) == wanted:
            return known
    return None


def find_song_on_apple(track):
    """(song, its album's ID) or None. Apple answers about 20 of these a minute."""
    artist = re.split(r",|&| feat\.? | ft\.? ", track["artist"], flags=re.I)[0].strip()
    title = hum_search.FEATURING.sub("", track["title"])
    wanted = hum_search.song_key(track)
    found = [
        item for item in _apple("search", term=f"{artist} {title}", media="music",
                                entity="song", limit=15)
        if item.get("trackId") and hum_search.song_key(hum_search.apple_track(item)) == wanted
    ]
    if not found:
        return None
    album = hum_search.plain(track.get("album") or "")
    # The album it says it's on, else a real album over a single.
    best = min(found, key=lambda i: (
        hum_search.plain(i.get("collectionName") or "") != album, (i.get("trackCount") or 0) < 5,
    ))
    return hum_search.apple_track(best), best["collectionId"]


def album_of(track):
    """(album, tracks) for the album a song is on."""
    if track["id"].startswith("deezer:"):
        item = _get(f"track/{int(track['id'].split(':')[1])}")
        if item.get("album"):
            return album(f"album:{item['album']['id']}")
    found = find_song_on_apple(track)
    if not found:
        raise HumError(f"Couldn't find the album of {track['title']}")
    return album(f"apple:{found[1]}")


# ------------------------------------------------------- charts and mixes


def chart(genre, name):
    tracks = [
        hum_search.deezer_track(item)
        for item in _get(f"chart/{genre}/tracks", limit=100).get("data") or []
    ]
    if not tracks:
        raise HumError("This chart is empty right now")
    return {
        "id": f"chart:{genre}", "title": name, "subtitle": "Most popular right now",
        "cover_url": tracks[0]["cover_url"],
    }, tracks


def mix(name):
    """Songs by and around one artist."""
    tracks = hum_search.similar([{"title": "", "artist": name}], MIX_SONGS)
    others = list(dict.fromkeys(
        t["artist"] for t in tracks if hum_search.plain(t["artist"]) != hum_search.plain(name)
    ))[:3]
    return {
        "id": f"mix:{hum_search.plain(name)}:{time.strftime('%Y%m%d')}",
        "title": f"{name} mix",
        "subtitle": "With " + ", ".join(others) if others else "Made for you",
        "cover_url": tracks[0]["cover_url"],
        "tracks": tracks,
    }


def made_for_you(artists, followed):
    """{"mixes", "releases"}: a mix for each artist you play most, and what the
    artists you follow put out lately."""
    leads = {}  # "A" and "A & B" would give nearly the same mix
    for name in artists:
        lead = re.split(r",|&| feat\.? | ft\.? | x ", name, flags=re.I)[0].strip()
        leads.setdefault(hum_search.plain(lead), name)
    made = _in_parallel(mix, list(leads.values())[:MIXES + 3])
    mixes = [m for m in made if m][:MIXES]
    oldest = time.strftime(
        "%Y-%m-%d", time.localtime(time.time() - NEW_RELEASE_DAYS * 24 * 60 * 60)
    )
    releases = [
        album for albums in _in_parallel(recent_releases, followed[:60])
        for album in albums or [] if album["released"] >= oldest
    ]
    releases.sort(key=lambda a: a["released"], reverse=True)
    return {"mixes": mixes, "releases": releases[:18]}


# --------------------------------------------------------------- Spotify


def spotify_link(text):
    """("playlist" or "album", ID) from a Spotify link, or None."""
    match = SPOTIFY.search(text or "")
    return match.groups() if match else None


def spotify_playlist(link):
    """(name, tracks) of a public Spotify playlist. Their page lists 100 songs at most."""
    found = spotify_link(link)
    if not found:
        raise HumError("That isn't a link to a Spotify playlist")
    request_url = f"https://open.spotify.com/embed/{found[0]}/{found[1]}"
    try:
        with hum_core.open_url(request_url) as response:
            page = response.read(8 * 1024 ** 2).decode("utf-8", "replace")
    except OSError:
        raise HumError("Can't open that playlist. Is it public?")
    try:
        data = re.search(r'id="__NEXT_DATA__"[^>]*>(.*?)</script>', page, re.S).group(1)
        entity = json.loads(data)["props"]["pageProps"]["state"]["data"]["entity"]
        items = entity["trackList"]
    except (AttributeError, KeyError, TypeError, ValueError):
        raise HumError("Couldn't read that playlist. It has to be public.")
    tracks = []
    for item in items:
        kind, number = str(item.get("uri", "")).split(":")[-2:] if item.get("uri") else ("", "")
        if kind != "track" or not item.get("title"):
            continue
        tracks.append({
            "id": number,  # plain Spotify IDs, like the history from Spotube
            "title": html.unescape(item["title"]),
            "artist": (item.get("subtitle") or "Unknown artist").replace("\xa0", " "),
            "album": "",
            "duration_ms": int(item.get("duration") or 0),
        })
    if not tracks:
        raise HumError("There are no songs in that playlist")

    # Spotify's page has no covers or album names.
    for track, known in zip(tracks, _in_parallel(find_song, tracks)):
        if known:
            track["album"], track["cover_url"] = known["album"], known["cover_url"]
    missing = [track for track in tracks if not track.get("cover_url")][:20]
    for track, known in zip(missing, _in_parallel(find_song_on_apple, missing, 3)):
        if known:
            track["album"], track["cover_url"] = known[0]["album"], known[0]["cover_url"]
    return entity.get("name") or "Spotify playlist", tracks
