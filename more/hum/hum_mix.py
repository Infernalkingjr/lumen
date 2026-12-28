"""How one song becomes the next: gapless, crossfade, Mix, and the same volume.

Deck is hum_core's Player with a volume of its own that can follow a curve.
MixPlayer is what the window talks to: one deck plays, a second one gets ready.
Flow decides what comes next and when, and tells the window when it's there.
"""
import collections
import json
import math
import os
import sqlite3
import subprocess
import sys
import threading
from pathlib import Path

import gi

gi.require_version("Gst", "1.0")
gi.require_version("GstController", "1.0")
from gi.repository import GLib, Gst, GstController  # noqa: E402

import hum_core  # noqa: E402

STEPS = 24  # points in a fade's curve


def fade_shape(start, length, out):
    """A fade that keeps the loudness of two songs together steady."""
    points = []
    for i in range(STEPS + 1):
        angle = i / STEPS * math.pi / 2
        points.append((start + length * i / STEPS, math.cos(angle) if out else math.sin(angle)))
    return points


def level_at(points, when):
    """The height of a curve of (seconds, level) at a moment."""
    if not points:
        return 1.0
    if when <= points[0][0]:
        return points[0][1]
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if when <= t1:
            return v0 + (v1 - v0) * (when - t0) / (t1 - t0) if t1 > t0 else v1
    return points[-1][1]


def both(one, other):
    """Two curves multiplied."""
    if not one or not other:
        return one or other or []
    times = sorted({t for t, _ in one} | {t for t, _ in other})
    return [(t, level_at(one, t) * level_at(other, t)) for t in times]


