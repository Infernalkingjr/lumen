"""Hum lyrics: finding, parsing and saving timed lyrics.

Lyrics come from two places, best first:
  1. Your own timing, made with "Type to the beat" (data/lyrics/mine/<id>.lrc).
  2. LRCLIB (lrclib.net), cached in data/lyrics/lrclib/<id>.json.

Everything is turned into the same shape:
  {"synced": bool, "source": "mine" | "lrclib",
   "lines": [{"start": s, "end": s or None, "words": [{"start": s, "text": t}]}]}
Word "text" keeps its trailing space, so joining the words gives the line back.
"""
import json
import re
import time
import urllib.error
import urllib.parse
import urllib.request

from hum_core import DATA_DIR, NET_ERRORS, USER_AGENT, HumError

LYRICS_DIR = DATA_DIR / "lyrics"
MINE_DIR = LYRICS_DIR / "mine"
LRCLIB_DIR = LYRICS_DIR / "lrclib"
NOT_FOUND_RETRY_SECONDS = 3 * 24 * 60 * 60
CACHE_VERSION = 1

_LINE_TAG = re.compile(r"\[(\d+):(\d+(?:\.\d+)?)\]")
_WORD_TAG = re.compile(r"<(\d+):(\d+(?:\.\d+)?)>")
_META_TAG = re.compile(r"^\[[a-zA-Z]+:.*\]$")
# Kana and Han characters are sung one by one, so each is its own "word".
_TOKEN = re.compile(
    r"[぀-ヿ㐀-䶿一-鿿豈-﫿]\s*|"
    r"[^\s぀-ヿ㐀-䶿一-鿿豈-﫿]+\s*"
)


def _seconds(minutes, seconds):
    return int(minutes) * 60 + float(seconds)


