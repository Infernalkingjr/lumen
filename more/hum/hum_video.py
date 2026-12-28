"""A few seconds of a song's music video, looping without sound behind the lyrics.

Made to stay light: eight seconds at 240 lines and 12 pictures a second are fetched
once and unpacked once. Showing them is then only swapping small pictures, and that
stops whenever nobody can see it. Off unless turned on in Settings.
"""
import re
import subprocess
import threading
import time
import urllib.parse

from gi.repository import Gdk, GLib, Gtk

import hum_core
import hum_search
from hum_core import HumError

FOLDER = hum_core.DATA_DIR / "video-cache"
LIMIT_BYTES = 50 * 1024 ** 2
SECONDS, RATE = 8, 12
HEIGHT, WIDEST = 240, 480
STILL = 1.5  # average change between pictures (of 255) below which it's just a cover
RETRY_SECONDS = 30 * 24 * 60 * 60
OPACITY = 0.3
NOT_VIDEOS = ("audio", "lyric", "visualizer", "visualiser", "live", "cover", "reaction",
              "remix", "karaoke", "teaser", "behind the scenes", "making", "tutorial",
              "sped up", "slowed", "nightcore", "dance practice", "가사")


def clip_file(track):
    return FOLDER / f"{urllib.parse.quote(track['id'], safe='')[:120]}.mp4"


def pick(lines, track):
    """(video id, length) of the music video among search results, or None."""
    title = hum_search.plain(hum_search.FEATURING.sub("", track["title"]))
    artist = hum_search.song_key(track)[1]
    for line in lines:
        parts = line.split("\t", 3)
        if len(parts) != 4 or not re.fullmatch(r"[\w-]{6,20}", parts[0]):
            continue
        video, length, channel, name = parts
        lowered = name.casefold()
        try:
            length = float(length)
        except ValueError:
            continue
        wanted = f"{track['title']} {track['artist']}".casefold()
        if (title in hum_search.plain(name) and 60 < length < 900
                and artist in hum_search.plain(name + channel)
                and not any(w in lowered and w not in wanted for w in NOT_VIDEOS)):
            return video, length
    return None


def fetch(track):
    """The clip's file, or None when the song has no moving video. Worker threads only."""
    path = clip_file(track)
    missing = path.with_suffix(".none")
    if path.exists():
        path.touch()
        return path
    if missing.exists() and time.time() - missing.stat().st_mtime < RETRY_SECONDS:
        return None
    FOLDER.mkdir(parents=True, exist_ok=True)
    found = pick(hum_core._ytdlp(
        "--flat-playlist", "--print", "%(id)s\t%(duration)s\t%(channel)s\t%(title)s",
        f"ytsearch6:{track['artist']} {track['title']} official music video",
    ).splitlines(), track)
    if not found:
        missing.touch()
        return None
    video, length = found
    start = int(length * 0.4)
    partial = path.with_suffix(".part.mp4")
    partial.unlink(missing_ok=True)
    hum_core._ytdlp(
        "-f", "bv*[height<=240][vcodec^=avc1]/bv*[height<=240]/bv*[height<=360]",
        "--download-sections", f"*{start}-{start + SECONDS}", "--max-filesize", "8M",
        "--no-progress", "--no-mtime", "--no-part", "--force-overwrites",
        "--remux-video", "mp4", "-o", str(partial),
        f"https://www.youtube.com/watch?v={video}",
    )
    if not partial.exists():
        raise HumError("The video didn't come through")
    partial.replace(path)
    prune(keep=path)
    return path


def prune(keep=None):
    files = [p for p in FOLDER.glob("*.mp4")]
    total = sum(p.stat().st_size for p in files)
    for path in sorted(files, key=lambda p: p.stat().st_mtime):
        if total <= LIMIT_BYTES:
            break
        if path != keep:
            total -= path.stat().st_size
            path.unlink(missing_ok=True)