class Deck(hum_core.Player):
    """A player that can take over from another without a hole.

    level is the song's own volume (from its loudness). shape is a curve of
    (seconds in the song, level) on top of it, for fades. They are applied by the
    clock of the song itself, so pausing or a slow window can't disturb them.
    """

    def __init__(self, on_end, on_error, on_advance, on_ready):
        self.level, self.shape = 1.0, []
        self.match = 1.0  # how much faster it plays to meet another song's tempo
        self.flexible = False  # whether the tempo can change while playing
        self._gain = self._curve = None
        self._following = self._committed = None
        self._arrived = False
        self._priming = False
        self._length = 0.0
        self._uri = self.output = None
        self._lock = threading.Lock()
        self._slowdown = []  # (seconds in the song, tempo) still to come
        self._slowing = 0
        super().__init__(self._ended, lambda *problem: on_error(self, *problem))
        self._tell_end, self._tell_advance, self._tell_ready = on_end, on_advance, on_ready
        self.pipeline.connect("about-to-finish", self._about_to_finish)
        self.pipeline.get_bus().connect("message::stream-start", self._stream_started)

    def preferred_output(self):
        self.output = hum_core.Player.preferred_output()
        return self.output

    # Volume

    def _extra_elements(self):
        self._gain = Gst.ElementFactory.make("volume", None)
        self._curve = GstController.InterpolationControlSource()
        self._curve.set_property("mode", GstController.InterpolationMode.LINEAR)
        self._gain.add_control_binding(GstController.DirectControlBinding.new_absolute(
            self._gain, "volume", self._curve
        ))
        self._set_gain(self.level, self.shape)
        return [self._gain]

    def _set_gain(self, level, shape):
        if self._gain is not None and not self._arrived:  # or it's the next song's turn
            self._apply_gain(level, shape)

    def _apply_gain(self, level, shape):
        self._gain.set_control_binding_disabled("volume", True)
        self._curve.unset_all()
        if shape:
            if shape[0][0] > 0:
                self._curve.set(0, shape[0][1] * level)
            for when, value in shape:
                self._curve.set(int(max(when, 0) * Gst.SECOND), value * level)
            self._gain.set_control_binding_disabled("volume", False)
        else:
            self._gain.set_property("volume", level)

    def set_gain(self, level=None, shape=None):
        """Sets the song's level, its curve, or both, from this moment."""
        if level is not None:
            self.level = level
        if shape is not None:
            self.shape = shape
        self._set_gain(self.level, self.shape)

    def glide(self, level, seconds=3.0):
        """Moves to another level so slowly that nobody notices."""
        now = self.position() + 0.3
        old, self.level = self.level, level
        ratio = old / level if level else 1.0
        self.shape = both(self.shape, [(now, ratio), (now + seconds, 1.0)])
        self._set_gain(level, self.shape)

    # Gapless: the next song goes into the same pipeline just before this one ends

    def set_following(self, uri, level=1.0, shape=()):
        """The song that carries on without a gap, or None to change your mind."""
        with self._lock:
            already = self._committed
            if already and uri == already["uri"]:
                return
            self._following = None if already else uri and {
                "uri": uri, "level": level, "shape": list(shape)}
        if already:  # its first second is already on the way out
            self._reload(self.position())
            self.set_following(uri, level, shape)

    def _about_to_finish(self, pipeline):  # on GStreamer's thread
        with self._lock:
            if not self._following or self._committed:
                return
            self._committed = self._following
            self._arrived = False
        pipeline.set_property("uri", self._committed["uri"])

    def _on_event(self, _pad, info):  # on GStreamer's thread
        event = info.get_event()
        if event.type == Gst.EventType.STREAM_START:
            self._slowdown = []
            with self._lock:
                coming = self._committed
                if coming and not self._arrived:
                    self._arrived = True
                    self._apply_gain(coming["level"], coming["shape"])
        return Gst.PadProbeReturn.OK

    # Songs that follow without a gap at another speed. GStreamer starts them at
    # the normal speed and in the wrong place, so both are put right on the way.

    def _swap(self, pad, event, segment):
        """Sends a changed segment instead of the one in a probe."""
        fresh = Gst.Event.new_segment(segment)
        fresh.set_seqnum(event.get_seqnum())
        self._swapping.add(pad.get_name())
        if pad.get_direction() == Gst.PadDirection.SINK:
            pad.send_event(fresh)
        else:
            pad.push_event(fresh)
        self._swapping.discard(pad.get_name())
        return Gst.PadProbeReturn.DROP

    def _tempo_in(self, pad, info):  # on GStreamer's thread
        event = info.get_event()
        if event.type != Gst.EventType.SEGMENT or pad.get_name() in self._swapping:
            return Gst.PadProbeReturn.OK
        segment = event.parse_segment()
        rate = self._rate()
        if not self._arrived or segment.rate == rate:
            return Gst.PadProbeReturn.OK
        segment.rate = rate
        return self._swap(pad, event, segment)

    def _stretched_out(self, pad, info):  # on GStreamer's thread
        if info.type & Gst.PadProbeType.BUFFER:
            buffer = info.get_buffer()
            if self._out and buffer.pts != Gst.CLOCK_TIME_NONE:
                self._out_end = self._out.to_running_time(
                    Gst.Format.TIME, buffer.pts + max(buffer.duration, 0)
                    if buffer.duration != Gst.CLOCK_TIME_NONE else buffer.pts
                )
            return Gst.PadProbeReturn.OK
        event = info.get_event()
        if event.type == Gst.EventType.FLUSH_STOP:
            self._out = self._out_end = None
        if event.type != Gst.EventType.SEGMENT or pad.get_name() in self._swapping:
            return Gst.PadProbeReturn.OK
        segment = event.parse_segment()
        if self._out_end is not None and self._arrived:
            segment.base = self._out_end
            self._out = segment
            return self._swap(pad, event, segment)
        self._out = segment
        return Gst.PadProbeReturn.OK

    def _install_filter(self):
        super()._install_filter()
        self._out = self._out_end = None
        self._swapping = set()
        bin_ = self.pipeline.get_property("audio-filter")
        if bin_ is None:
            return
        down, buffers = Gst.PadProbeType.EVENT_DOWNSTREAM, Gst.PadProbeType.BUFFER
        flush = Gst.PadProbeType.EVENT_FLUSH
        bin_.get_static_pad("sink").add_probe(down, self._on_event)
        if self._layout[0] == "tempo":
            bin_.get_static_pad("sink").add_probe(down, self._tempo_in)
        if self._layout[0]:
            bin_.get_static_pad("src").add_probe(down | buffers | flush, self._stretched_out)

    def _stream_started(self, *_):
        """The new song has reached the speakers."""
        with self._lock:
            if not self._arrived:
                return
            came, self._committed, self._following = self._committed, None, None
            self._arrived = False
        if not came:
            return
        self._uri = came["uri"]
        self.level, self.shape = came["level"], came["shape"]
        self._anchor, self._anchor_pending = (0.0, 0.0), None
        self._tell_advance(self)

    def _ended(self):
        self._tell_end(self)

    def _forget(self):
        with self._lock:
            self._following = self._committed = None
            self._arrived = False

    # Playing

    def play_uri(self, uri, start=0.0):
        self._forget()
        self.match, self.flexible, self._priming = 1.0, False, False
        self._slowdown = []
        self._length = 0.0
        self._uri = uri
        self.pipeline.set_state(Gst.State.NULL)
        self.pipeline.auto_clock()
        self.pipeline.set_start_time(0)
        if self._wanted_layout() != self._layout:
            self._install_filter()
        self._set_gain(self.level, self.shape)
        super().play_uri(uri, start)

    def stop(self):
        super().stop()
        self._forget()
        self._priming = False

    def _own_time(self):
        """After a timed start, lets GStreamer keep the time again. Pausing and
        seeking need that."""
        if self.pipeline.get_start_time() == Gst.CLOCK_TIME_NONE:
            self.pipeline.set_start_time(0)

    def pause(self):
        self._own_time()
        super().pause()

    def _reload(self, position):
        """Goes back to the song that's playing when the next one is already in."""
        with self._lock:
            coming, self._committed, self._arrived = self._committed, None, False
            if coming:
                self._following = coming
        self.pipeline.set_state(Gst.State.NULL)
        self.pipeline.set_property("uri", self._uri)
        self._set_gain(self.level, self.shape)
        self._anchor, self._anchor_pending = (0.0, 0.0), None
        self._pending_position = position
        self.pipeline.set_state(Gst.State.PLAYING if self.playing else Gst.State.PAUSED)

    def _rebuild_while_playing(self, position):
        if self._committed:
            if self.starting():
                position = self._pending_position
            self.pipeline.set_state(Gst.State.NULL)
            self._install_filter()
            self._reload(position)
            return
        self._slowdown = []
        super()._rebuild_while_playing(position)

    def _apply_rate(self, seconds):
        if self._committed:
            self._reload(max(seconds, 0))
            return
        self._own_time()
        self._slowdown = []
        super()._apply_rate(seconds)

    def duration(self):
        if self._committed:  # GStreamer already answers for the next song
            return self._length
        self._length = super().duration()
        return self._length

    # Getting ready beside another deck

    def prime(self, uri, start, match=1.0):
        """Loads a song and waits at a spot in it. Tells ready when it's there."""
        self._forget()
        self.pipeline.set_state(Gst.State.NULL)
        self._sink and self._sink.set_property("device", self.preferred_output())
        self.match, self.flexible = match, match != 1.0
        self._slowdown = []
        self._uri, self._length = uri, 0.0
        self._install_filter()
        self.pipeline.set_property("uri", uri)
        self._anchor, self._anchor_pending = (0.0, 0.0), None
        self._pending_position = start
        self._priming, self.playing = True, False
        self.pipeline.use_clock(Gst.SystemClock.obtain())
        self.pipeline.set_state(Gst.State.PAUSED)

    def _prerolled(self, *_):
        there = self._pending_position is None
        super()._prerolled()
        if there and self._priming:
            self._priming = False
            self._tell_ready(self)

    def launch(self, delay):
        """Starts a primed song this many seconds from now, to the millisecond."""
        clock = Gst.SystemClock.obtain()
        self.pipeline.set_start_time(Gst.CLOCK_TIME_NONE)
        self.pipeline.set_base_time(clock.get_time() + int(delay * Gst.SECOND))
        self.playing = True
        self.pipeline.set_state(Gst.State.PLAYING)

    # Meeting another song's tempo

    def _wanted_layout(self):
        layout = super()._wanted_layout()
        return ("tempo", *layout[1:]) if self.flexible and not layout[0] else layout

    def _rate(self):
        return super()._rate() * self.match

    def own_tempo(self):
        """Seeking from here on uses the song's own tempo."""
        self.match, self._slowdown = 1.0, []

    def ease(self, seconds=8.0, steps=16):
        """Goes back to the song's own tempo, a little at a time."""
        if self.match == 1.0:
            return
        start, match = self.position() + 0.5, self.match
        self._slowdown = [
            (start + seconds * i / steps, match + (1 - match) * i / steps)
            for i in range(1, steps + 1)
        ]
        self.match = 1.0
        pad = self.pipeline.get_property("audio-filter").get_static_pad("sink")
        self._slowing = pad.add_probe(Gst.PadProbeType.BUFFER, self._ease)

    def _ease(self, pad, info):  # on GStreamer's thread
        if not self._slowdown:
            return Gst.PadProbeReturn.REMOVE
        now = info.get_buffer().pts
        if now == Gst.CLOCK_TIME_NONE or now < self._slowdown[0][0] * Gst.SECOND:
            return Gst.PadProbeReturn.OK
        segment = pad.get_sticky_event(Gst.EventType.SEGMENT, 0).parse_segment()
        time_, tempo = self._slowdown.pop(0)
        base = segment.to_running_time(Gst.Format.TIME, now)
        stream = segment.to_stream_time(Gst.Format.TIME, now)
        segment.rate, segment.base, segment.offset = tempo * self.effects["speed"], base, 0
        segment.start = segment.position = now
        segment.time = stream
        self._swapping.add(pad.get_name())
        pad.send_event(Gst.Event.new_segment(segment))
        self._swapping.discard(pad.get_name())
        return Gst.PadProbeReturn.OK


