"""Who made a song, from MusicBrainz. Only what it says; nothing is guessed.

credits(track) is safe on worker threads. It returns {"recording", "title", "artist",
"groups"}, where groups is a list of [heading, [[name, what they did], ...]], or
{"groups": []} when MusicBrainz doesn't have the song or its credits.
"""
import re

import hum_core
import hum_search
from hum_core import HumError

MBID = re.compile(r"[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}")
SAME_LENGTH_MS = 10_000
# MusicBrainz's names for what people did, under the heading they belong to.
HEADINGS = (
    ("Performed by", ("performer", "vocal", "instrument", "performing orchestra",
                      "conductor", "chorus master", "concertmaster")),
    ("Written by", ("writer", "composer", "lyricist", "librettist", "translator",
                    "additional writer")),
    ("Produced by", ("producer", "co-producer", "programming", "remixer", "DJ-mixer",
                     "arranger", "instrument arranger", "vocal arranger", "orchestrator")),
    ("Engineered by", ("engineer", "recording", "mix", "mastering", "audio", "sound",
                       "editor", "balance")),
)
PLAIN = {"mix": "mixing", "vocal": "vocals", "programming": "programming"}


def _mb(path, **params):
    return hum_core._mb_get(path, **params)


def _recording_id(track):
    """MusicBrainz's ID for exactly this recording, or None."""
    if MBID.fullmatch(track["id"]):
        return track["id"]
    if re.fullmatch(r"deezer:\d+", track["id"]):
        # Deezer knows the recording's own number (ISRC), so there's no mixing it up.
        try:
            isrc = hum_core.get_json(
                f"https://api.deezer.com/track/{track['id'].split(':')[1]}", "Deezer"
            ).get("isrc") or ""
            if re.fullmatch(r"[A-Za-z0-9]{12}", isrc):
                found = _mb(f"isrc/{isrc}").get("recordings") or []
                if found:
                    return found[0]["id"]
        except HumError:
            pass  # unknown there: look for it by name
    wanted = hum_search.song_key(track)
    title = hum_search.FEATURING.sub("", track["title"]).replace('"', " ")
    artist = re.split(r",|&| feat\.? | ft\.? | x ", track["artist"], flags=re.I)[0]
    found = hum_core._parse_recordings(_mb(
        "recording", limit=25,
        query='recording:"{}" AND artist:"{}"'.format(title, artist.replace('"', " ").strip()),
    ).get("recordings") or [])
    length = track.get("duration_ms") or 0
    for one in found:
        close = not length or not one["duration_ms"] or (
            abs(one["duration_ms"] - length) <= SAME_LENGTH_MS)
        if hum_search.song_key(one) == wanted and close:
            return one["id"]
    return None


def _did(relation):
    """What someone did, in the source's own words: "electric guitar", "lead vocals"."""
    kind, details = relation.get("type") or "", relation.get("attributes") or []
    kind = PLAIN.get(kind, kind)
    if kind in ("instrument", "vocals", "performer") and details:
        if kind == "vocals":
            return ", ".join(d if "vocals" in d else f"{d} vocals" for d in details)
        return ", ".join(details)
    return " ".join([*(d for d in details if d in ("additional", "assistant", "co", "executive")),
                     kind])


def read(recording):
    """The groups in MusicBrainz's answer about one recording."""
    found = {heading: {} for heading, _ in HEADINGS}
    headings = {kind: heading for heading, kinds in HEADINGS for kind in kinds}
    relations = list(recording.get("relations") or [])
    for relation in recording.get("relations") or []:
        if relation.get("target-type") == "work":
            relations += (relation.get("work") or {}).get("relations") or []
    for relation in relations:
        heading, person = headings.get(relation.get("type")), relation.get("artist")
        if heading and person and person.get("name"):
            did = found[heading].setdefault(person["name"], [])
            words = _did(relation)
            if words and words not in did:
                did.append(words)
    return [
        [heading, [[name, ", ".join(did)] for name, did in people.items()]]
        for heading, people in found.items() if people
    ]


def credits(track):
    recording = _recording_id(track)
    if recording is None:
        return {"recording": None, "groups": []}
    answer = _mb(
        f"recording/{recording}",
        inc="artist-credits+artist-rels+work-rels+work-level-rels",
    )
    known = hum_core._parse_recordings([answer])[0]
    return {
        "recording": recording, "title": known["title"], "artist": known["artist"],
        "groups": read(answer),
    }