def stamp(seconds):
    seconds = max(0.0, seconds)
    minutes = int(seconds // 60)
    return f"{minutes:02d}:{seconds - minutes * 60:05.2f}"


def tokens(text):
    """Splits a line into sung pieces, each keeping its trailing space."""
    return _TOKEN.findall(text.strip())


# ------------------------------------------------------------------ parsing


def parse_lrc(text):
    """Reads plain LRC or enhanced LRC (<mm:ss.xx> before each word)."""
    lines = []
    for raw in text.splitlines():
        raw = raw.strip()
        if not raw or _META_TAG.match(raw):
            continue
        starts = []
        while True:
            match = _LINE_TAG.match(raw)
            if not match:
                break
            starts.append(_seconds(*match.groups()))
            raw = raw[match.end():]
        if not starts:
            continue
        words = []
        pieces = _WORD_TAG.split(raw)
        # pieces: [before, min, sec, text, min, sec, text, ...]
        if len(pieces) > 1:
            if pieces[0].strip():
                words.append({"start": None, "text": pieces[0]})
            for i in range(1, len(pieces) - 2, 3):
                word = pieces[i + 2]
                if word.strip():
                    words.append({"start": _seconds(pieces[i], pieces[i + 1]),
                                  "text": word})
        else:
            words = [{"start": None, "text": t} for t in tokens(raw)]
        for start in starts:
            lines.append({"start": start, "end": None,
                          "words": [dict(w) for w in words]})
    lines.sort(key=lambda line: line["start"])
    kept = []
    for index, line in enumerate(lines):
        if line["words"]:
            kept.append(line)
            continue
        # An empty timed line ends the line before it; a long one is a break.
        if kept and kept[-1]["words"] and kept[-1]["end"] is None:
            kept[-1]["end"] = line["start"]
        following = lines[index + 1]["start"] if index + 1 < len(lines) else None
        if following is not None and following - line["start"] >= 5:
            kept.append(line)
    return finish(kept)


def parse_lyricsfile(text):
    """Reads LRCLIB's word-timed format (YAML with start_ms per word)."""
    import yaml  # only needed here; plain LRC still works without it

    data = yaml.safe_load(text) or {}
    lines = []
    for item in data.get("lines") or []:
        if item.get("start_ms") is None:
            continue
        words = [
            {"start": w["start_ms"] / 1000 if w.get("start_ms") is not None else None,
             "text": str(w.get("text", ""))}
            for w in item.get("words") or [] if str(w.get("text", "")).strip()
        ]
        if not words:
            words = [{"start": None, "text": t} for t in tokens(str(item.get("text", "")))]
        end = item.get("end_ms")
        lines.append({"start": item["start_ms"] / 1000,
                      "end": end / 1000 if end else None, "words": words})
    lines.sort(key=lambda line: line["start"])
    return finish(lines)


def plain_lines(text):
    return [{"start": None, "end": None, "words": [{"start": None, "text": line}]}
            for line in text.splitlines()]


def finish(lines):
    """Fills in word times that are missing by spreading them over the line."""
    for index, line in enumerate(lines):
        words = line["words"]
        following = lines[index + 1]["start"] if index + 1 < len(lines) else None
        letters = sum(len(w["text"].strip()) + 1 for w in words) or 1
        # About 12 letters a second, but never past the next line.
        natural = max(1.2, letters / 12)
        end = line["end"]
        if not words:
            # A break between sung lines: it lasts until the next line.
            line["end"] = following if following is not None else line["start"] + 3
            continue
        if end is None:
            end = line["start"] + natural
            if following is not None:
                end = min(end, following)
            if words and words[-1]["start"] is not None:
                end = max(end, words[-1]["start"] + 0.4)
            line["end"] = end
        if words and any(w["start"] is None for w in words):
            # Spread untimed words between the timed ones around them,
            # in proportion to how long each word is.
            known = [(i, w["start"]) for i, w in enumerate(words) if w["start"] is not None]
            anchors = [(-1, line["start"])] + known + [(len(words), end)]
            for (a, t0), (b, t1) in zip(anchors, anchors[1:]):
                run = words[max(a, 0):b]
                if b - a <= 1 or not run:
                    continue
                weights = [len(w["text"].strip()) + 1 for w in run]
                at, span, total = t0, max(0.0, t1 - t0), sum(weights)
                for weight, word in zip(weights, run):
                    if word["start"] is None:
                        word["start"] = at
                    at += span * weight / total
    return lines


def to_lrc(lines, title="", artist=""):
    """Enhanced LRC, readable by most players that show word-by-word lyrics."""
    out = []
    if title:
        out.append(f"[ti:{title}]")
    if artist:
        out.append(f"[ar:{artist}]")
    out.append("[re:Hum - Type to the beat]")
    for line in lines:
        words = "".join(f"<{stamp(w['start'])}>{w['text']}" for w in line["words"])
        out.append(f"[{stamp(line['start'])}]{words}")
        if line.get("end") is not None and line["words"]:
            # An empty timed line marks where the sung line stops.
            out.append(f"[{stamp(line['end'])}]")
    return "\n".join(out) + "\n"


# ------------------------------------------------------------------ storage


def _safe(track_id):
    return re.sub(r"[^A-Za-z0-9_.-]", "_", track_id)


def mine_file(track):
    return MINE_DIR / f"{_safe(track['id'])}.lrc"


def has_mine(track):
    return mine_file(track).exists()


def save_mine(track, lines):
    MINE_DIR.mkdir(parents=True, exist_ok=True)
    text = to_lrc(lines, track.get("title", ""), track.get("artist", ""))
    path = mine_file(track)
    temp = path.with_suffix(".tmp")
    temp.write_text(text, encoding="utf-8")
    temp.replace(path)
    return path


def forget_mine(track):
    mine_file(track).unlink(missing_ok=True)


def _cache_file(track):
    return LRCLIB_DIR / f"{_safe(track['id'])}.json"


def forget_cache(track):
    _cache_file(track).unlink(missing_ok=True)


# ------------------------------------------------------------------ lookup


def _lrclib(path, **params):
    params = {k: v for k, v in params.items() if v not in (None, "")}
    url = f"https://lrclib.net/api/{path}?{urllib.parse.urlencode(params)}"
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        raise HumError(f"LRCLIB returned error {error.code}")
    except NET_ERRORS:
        raise HumError("Can't reach LRCLIB for lyrics")


def _pick(results, duration):
    def score(item):
        off = abs((item.get("duration") or 0) - duration) if duration else 0
        return (
            not item.get("lyricsfile") and not item.get("hasWordSync"),
            not item.get("syncedLyrics"),
            not item.get("plainLyrics"),
            off,
        )

    usable = [r for r in results or [] if not duration
              or abs((r.get("duration") or 0) - duration) < 8]
    return min(usable, key=score) if usable else None


def _from_record(record):
    if not record or record.get("instrumental"):
        return None
    if record.get("lyricsfile"):
        try:
            lines = parse_lyricsfile(record["lyricsfile"])
            if lines:
                return {"synced": True, "words": True, "lines": lines}
        except Exception:  # noqa: BLE001 - fall back to line timing
            pass
    if record.get("syncedLyrics"):
        lines = parse_lrc(record["syncedLyrics"])
        if lines:
            return {"synced": True, "words": False, "lines": lines}
    if record.get("plainLyrics"):
        return {"synced": False, "words": False,
                "lines": plain_lines(record["plainLyrics"])}
    return None


def lookup(track, refresh=False):
    """Returns lyrics for a track, or None. Safe to call off the main thread."""
    path = mine_file(track)
    if path.exists():
        lines = parse_lrc(path.read_text(encoding="utf-8"))
        if lines:
            return {"synced": True, "words": True, "lines": lines, "source": "mine"}

    cache = _cache_file(track)
    if cache.exists() and not refresh:
        try:
            saved = json.loads(cache.read_text(encoding="utf-8"))
            if saved.get("version") == CACHE_VERSION:
                if saved.get("lyrics"):
                    return {**saved["lyrics"], "source": "lrclib"}
                if time.time() - saved.get("checked", 0) < NOT_FOUND_RETRY_SECONDS:
                    return None
        except (OSError, ValueError):
            pass

    duration = (track.get("duration_ms") or 0) / 1000 or None
    record = _lrclib("get", track_name=track["title"], artist_name=track["artist"],
                     album_name=track.get("album"),
                     duration=round(duration) if duration else None)
    lyrics = _from_record(record)
    if lyrics is None:
        results = _lrclib("search", track_name=track["title"],
                          artist_name=track["artist"])
        lyrics = _from_record(_pick(results, duration))

    LRCLIB_DIR.mkdir(parents=True, exist_ok=True)
    cache.write_text(json.dumps({"version": CACHE_VERSION, "checked": time.time(),
                                 "lyrics": lyrics}), encoding="utf-8")
    return {**lyrics, "source": "lrclib"} if lyrics else None