class MixPlayer:
    """Looks like one Player. Behind it, a second deck joins in for fades."""

    DEFAULT_EFFECTS = hum_core.Player.DEFAULT_EFFECTS

    def __init__(self, on_end, on_error, on_advance):
        self.on_end, self.on_error, self.on_advance = on_end, on_error, on_advance
        self.active = self._deck()
        self.other = None  # made when it's first needed
        self.leaving = None  # the deck that's fading out
        self.leaves_at = 0.0
        self.primed = False
        self._timer = 0
        self.voice = None  # the DJ's, made when it first talks
        self.talking = False

    def _deck(self):
        return Deck(self._ended, self._failed, self._advanced, self._ready)

    def __getattr__(self, name):
        return getattr(self.__dict__["active"], name)

    # What the decks say

    def _ended(self, deck):
        if deck is self.active:
            self.on_end()
        elif deck is self.leaving:
            self.finish_fade()
        elif deck is self.voice:
            self.hush()

    def _failed(self, deck, *problem):
        if deck is self.active and deck._committed and not problem[1]:
            self.on_end()  # it's the next song that failed, so let that one be tried
        elif deck is self.active:
            self.on_error(*problem)
        elif deck is self.leaving:
            self.finish_fade()
        elif deck is self.other:
            deck._priming = False
            self.primed = None  # Flow sees this and goes on without a fade
        elif deck is self.voice:
            self.hush()

    def _advanced(self, deck):
        if deck is self.active:
            self.on_advance()

    def _ready(self, deck):
        if deck is self.other and self.primed is False:
            self.primed = True
        elif deck is self.voice and self.talking:
            deck.launch(0.1)
            if not self.active.playing:
                deck.pause()

    def moved(self):
        """Whether headphones were plugged in or out since this song started."""
        return self.active.output != hum_core.Player.preferred_output()

    # The DJ's voice

    def say(self, uri):
        if self.voice is None:
            self.voice = self._deck()
        self.talking = True
        self.voice.set_volume(self.active.volume())
        self.voice.prime(uri, 0.0)

    def hush(self):
        self.talking = False
        if self.voice:
            self.voice.stop()

    # What the window asks for

    def play_uri(self, uri, start=0.0, level=1.0, shape=()):
        self.finish_fade()
        self.unprime()
        self.hush()
        self.active.level, self.active.shape = level, list(shape)
        self.active.play_uri(uri, start)

    def stop(self):
        self.finish_fade()
        self.unprime()
        self.hush()
        self.active.stop()

    def pause(self):
        for deck in (self.active, self.leaving, self.talking and self.voice):
            if deck:
                deck.pause()

    def resume(self):
        for deck in (self.active, self.leaving, self.talking and self.voice):
            if deck:
                deck.resume()

    def seek(self, seconds):
        self.finish_fade()
        self.unprime()
        self.active.own_tempo()
        if self.active.shape:
            self.active.set_gain(shape=[])
        self.hush()
        self.active.seek(seconds)

    def set_volume(self, value):
        for deck in (self.active, self.other, self.leaving, self.voice):
            if deck:
                deck.set_volume(value)

    def set_bass(self, db):
        self.set_effects(bass=db)

    def set_effects(self, **changes):
        old = dict(self.active.effects)
        if all(old.get(key) == value for key, value in changes.items()):
            return
        self.unprime()
        if self.leaving:
            now = {**old, **changes}
            if (now["speed"], now["keep_pitch"], now["karaoke"]) != (
                old["speed"], old["keep_pitch"], old["karaoke"]
            ) or any(bool(now[k]) != bool(old[k]) for k in ("bass", "treble", "reverb")):
                self.finish_fade()  # these restart the sound, and once is enough
            else:
                self.leaving.set_effects(**changes)
        self.active.set_effects(**changes)

    # Fades

    def prime(self, uri, start, match=1.0, level=1.0, shape=()):
        """Gets the next song ready on the second deck."""
        if self.other is None:
            self.other = self._deck()
        self.primed = False
        self.other.effects = dict(self.active.effects)
        self.other.set_volume(self.active.volume())
        # Its volume has to be right before the first sound is decoded.
        self.other.level, self.other.shape = level, list(shape)
        self.other.prime(uri, start, match)

    def unprime(self):
        if self.other and (self.primed is not False or self.other._priming):
            self.other.stop()
        self.primed = False

    def fade(self, cut, length):
        """Starts the primed song when this one is at cut (seconds), and lets this
        one go over the next length seconds. The new song is the active one from now."""
        old, new = self.active, self.other
        old.set_following(None)
        speed = old.effects["speed"]
        new.set_volume(old.volume())
        old.set_gain(shape=both(old.shape, fade_shape(cut, length, out=True)))
        new.launch(max(0.0, (cut - old.position()) / speed))
        self.active, self.leaving, self.other = new, old, None
        self.primed = False
        self.leaves_at = cut + length
        self._timer = GLib.timeout_add(100, self._watch_fade)

    def _watch_fade(self):
        if self.leaving and self.leaving.position() < self.leaves_at:
            return True
        self._timer = 0
        self.finish_fade()
        return False

    def finish_fade(self):
        if self._timer:
            GLib.source_remove(self._timer)
            self._timer = 0
        if self.leaving:
            self.leaving.stop()
            self.other, self.leaving = self.leaving, None
            self.active.ease()