def unpack(path):
    """The clip's pictures as (width, height, [bytes]), or None if nothing moves in it."""
    size = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
         "stream=width,height", "-of", "csv=p=0:s=x", str(path)],
        capture_output=True, text=True, timeout=15,
    ).stdout.strip().split("\n")[0].rstrip("x")
    if not re.fullmatch(r"\d+x\d+", size):
        raise HumError("Couldn't read the video")
    width, height = map(int, size.split("x"))
    width = min(max(round(width / height * HEIGHT / 2) * 2, 2), WIDEST)
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-threads", "1", "-t", str(SECONDS), "-i", str(path), "-an",
         "-vf", f"fps={RATE},scale={width}:{HEIGHT}", "-pix_fmt", "rgb24", "-f", "rawvideo", "-"],
        capture_output=True, timeout=30,
    ).stdout
    step = width * HEIGHT * 3
    pictures = [raw[i:i + step] for i in range(0, len(raw) - step + 1, step)]
    if len(pictures) < RATE or change(pictures) < STILL:
        return None
    return width, HEIGHT, pictures


def change(pictures):
    """How much differs between pictures half a second apart, on a scale to 255."""
    pairs = list(zip(pictures[::RATE // 2], pictures[RATE // 2::RATE // 2]))
    differences = [
        abs(a - b) for one, two in pairs for a, b in zip(one[::997], two[::997])
    ]
    return sum(differences) / max(len(differences), 1)


class LoopingVideo:
    """Shows the clip behind a page while that page is open and the song is playing."""

    def __init__(self, window, page):
        self.window = window
        self.song = None  # the ID of the song the pictures belong to
        self.pictures = []
        self.place = 0
        self.timer = self.watcher = None
        self.loading = False
        self.picture = Gtk.Picture(
            content_fit=Gtk.ContentFit.COVER, can_shrink=True, can_target=False,
            opacity=OPACITY, visible=False,
        )
        self.widget = Gtk.Overlay(child=self.picture)
        self.widget.add_overlay(page)
        self.widget.set_measure_overlay(page, True)

    def turn(self, on):
        if on and not self.watcher:
            self.watcher = GLib.timeout_add(500, self.check)
        elif not on:
            if self.watcher:
                GLib.source_remove(self.watcher)
                self.watcher = None
            self.stop()
            self.forget()

    def seen(self):
        window = self.window
        return (window.stack.get_visible_child_name() == "lyrics" and window.get_mapped()
                and not window.is_suspended() and window.player.is_playing())

    def check(self):
        track = self.window.current
        if track is None or hum_core.is_episode(track):
            self.stop()
            self.forget()
        elif self.song != track["id"] and self.pictures:
            self.stop()
            self.forget()
        if track and not hum_core.is_episode(track) and self.seen():
            if self.song != track["id"]:
                self.load(dict(track))
            elif self.pictures and not self.timer:
                self.timer = GLib.timeout_add(1000 // RATE, self.step)
        else:
            self.stop()
        return True

    def load(self, track):
        if self.loading:
            return
        self.loading, self.song = True, track["id"]

        def work():
            made = None
            try:
                path = fetch(track)
                made = path and unpack(path)
                if path and not made:  # only a still picture
                    path.unlink(missing_ok=True)
                    path.with_suffix(".none").touch()
            except (HumError, OSError, subprocess.SubprocessError):
                pass  # there's simply no video this time
            GLib.idle_add(done, made)

        def done(made):
            self.loading = False
            current = self.window.current
            if not self.watcher or not current or current["id"] != track["id"]:
                self.forget()
                return
            if made:
                width, height, raw = made
                self.pictures = [Gdk.MemoryTexture.new(
                    width, height, Gdk.MemoryFormat.R8G8B8, GLib.Bytes.new(one), width * 3
                ) for one in raw]
                self.place = 0
                self.picture.set_paintable(self.pictures[0])
                self.picture.set_visible(True)

        threading.Thread(target=work, daemon=True).start()

    def step(self):
        if not self.seen():
            self.timer = None
            return False
        self.place = (self.place + 1) % len(self.pictures)
        self.picture.set_paintable(self.pictures[self.place])
        return True

    def stop(self):
        """Keeps the last picture, but nothing runs any more."""
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = None

    def forget(self):
        self.song, self.pictures = None, []
        self.picture.set_paintable(None)
        self.picture.set_visible(False)