# ---------------------------------------------------------- what to do when

TARGET = -14.0  # LUFS, where "same volume" puts every song
CEILING = -1.0  # dB, the highest a peak may be raised to
PREPARE = 60.0  # seconds before the end that the next song is looked up
MIX_FADE = 6.0  # seconds, when Mix can't match the beat
MOST_STRETCH = 0.06  # the most Mix changes a song's tempo
SHORTEST = 1.0


def level_for(info, boosted=False):
    """The volume that makes a measured song as loud as the others. Quiet songs
    are raised only as far as their highest peak allows, so nothing clips."""
    if not info or info.get("loud") is None:
        return 1.0
    gain = TARGET - info["loud"]
    if gain > 0:
        room = 0.0 if boosted else max(0.0, CEILING - info["peak"])
        gain = min(gain, room, 12.0)
    return 10 ** (gain / 20)


def plan(length, next_length, old, new, crossfade, mixing, speed=1.0):
    """How one song should go over into the next, or None for gapless.

    Returns {cut: seconds in the old song where the new one joins, length: of the
    fade in the old song's seconds, start: seconds into the new song, match: how
    much faster the new one plays meanwhile, beats: whether the beats line up}."""
    if not crossfade and not mixing or not length:
        return None
    old, new = old or {}, new or {}
    end = min(length, old["last"]) if old.get("last") else length
    start = new.get("first") or 0.0 if mixing else 0.0
    most = min(end, next_length or end) / 3
    if mixing and speed == 1.0 and old.get("tail") and new.get("head"):
        (gap, beat), (new_gap, new_beat) = old["tail"], new["head"]
        match = min((new_gap * k / gap for k in (0.5, 1, 2)), key=lambda m: abs(m - 1))
        wanted = min(crossfade or 8.0, most)
        beats = max(4, round(wanted / gap / 4) * 4)
        if abs(match - 1) <= MOST_STRETCH and beats * gap <= max(most, 2.0):
            cut = beat + math.floor((end - beats * gap - beat) / gap) * gap
            start = new_beat - math.floor((new_beat - start + 0.03) / new_gap) * new_gap
            if cut > 0:
                return {"cut": cut, "length": beats * gap, "start": max(0.0, start),
                        "match": match, "beats": True}
    fade = min((crossfade or MIX_FADE) * speed, most)
    if fade < SHORTEST:
        return None
    return {"cut": end - fade, "length": fade, "start": start, "match": 1.0, "beats": False}


class Notes:
    """What was measured about songs, in a file of its own beside the library."""

    def __init__(self, path=None):
        self.db = sqlite3.connect(path or hum_core.DATA_DIR / "sound.sqlite")
        self.db.execute(
            """CREATE TABLE IF NOT EXISTS songs (
                 track_id TEXT PRIMARY KEY, file TEXT NOT NULL, info TEXT NOT NULL)"""
        )
        self.db.commit()

    @staticmethod
    def mark(path):
        """Names a file, so another recording of the same song is measured again."""
        try:
            return f"{Path(path).name}:{os.stat(path).st_size}"
        except OSError:
            return None

    def get(self, track_id, path):
        row = self.db.execute(
            "SELECT file, info FROM songs WHERE track_id = ?", (track_id,)
        ).fetchone()
        return json.loads(row[1]) if row and row[0] == self.mark(path) else None

    def save(self, track_id, path, info):
        mark = self.mark(path)
        if mark:
            self.db.execute(
                "INSERT OR REPLACE INTO songs VALUES (?, ?, ?)",
                (track_id, mark, json.dumps(info)),
            )
            self.db.commit()


_measuring = threading.Lock()  # one at a time is enough


def measure(path):
    """Listens to a file at low priority. Returns {} when that's not possible."""
    with _measuring:
        try:
            result = subprocess.run(
                ["nice", "-n", "15", sys.executable, "-P",
                 str(hum_core.APP_DIR / "hum_analyse.py"), str(path), "beats"],
                capture_output=True, text=True, timeout=300,
            )
            return json.loads(result.stdout)
        except (OSError, subprocess.SubprocessError, ValueError):
            return {}


def playable(path):
    """Whether a file really starts to play. A broken one must not be put behind a
    song that's still going, or it would cut that one off."""
    pipeline = Gst.parse_launch(
        "filesrc name=file ! decodebin ! audioconvert ! fakesink num-buffers=3"
    )
    pipeline.get_by_name("file").set_property("location", str(path))
    pipeline.set_state(Gst.State.PLAYING)
    message = pipeline.get_bus().timed_pop_filtered(
        5 * Gst.SECOND, Gst.MessageType.EOS | Gst.MessageType.ERROR
    )
    pipeline.set_state(Gst.State.NULL)
    return bool(message and message.type == Gst.MessageType.EOS)


_finding = collections.defaultdict(threading.Lock)


def find_audio(track, video_id=None, fresh=False):
    """hum_core.find_audio, but a song that's already being fetched is waited for."""
    with _finding[track["id"]]:
        return hum_core.find_audio(track, video_id, fresh)


class Flow:
    """Looks ahead for the window: what's next, is it ready, and how to get there."""

    def __init__(self, window, background):
        self.window, self.player = window, window.player
        self.background = background  # hum.py's run_in_background
        self.notes = Notes()
        self.path = None  # the current song's file
        self.info = None  # what was measured about it
        self.measured = None  # the song whose measuring was started
        self.ahead = None  # the song being prepared: {track, state, path, info}
        self.playlist = None  # the playlist the queue came from
        self.speech = lambda track, start: None  # the DJ's: seconds it talks over a song
        self.started = lambda track, start: None  # the DJ's: a song has begun
        self.timer = 0
        self.last = None  # how the last change went, for tests

    # Settings

    def crossfade(self):
        try:
            seconds = int(float(self.window.library.setting("crossfade", "0")))
        except ValueError:
            return 0
        return min(max(seconds, 0), 12)

    def even(self):
        return self.window.setting_on("same_volume")

    def mixed(self):
        """The playlists that have Mix on."""
        try:
            return set(json.loads(self.window.library.setting("mix_playlists", "[]")))
        except (ValueError, TypeError):
            return set()

    def set_mixed(self, playlist_id, on):
        ids = self.mixed()
        (ids.add if on else ids.discard)(playlist_id)
        self.window.library.set_setting("mix_playlists", json.dumps(sorted(ids)))

    def mixing(self):
        return self.playlist is not None and self.playlist in self.mixed()

    def level(self, info):
        effects = self.player.effects
        return level_for(info, effects["bass"] > 0 or effects["treble"] > 0) if self.even() else 1.0

    # The current song

    def play(self, track, path, start):
        """Starts a song from nothing, for the window."""
        self.forget()
        self.now(track, path)
        self.player.play_uri(
            path if isinstance(path, str) else path.as_uri(), start,
            self.level(self.info), self.talk_shape(track, start),
        )
        self.started(track, start)

    def now(self, track, path, info=None):
        self.path = None if isinstance(path, str) else path
        if info is None and self.path:
            info = self.notes.get(track["id"], self.path)
        self.info = info
        self.measured = None

    def talk_shape(self, track, start):
        """Keeps a song low while the DJ talks over its beginning."""
        seconds = self.speech(track, start)
        if not seconds:
            return []
        low = 0.2
        return [(start, low), (start + seconds, low), (start + seconds + 1.5, 1.0)]

    def remember(self, track, path, info):
        """Keeps what was measured, except in a private session: it would show
        which songs were played."""
        if info and not self.window.library.private:
            self.notes.save(track["id"], path, info)

    def measure_now(self):
        window = self.window
        track, path = window.current, self.path
        if self.info is not None or not path or self.measured == track["id"]:
            return
        if not (self.even() or self.mixing()):
            return
        self.measured = track["id"]

        def done(info):
            self.remember(track, path, info)
            if window.current is track and self.path == path:
                self.info = info

        self.background(lambda: measure(path), done, lambda _message: None)

    # The next song

    def coming(self):
        """(place in the queue, song) that follows by itself, or None. Says what
        the window's on_track_end would do."""
        w = self.window
        if (
            not w.current or w.loading or hum_core.is_episode(w.current)
            or w.lyrics_page.typer is not None or w.sleep_after_song
            or not 0 <= w.queue_index < len(w.queue)
        ):
            return None
        if w.loop_mode == "one":
            index = w.queue_index
        elif w.queue_index + 1 < len(w.queue):
            index = w.queue_index + 1
        elif w.loop_mode == "all":
            index = 0
        else:
            return None
        track = w.queue[index]
        return None if hum_core.is_episode(track) else (index, track)

    def forget(self):
        self.ahead = None
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = 0

    def cancel(self):
        """Something changed: the current song just plays to its end."""
        if self.ahead:
            self.forget()
            self.player.unprime()
            self.player.set_following(None)

    def tick(self):
        """Called by the window's clock, a few times a second."""
        w, player = self.window, self.player
        if not w.current or w.loading or not (length := player.duration()):
            return
        self.measure_now()
        level = self.level(self.info)
        if abs(level - player.level) > 0.01 and not player.leaving and player.is_playing():
            player.glide(level)
        following = self.coming()
        if following is None:
            self.cancel()
            return
        track = following[1]
        if self.ahead and (self.ahead["track"]["id"] != track["id"]
                           or self.ahead["generation"] != w.generation):
            self.cancel()
        left = (length - player.position()) / player.effects["speed"]
        if self.ahead is None:
            if left < PREPARE and player.is_playing() and not player.starting():
                self.prepare(track)
        elif self.ahead["state"] == "ready":
            self.arrange(track, length, left)

    def prepare(self, track):
        w = self.window
        ahead = self.ahead = {"track": track, "generation": w.generation, "state": "finding"}
        local = w.library.download_path(track["id"])
        video_id = w.library.video_id(track["id"])
        known = local and self.notes.get(track["id"], local)
        wanted = self.even() or self.mixing()

        def work():
            found_id, path = (video_id, local) if local else find_audio(track, video_id)
            if not playable(path):
                raise hum_core.HumError("That file doesn't play")
            return found_id, path

        def ready(result):
            found_id, path = result
            if found_id:
                w.library.set_video_id(track["id"], found_id)
            info = known or self.notes.get(track["id"], path)
            ahead.update(path=path, info=info)
            if info is not None or not wanted:
                ahead["state"] = "ready"
                return

            def heard(info):
                self.remember(track, path, info)
                ahead.update(info=info, state="ready")

            self.background(lambda: measure(path), heard, lambda _message: heard({}))

        def failed(_message):
            # The window tries again when it's this song's turn, and says so then.
            ahead["state"] = "failed"

        # The window's clock may not have saved the song yet.
        w.library.note_played(track)
        self.background(work, ready, failed)

    def arrange(self, track, length, left):
        """The next song is here: put it behind this one, or on the second deck."""
        w, player, ahead = self.window, self.player, self.ahead
        if player.leaving:
            return
        if ahead.get("way") and player.primed is None:
            ahead["state"] = "failed"  # the second deck couldn't open it
            return
        way, speed = None, player.effects["speed"]
        if w.loop_mode != "one" and player.available:
            next_length = (ahead["info"] or {}).get("last") or track["duration_ms"] / 1000
            way = plan(length, next_length, self.info, ahead["info"], self.crossfade(),
                       self.mixing(), speed)
        if way and self.timer and self.same(way, ahead["wish"]) and (
            player.primed or player.other._priming
        ):
            return  # all set
        ahead["wish"] = way and dict(way)
        if way:
            late = player.position() + 1.5 * speed - way["cut"]
            if late > 0:  # too late for all of it
                ahead["way"] = None
                way.update(cut=way["cut"] + late, length=way["length"] - late,
                           match=1.0, beats=False)
            if way["length"] < SHORTEST:
                way = None
        if way is None:
            ahead["way"] = None
            player.unprime()
            if left < 6 and "moved" not in ahead:
                ahead["moved"] = player.moved()
            if ahead.get("moved"):  # only a real start can change the output
                player.set_following(None)
                return
            player.set_following(
                ahead["path"].as_uri(), self.level(ahead["info"]), self.talk_shape(track, 0.0)
            )
            return
        player.set_following(None)
        if (way["cut"] - player.position()) / speed > 6:
            return
        fade = fade_shape(way["start"], way["length"] * way["match"], out=False)
        player.prime(
            ahead["path"].as_uri(), way["start"], way["match"], self.level(ahead["info"]),
            both(fade, self.talk_shape(track, way["start"])),
        )
        ahead["way"] = way
        if not self.timer:
            self.timer = GLib.timeout_add(40, self.watch)

    @staticmethod
    def same(one, other):
        return bool(other) and all(abs(one[k] - other[k]) < 0.05 for k in ("cut", "length", "start")) \
            and abs(one["match"] - other["match"]) < 1e-4

    def watch(self):
        """Close to the change, looks often enough to start it in time."""
        ahead, player, w = self.ahead, self.player, self.window
        if not ahead or not ahead.get("way") or ahead["generation"] != w.generation:
            self.timer = 0
            return False
        way = ahead["way"]
        before = (way["cut"] - player.position()) / player.effects["speed"]
        if before > 0.6 or not player.is_playing():
            return True
        following = self.coming()
        self.timer = 0
        if not player.primed or not following or following[1]["id"] != ahead["track"]["id"]:
            ahead["way"] = None
            return False  # the window's clock sorts it out
        index, track = following
        player.fade(way["cut"], way["length"])
        self.last = dict(way, id=track["id"])
        self.hand_over(index, track, way["start"])
        return False

    def advanced(self):
        """The song behind this one has started by itself, without a gap."""
        ahead, following = self.ahead, self.coming()
        if not ahead or not following or following[1]["id"] != ahead["track"]["id"]:
            self.window.on_track_end()  # the queue changed at the very last moment
            return
        self.last = {"id": ahead["track"]["id"], "gapless": True}
        self.hand_over(*following)

    def hand_over(self, index, track, start=0.0):
        """The new song is already playing; the window only has to show it."""
        ahead = self.ahead
        self.forget()
        self.now(track, ahead["path"], ahead["info"])
        self.window.queue_index = index
        self.window.start_current(playing=True)
        self.started(track, start)
