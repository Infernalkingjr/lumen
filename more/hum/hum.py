#!/usr/bin/python3
"""Hum: a small personal music player."""
import collections
import json
import random
import sys
import threading
import time
import zlib
from pathlib import Path

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import Adw, Gdk, GdkPixbuf, Gio, GLib, GObject, Gtk  # noqa: E402

import hum_bridge  # noqa: E402
import hum_browse  # noqa: E402
import hum_core  # noqa: E402
import hum_discord  # noqa: E402
import hum_dj  # noqa: E402
import hum_library  # noqa: E402
import hum_library_ui  # noqa: E402
import hum_lyrics_ui  # noqa: E402
import hum_mix  # noqa: E402
import hum_mpris  # noqa: E402
import hum_podcasts  # noqa: E402
import hum_search  # noqa: E402
import hum_shuffle  # noqa: E402
import hum_theme  # noqa: E402
import hum_wrapped  # noqa: E402
from hum_core import HumError  # noqa: E402

APP_ID = "local.hum.Player"
APP_DIR = Path(__file__).resolve().parent
LOOP_LABELS = {"off": "Loop off", "all": "Loop all", "one": "Loop one"}
LOOP_ICONS = {"off": "hum-loop-symbolic", "all": "hum-loop-symbolic",
              "one": "hum-loop-one-symbolic"}
SWATCHES = 8
THEME = None  # the live theme loader, made on first window
TILE_ART = 148
ROWS_AT_ONCE = 8  # long lists are built in steps this big, so nothing freezes
FIRST_ROWS = 24  # enough to fill the window
SESSION_SONGS = 500
PAGES = {
    "liked": ("Liked songs", "hum-heart-symbolic", "No liked songs yet",
              "Tap the heart on any song to keep it here."),
    "history": ("History", "hum-clock-symbolic", "Nothing played yet",
                "Songs you play will show up here."),
    "queue": ("Queue", "hum-queue-symbolic", "The queue is empty",
              "Play a song or a playlist and it will line up here."),
    "downloads": ("Downloads", "hum-download-symbolic", "No downloads yet",
                  "Press the download button on a song, or Download on a "
                  "playlist or artist, to listen without internet."),
}
PODCAST_SPEEDS = (0.8, 1.0, 1.2, 1.5, 1.75, 2.0)
CACHE_SIZES = (0.5, 1, 2, 5, 10, 20)
SLEEP_CHOICES = (("15 minutes", 15), ("30 minutes", 30), ("45 minutes", 45),
                 ("1 hour", 60), ("2 hours", 120), ("End of this song", "song"))
SHORTCUTS = (
    ("space", "Space", "Play or pause"),
    ("<Control>Right", "Ctrl + →", "Next song"),
    ("<Control>Left", "Ctrl + ←", "Previous song"),
    ("<Control>Up", "Ctrl + ↑", "Volume up"),
    ("<Control>Down", "Ctrl + ↓", "Volume down"),
    ("<Control>f", "Ctrl + F", "Search"),
    ("<Control>y", "Ctrl + Y", "Lyrics"),
    ("<Control>l", "Ctrl + L", "Like the current song"),
    ("<Control>s", "Ctrl + S", "Shuffle on or off"),
    ("<Control>r", "Ctrl + R", "Change loop mode"),
    ("<Alt>Up", "Alt + ↑ or ↓", "Move a song up or down in the queue or a playlist"),
    ("<Control>a", "Ctrl + click", "Select songs. Shift + click selects up to there"),
    ("<Control><Shift>p", "Ctrl + Shift + P", "Private session on or off"),
    ("<Control>comma", "Ctrl + ,", "Settings"),
    ("<Control>q", "Ctrl + Q", "Close Hum"),
)


def format_size(size):
    if size >= 1024 ** 3:
        return f"{size / 1024 ** 3:.1f} GB"
    return f"{size / 1024 ** 2:.0f} MB"


class Downloader:
    """Saves songs for offline listening, one at a time, on a worker thread."""

    def __init__(self, window):
        self.window = window
        self.pending = collections.deque()
        self.waiting = set()  # the IDs in pending
        self.active = None
        self.finished = 0
        self.failed = 0
        self.last_error = ""

    def busy(self, track_id=None):
        if track_id is None:
            return self.active is not None or bool(self.pending)
        return (self.active and self.active["id"] == track_id) or track_id in self.waiting

    def add(self, tracks):
        """Queues songs that aren't saved or queued yet. Returns how many were new."""
        known = self.window.library.downloaded_ids()
        known.update(t["id"] for t in self.pending)
        if self.active:
            known.add(self.active["id"])
        new = []
        for track in tracks:
            if track["id"] not in known:
                known.add(track["id"])
                new.append(dict(track))
        with self.window.library.batch():
            for track in new:
                self.window.library.save_track(track)
        self.pending.extend(new)
        self.waiting.update(t["id"] for t in new)
        self.start_next()
        self.window.on_downloads_changed()
        return len(new)

    def cancel(self):
        self.pending.clear()
        self.waiting.clear()
        self.window.on_downloads_changed()

    def status(self):
        if not self.busy():
            return ""
        left = len(self.pending) + 1
        return f"Downloading {self.active['title']}  ·  {left} left"

    def start_next(self):
        if self.active is not None:
            return
        if not self.pending:
            self.report()
            return
        track = self.active = self.pending.popleft()
        self.waiting.discard(track["id"])
        video_id = self.window.library.video_id(track["id"])

        def done(result):
            found_id, path = result
            try:
                self.window.library.set_video_id(track["id"], found_id)
                self.window.library.save_download(track, path)
            except Exception as error:  # or the queue would wait on this song forever
                failed(f"Couldn't save the download: {error}")
                return
            self.finished += 1
            self.after(track)

        def failed(message):
            self.failed += 1
            self.last_error = message
            self.after(track)

        run_in_background(
            lambda: hum_core.download_track(track, video_id), done, failed
        )

    def after(self, track):
        self.active = None
        self.start_next()
        self.window.on_downloads_changed(finished=track)

    def report(self):
        if not (self.finished or self.failed):
            return
        message = f"Downloaded {self.finished} song" + ("" if self.finished == 1 else "s")
        if self.failed:
            message += f". {self.failed} failed: {self.last_error}"
        self.finished = self.failed = 0
        self.window.toast(message)


def run_in_background(work, done, failed):
    """Runs work() on a thread, then done(result) or failed(message) on the UI thread."""

    def runner():
        try:
            result = work()
        except HumError as error:
            GLib.idle_add(failed, str(error))
        except Exception as error:  # keep the UI alive on anything unexpected
            GLib.idle_add(failed, f"Something went wrong: {error}")
        else:
            GLib.idle_add(done, result)

    threading.Thread(target=runner, daemon=True).start()


def format_time(seconds):
    seconds = int(seconds)
    if seconds >= 3600:
        return f"{seconds // 3600}:{seconds // 60 % 60:02d}:{seconds % 60:02d}"
    return f"{seconds // 60}:{seconds % 60:02d}"


def load_look():
    """Loads Hum's icons and styles; colours follow the Omarchy theme."""
    global THEME
    display = Gdk.Display.get_default()
    Gtk.IconTheme.get_for_display(display).add_search_path(str(APP_DIR / "icons"))
    if THEME is None:
        THEME = hum_theme.ThemeStyle(APP_DIR / "style.css")


class CoverLoader:
    """Loads covers off the UI thread, newest request first.

    Songs that need a MusicBrainz lookup go through one worker first, so a long
    backlog can't hold up covers that are ready, or hog the shared rate limit.
    """

    CACHE_SIZE = 300
    RETRY_SECONDS = 60  # after a miss, which may only have been the connection

    def __init__(self):
        self.textures = collections.OrderedDict()
        self.waiting = {}
        self.missed = {}  # song -> when its cover couldn't be had
        self.condition = threading.Condition()
        self.fast, self.slow = collections.deque(), collections.deque()
        for _ in range(6):
            threading.Thread(target=self.download_worker, daemon=True).start()
        threading.Thread(target=self.lookup_worker, daemon=True).start()

    def request(self, track, callback):
        track_id = track["id"]
        if track_id in self.textures:
            self.textures.move_to_end(track_id)
            callback(self.textures[track_id])
        elif time.monotonic() - self.missed.get(track_id, -1e9) < self.RETRY_SECONDS:
            return
        elif track_id in self.waiting:
            self.waiting[track_id].append(callback)
        else:
            self.waiting[track_id] = [callback]
            queue = self.slow if hum_core.needs_cover_lookup(track) else self.fast
            with self.condition:
                queue.append(dict(track))
                self.condition.notify_all()

    def lookup_worker(self):
        while True:
            with self.condition:
                while not self.slow:
                    self.condition.wait()
                track = self.slow.pop()
            try:
                track = hum_core.with_cover_ids(track)
            except Exception:  # an odd answer must not end this thread
                track = {**track, "cover_unsure": True}
            with self.condition:
                self.fast.append(track)
                self.condition.notify_all()

    def download_worker(self):
        while True:
            with self.condition:
                while not self.fast:
                    self.condition.wait()
                track = self.fast.pop()
            texture = None
            try:
                path = hum_core.fetch_cover(track)
                if path:
                    try:
                        texture = Gdk.Texture.new_from_filename(str(path))
                    except GLib.Error:
                        path.unlink(missing_ok=True)  # not a real image
            except Exception:  # a missing cover must never disturb anything else
                pass
            GLib.idle_add(self.deliver, track["id"], texture)

    def deliver(self, track_id, texture):
        callbacks = self.waiting.pop(track_id, [])
        if texture is None:
            self.missed[track_id] = time.monotonic()
            return False
        self.missed.pop(track_id, None)
        self.textures[track_id] = texture
        while len(self.textures) > self.CACHE_SIZE:
            self.textures.popitem(last=False)
        for callback in callbacks:
            callback(texture)
        return False


COVERS = None


class Art(Gtk.Overlay):
    """A square or round picture: a colored tile, replaced by the cover once it loads."""

    def __init__(self, size, round_shape=False):
        super().__init__(halign=Gtk.Align.START, valign=Gtk.Align.CENTER)
        self.add_css_class("art")
        if round_shape:
            self.add_css_class("round")
        if size < 80:
            self.add_css_class("art-small")
        self.set_overflow(Gtk.Overflow.HIDDEN)
        self.swatch = None
        self.wanted = None
        self.fallback = Gtk.Label(justify=Gtk.Justification.CENTER)
        self.fallback.add_css_class("art-fallback")
        self.fallback.add_css_class(
            "art-text-s" if size < 80 else "art-text-m" if size < 200 else "art-text-l"
        )
        self.fallback.set_size_request(size, size)
        self.set_child(self.fallback)
        self.picture = Gtk.Picture(
            content_fit=Gtk.ContentFit.COVER, can_shrink=True, can_target=False
        )
        self.add_overlay(self.picture)

    def set_seed(self, text):
        """Shows just the colored tile, picked from this text."""
        self.wanted = None
        self.picture.set_paintable(None)
        if self.swatch:
            self.fallback.remove_css_class(self.swatch)
        self.swatch = f"swatch-{zlib.crc32(text.casefold().encode()) % SWATCHES}"
        self.fallback.add_css_class(self.swatch)
        letter = next((c for c in text if c.isalnum()), "")
        self.fallback.set_label(letter.upper() or "♪")

    def set_image(self, path, seed):
        """Shows a picture file, such as a playlist's own cover."""
        self.set_seed(seed)
        try:
            self.picture.set_paintable(Gdk.Texture.new_from_filename(str(path)))
        except GLib.Error:
            pass

    def set_track(self, track):
        self.set_seed(track.get("album") or hum_core.first_artist(track["artist"]))
        self.fallback.set_label(
            next((c for c in hum_core.first_artist(track["artist"]) if c.isalnum()), "♪").upper()
        )
        self.wanted = track["id"]

        def loaded(texture):
            if self.wanted == track["id"]:
                self.picture.set_paintable(texture)

        COVERS.request(track, loaded)


def page_scroller(child):
    """The scrolling, width-limited frame that every page sits in."""
    clamp = Adw.Clamp(maximum_size=1240, tightening_threshold=900, child=child)
    scroller = Gtk.ScrolledWindow(vexpand=True, hexpand=True, child=clamp)
    scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
    return scroller


def page_box():
    box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
    box.set_margin_start(28)
    box.set_margin_end(28)
    box.set_margin_top(6)
    box.set_margin_bottom(28)
    return box


def page_title(text):
    label = Gtk.Label(label=text, xalign=0, ellipsize=3)
    label.add_css_class("page-title")
    return label


def sub_label(text=""):
    label = Gtk.Label(label=text, xalign=0, ellipsize=3)
    label.add_css_class("page-sub")
    return label


def icon_button(icon, tooltip, *classes):
    button = Gtk.Button(icon_name=icon, tooltip_text=tooltip, valign=Gtk.Align.CENTER)
    for name in classes:
        button.add_css_class(name)
    return button


def pill_button(icon, text, main=False):
    content = Gtk.Box(spacing=8)
    content.append(Gtk.Image(icon_name=icon))
    content.append(Gtk.Label(label=text))
    button = Gtk.Button(child=content, valign=Gtk.Align.CENTER)
    button.add_css_class("pill-action")
    if main:
        button.add_css_class("suggested-action")
    return button


def song_summary(tracks):
    if not tracks:
        return ""
    minutes = sum(t.get("duration_ms") or 0 for t in tracks) // 60000
    songs = f"{len(tracks)} song" + ("" if len(tracks) == 1 else "s")
    return f"{songs}  ·  {minutes} min" if minutes else songs


def track_list():
    listbox = Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE)
    listbox.add_css_class("track-list")
    listbox.set_valign(Gtk.Align.START)
    return listbox


def tile_grid():
    grid = Gtk.FlowBox(
        selection_mode=Gtk.SelectionMode.NONE, homogeneous=True,
        min_children_per_line=2, max_children_per_line=12,
        column_spacing=4, row_spacing=8, valign=Gtk.Align.START,
    )
    return grid


def children_of(box):
    child = box.get_first_child()
    while child:
        yield child
        child = child.get_next_sibling()


class HumWindow(hum_library_ui.LibraryFeatures, Adw.ApplicationWindow):
    def __init__(self, app):
        hum_library_ui.use(sys.modules[__name__])
        super().__init__(application=app, title="Hum")
        global COVERS
        load_look()
        if COVERS is None:
            COVERS = CoverLoader()
        self.set_default_size(1180, 780)
        self.set_size_request(640, 500)
        self.library = hum_library.Library()
        self.library.import_spotube_history()
        self.home_building = False
        self.home_stale = False
        self.home_count = 0
        self.player = hum_mix.MixPlayer(
            self.on_track_end, self.on_player_error, lambda: self.flow.advanced()
        )
        self.flow = hum_mix.Flow(self, run_in_background)
        self.dj = hum_dj.DJ(self, run_in_background)

        self.queue = []
        self.queue_index = -1
        self.current = None
        self.generation = 0  # ignores audio lookups for tracks skipped since
        self.retried = False
        self.recorded = False
        self.loading = False
        self.hold = False  # paused while still loading: don't start by itself
        self.search_results = []
        self.search_artist_results = []
        self.search_number = 0
        self.artist_dialog = None
        self.collection_dialog = None
        self.made_building = False
        self.selected_playlist = None
        self.syncing_likes = False
        self.shuffle = False
        self.unshuffled = None  # the queue's order before shuffling
        self.resume_at = None  # where to pick up the restored song
        self.finding = None  # the song we're finding a follow-up for
        self.sleep_deadline = None
        self.sleep_after_song = False
        self.settings_dialog = None
        self.last_offer = None
        self.volume_timer = None
        self.session_saved = None
        self.ticks = 0
        self.before_lyrics = None
        hum_core.CACHE_LIMIT_BYTES = int(
            float(self.library.setting("cache_gb", "1")) * 1024 ** 3
        )
        self.downloader = Downloader(self)
        self.downloaded = self.library.downloaded_ids()
        self.lists = {}  # list name -> box, tracks, playlist id and page widgets

        self.compact = Adw.Breakpoint.new(
            Adw.BreakpointCondition.parse("max-width: 1060sp")
        )
        self.stack = Gtk.Stack(
            transition_type=Gtk.StackTransitionType.CROSSFADE, transition_duration=140
        )
        self.stack.add_named(self.build_home_page(), "home")
        self.stack.add_named(self.build_search_page(), "search")
        self.stack.add_named(self.build_artists_page(), "artists")
        self.podcasts_page = hum_podcasts.PodcastsPage(self, sys.modules[__name__])
        self.stack.add_named(self.podcasts_page, "podcasts")
        dj_page = page_box()
        dj_page.append(hum_dj.DJPage(self.dj, page_title, sub_label, pill_button))
        self.stack.add_named(page_scroller(dj_page), "dj")
        self.stack.add_named(self.build_simple_page("liked"), "liked")
        self.stack.add_named(self.build_playlists_page(), "playlists")
        self.stack.add_named(self.build_simple_page("history"), "history")
        self.stack.add_named(self.build_simple_page("queue"), "queue")
        self.stack.add_named(self.build_simple_page("downloads"), "downloads")
        self.lyrics_page = hum_lyrics_ui.LyricsPage(
            self, page_title, sub_label, pill_button, icon_button
        )
        self.stack.add_named(self.behind_lyrics(self.lyrics_page), "lyrics")
        self.wrapped_page = hum_wrapped.WrappedPage(
            self, Art, page_title, sub_label, pill_button, icon_button
        )
        wrapped_scroller = Gtk.ScrolledWindow(child=self.wrapped_page, vexpand=True)
        wrapped_scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.stack.add_named(wrapped_scroller, "wrapped")
        self.stack.connect("notify::visible-child", self.on_page_changed)

        self.bridge = hum_bridge.Bridge()
        self.presence = hum_discord.DiscordPresence()
        self.presence_sent = None
        self.discord_status = None
        sidebar = self.build_sidebar()
        self.apply_discord_settings()

        main_header = Adw.HeaderBar(show_start_title_buttons=False)
        main_header.set_title_widget(Gtk.Box())
        main = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, hexpand=True)
        main.add_css_class("hum-main")
        main.append(main_header)
        main.append(self.stack)
        self.toasts = Adw.ToastOverlay(child=main, hexpand=True, vexpand=True)

        panes = Gtk.Box(vexpand=True)
        panes.append(sidebar)
        panes.append(self.toasts)
        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        root.append(panes)
        root.append(self.build_pick_bar())
        root.append(self.build_player_bar())
        self.set_content(root)
        self.add_breakpoint(self.compact)

        self.set_loop_mode(self.library.setting("loop", "off"))
        self.show_shuffle(self.setting_on("shuffle"))
        volume = float(self.library.setting("volume", "0.8"))
        self.volume.set_value(volume)
        self.player.set_volume(volume)
        self.load_sound()
        self.add_shortcuts()
        self.setup_library_features()
        self.media = hum_mpris.MediaControls(self, self.cover_if_saved)
        if self.setting_on("resume", True):
            self.restore_session()
        if self.setting_on("auto_download"):
            self.downloader.add(self.library.all_playlist_tracks())
        GLib.timeout_add(400, self.tick)
        self.connect("close-request", self.on_close)
        self.refresh_visible()

    def setting_on(self, key, default=False):
        return self.library.setting(key, "1" if default else "0") == "1"

    def cover_if_saved(self, track):
        path = hum_core.cover_file(track)
        return path if path.exists() else None

    # ------------------------------------------------------------- frame

    def build_sidebar(self):
        sidebar = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        sidebar.add_css_class("hum-sidebar")
        sidebar.set_size_request(224, -1)
        self.compact.add_setter(sidebar, "width-request", 76)

        header = Adw.HeaderBar(show_end_title_buttons=False)
        brand = Gtk.Box(spacing=10)
        mark = Gtk.Image(
            icon_name="hum-note-symbolic",
            halign=Gtk.Align.CENTER, valign=Gtk.Align.CENTER,
        )
        mark.add_css_class("brand-mark")
        brand.append(mark)
        name = Gtk.Label(label="Hum")
        name.add_css_class("brand-name")
        brand.append(name)
        self.compact.add_setter(name, "visible", False)
        header.set_title_widget(Gtk.Box())
        header.pack_start(brand)
        sidebar.append(header)

        self.nav = Gtk.ListBox(selection_mode=Gtk.SelectionMode.SINGLE)
        self.nav.add_css_class("nav")
        self.nav.set_margin_top(8)
        for page, text, icon in (
            ("home", "Home", "hum-home-symbolic"),
            ("search", "Search", "hum-search-symbolic"),
            ("artists", "Artists", "hum-person-symbolic"),
            ("podcasts", "Podcasts", "hum-mic-symbolic"),
            ("dj", "DJ", "hum-dj-symbolic"),
            ("liked", "Liked", "hum-heart-symbolic"),
            ("playlists", "Playlists", "hum-playlists-symbolic"),
            ("history", "History", "hum-clock-symbolic"),
            ("wrapped", "Wrapped", "hum-sparkle-symbolic"),
            ("queue", "Queue", "hum-queue-symbolic"),
            ("lyrics", "Lyrics", "hum-lyrics-symbolic"),
            ("downloads", "Downloads", "hum-download-symbolic"),
        ):
            content = Gtk.Box(spacing=14)
            content.append(Gtk.Image(icon_name=icon))
            label = Gtk.Label(label=text, xalign=0, hexpand=True)
            content.append(label)
            self.compact.add_setter(label, "visible", False)
            if page == "downloads":
                self.download_badge = Gtk.Label(visible=False)
                self.download_badge.add_css_class("badge")
                content.append(self.download_badge)
            row = Gtk.ListBoxRow(child=content, tooltip_text=text)
            row.page = page
            self.nav.append(row)
            if page == "home":
                self.nav.select_row(row)
        self.nav.connect("row-selected", self.on_nav_selected)
        sidebar.append(self.nav)
        sidebar.append(Gtk.Box(vexpand=True))

        def side_button(icon, text, tooltip):
            content = Gtk.Box(spacing=14)
            content.append(Gtk.Image(icon_name=icon))
            label = Gtk.Label(label=text, xalign=0)
            content.append(label)
            self.compact.add_setter(label, "visible", False)
            button = Gtk.Button(child=content, tooltip_text=tooltip)
            button.add_css_class("flat")
            button.add_css_class("side-action")
            button.set_margin_start(10)
            button.set_margin_end(10)
            return button

        sidebar.append(self.build_private_sign(side_button))
        self.settings_button = side_button(
            "hum-gear-symbolic", "Settings", "Settings (Ctrl+,)"
        )
        self.settings_button.set_margin_bottom(10)
        self.settings_button.connect("clicked", self.open_settings)
        sidebar.append(self.settings_button)
        return sidebar

    def on_nav_selected(self, _list, row):
        if row is not None:
            self.stack.set_visible_child_name(row.page)

    def on_page_changed(self, *_):
        name = self.stack.get_visible_child_name()
        for row in children_of(self.nav):
            if row.page == name and not row.is_selected():
                self.nav.select_row(row)
        self.refresh_visible()

    # ------------------------------------------------------------- pages

    def build_home_page(self):
        page = page_box()
        top = Gtk.Box(spacing=12)
        words = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4, hexpand=True)
        words.append(page_title("Home"))
        status = Gtk.Box(spacing=8)
        self.home_spinner = Adw.Spinner(visible=False)
        status.append(self.home_spinner)
        self.home_status = sub_label()
        status.append(self.home_status)
        words.append(status)
        top.append(words)
        self.home_refresh = icon_button(
            "hum-refresh-symbolic", "New recommendations", "flat"
        )
        self.home_refresh.connect("clicked", lambda *_: self.build_home())
        top.append(self.home_refresh)
        page.append(top)
        self.home_body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        page.append(self.home_body)
        return page_scroller(page)

    def build_artists_page(self):
        page = page_box()
        page.append(page_title("Artists"))
        self.artists_summary = sub_label()
        self.artists_summary.set_margin_bottom(18)
        page.append(self.artists_summary)
        self.artists_empty = Adw.StatusPage(
            icon_name="hum-person-symbolic", title="No artists yet",
            description="Search for an artist and press Follow.",
        )
        page.append(self.artists_empty)
        self.artists_box = tile_grid()
        page.append(self.artists_box)
        return page_scroller(page)

    def build_search_page(self):
        page = page_box()
        page.append(page_title("Search"))
        self.search_entry = Gtk.SearchEntry(
            placeholder_text="Songs, artists or albums, then press Enter"
        )
        self.search_entry.add_css_class("search-big")
        self.search_entry.set_margin_top(16)
        self.search_entry.connect("activate", lambda *_: self.do_search())
        self.search_entry.connect("search-changed", self.on_search_changed)
        page.append(self.search_entry)
        self.yours_label = self.section_label("In your library")
        self.yours_label.set_visible(False)
        page.append(self.yours_label)
        yours = track_list()
        yours.set_visible(False)
        page.append(yours)
        self.register_list("yours", yours)
        self.yours_open = None  # the search whose matches are all shown
        self.yours_all = Gtk.Button(visible=False, halign=Gtk.Align.START)
        self.yours_all.add_css_class("flat")
        self.yours_all.connect("clicked", lambda *_: self.show_all_yours())
        page.append(self.yours_all)
        self.search_status = Gtk.Label(visible=False)
        self.search_status.add_css_class("search-hint")
        page.append(self.search_status)
        self.browse_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.browse_box.append(self.section_label("Browse charts"))
        genres = Gtk.FlowBox(
            selection_mode=Gtk.SelectionMode.NONE, homogeneous=True, column_spacing=10,
            row_spacing=10, min_children_per_line=2, max_children_per_line=6,
        )
        for place, (genre, name) in enumerate(hum_browse.CHARTS):
            button = Gtk.Button(child=Gtk.Label(label=name, xalign=0, yalign=1, ellipsize=3))
            button.add_css_class("genre")
            button.add_css_class(f"swatch-{place % SWATCHES}")
            button.set_size_request(140, 72)
            button.connect("clicked", lambda _b, g=genre, n=name: self.open_collection(
                {"id": f"chart:{g}", "title": n, "subtitle": "Most popular right now"},
                lambda: hum_browse.chart(g, n),
            ))
            genres.append(Gtk.FlowBoxChild(child=button, focusable=False))
        self.browse_box.append(genres)
        page.append(self.browse_box)

        self.search_artists_label = self.section_label("Artists")
        self.search_artists_box = tile_grid()
        self.search_songs_label = self.section_label("Songs")
        self.search_albums_label = self.section_label("Albums")
        self.search_albums_box = tile_grid()
        songs = track_list()
        # Songs first, so the popular ones are right at the top.
        for widget in (self.search_songs_label, songs,
                       self.search_artists_label, self.search_artists_box,
                       self.search_albums_label, self.search_albums_box):
            widget.set_visible(False)
            page.append(widget)
        self.register_list("search", songs)
        return page_scroller(page)

    def section_label(self, text):
        label = Gtk.Label(label=text, xalign=0, ellipsize=3)
        label.add_css_class("section-title")
        return label

    def build_simple_page(self, name):
        title, icon, empty_title, empty_text = PAGES[name]
        page = page_box()
        top = Gtk.Box(spacing=10)
        words = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4, hexpand=True)
        words.append(page_title(title))
        summary = sub_label()
        words.append(summary)
        top.append(words)
        top.set_margin_bottom(18)
        actions = Gtk.Box(spacing=8, valign=Gtk.Align.CENTER)
        if name == "queue":
            clear = pill_button("hum-cross-symbolic", "Clear")
            clear.set_tooltip_text("Remove everything except the current song")
            clear.connect("clicked", lambda *_: self.clear_queue())
            actions.append(clear)
        else:
            play = pill_button("hum-play-symbolic", "Play", main=True)
            play.connect("clicked", lambda *_: self.play_named(name))
            shuffle = pill_button("hum-shuffle-symbolic", "Shuffle")
            shuffle.connect("clicked", lambda *_: self.play_named(name, shuffled=True))
            actions.append(play)
            actions.append(shuffle)
        if name == "liked":
            save = pill_button("hum-download-symbolic", "Download")
            save.connect("clicked", lambda *_: self.download_named("liked"))
            actions.append(save)
        top.append(actions)
        page.append(top)
        if name == "downloads":
            self.download_progress = Gtk.Box(spacing=10, visible=False)
            self.download_progress.add_css_class("download-progress")
            self.download_progress.set_margin_bottom(14)
            self.download_progress.append(Adw.Spinner())
            self.download_status = Gtk.Label(xalign=0, hexpand=True, ellipsize=3)
            self.download_progress.append(self.download_status)
            cancel = Gtk.Button(label="Cancel the rest", valign=Gtk.Align.CENTER)
            cancel.add_css_class("flat")
            cancel.connect("clicked", lambda *_: self.downloader.cancel())
            self.download_progress.append(cancel)
            page.append(self.download_progress)
        empty = Adw.StatusPage(icon_name=icon, title=empty_title, description=empty_text)
        page.append(empty)
        listbox = track_list()
        if name in ("liked", "history", "downloads"):
            page.append(self.filter_entry(listbox))
        page.append(listbox)
        self.register_list(name, listbox, summary=summary, empty=empty, actions=actions)
        return page_scroller(page)

    def filter_entry(self, listbox):
        """A box that hides the songs that don't match what you type."""
        entry = Gtk.SearchEntry(placeholder_text="Find in this list")
        entry.set_margin_bottom(12)

        def matches(row):
            track = getattr(row, "track", None)
            text = entry.get_text().casefold().split()
            if not text or not track:
                return True
            words = f"{track['title']} {track['artist']} {track['album']}".casefold()
            return all(word in words for word in text)

        listbox.set_filter_func(matches)
        listbox.matches = matches
        entry.connect("search-changed", lambda *_: (
            self.grow_for_filter(listbox, bool(entry.get_text().strip())),
            listbox.invalidate_filter(),
        ))
        listbox.bind_property("visible", entry, "visible", GObject.BindingFlags.SYNC_CREATE)
        return entry

    def download_named(self, name):
        self.download_many(self.lists[name]["tracks"])

    def play_named(self, name, shuffled=False):
        tracks = list(self.lists[name]["tracks"])
        if not tracks:
            return
        if shuffled:
            tracks = self.mixed_up(tracks)
        self.play_list(tracks, 0, name)

    def build_playlists_page(self):
        page = Gtk.Box(spacing=20)
        page.set_margin_start(28)
        page.set_margin_end(28)
        page.set_margin_top(6)
        page.set_margin_bottom(20)

        side = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        side.add_css_class("playlist-side")
        side.set_size_request(250, -1)
        side.set_hexpand(False)  # or the name box would widen it
        self.compact.add_setter(side, "width-request", 180)
        self.new_playlist = Gtk.Entry(placeholder_text="New playlist name")
        self.new_playlist.connect("activate", self.on_new_playlist)
        first = Gtk.Box(spacing=4)
        self.new_playlist.set_hexpand(True)
        first.append(self.new_playlist)
        more = icon_button("hum-more-symbolic", "More ways to make one", "flat", "circular")
        more.connect("clicked", self.show_new_menu)
        first.append(more)
        side.append(first)
        bring = Gtk.Button(label="Import from Spotify…")
        bring.connect("clicked", lambda *_: self.import_spotify())
        side.append(bring)
        side_scroller = Gtk.ScrolledWindow(vexpand=True)
        side_scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.playlist_list = Gtk.ListBox(selection_mode=Gtk.SelectionMode.SINGLE)
        self.playlist_list.add_css_class("playlist-list")
        self.playlist_list.connect("row-selected", self.on_playlist_selected)
        side_scroller.set_child(self.playlist_list)
        side.append(side_scroller)
        page.append(side)

        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        top = Gtk.Box(spacing=18)
        top.set_margin_bottom(18)
        self.playlist_art = Art(120)
        cover_click = Gtk.GestureClick()
        cover_click.connect("released", lambda *_: self.choose_playlist_cover())
        self.playlist_art.add_controller(cover_click)
        self.playlist_art.set_tooltip_text("Click to choose a cover image")
        self.playlist_art.set_cursor(Gdk.Cursor.new_from_name("pointer"))
        top.append(self.playlist_art)
        words = Gtk.Box(
            orientation=Gtk.Orientation.VERTICAL, spacing=6, hexpand=True,
            valign=Gtk.Align.CENTER,
        )
        self.playlist_title = page_title("Create or pick a playlist")
        words.append(self.playlist_title)
        self.playlist_summary = sub_label()
        words.append(self.playlist_summary)
        buttons = Adw.WrapBox(child_spacing=8, line_spacing=8)
        buttons.set_margin_top(6)
        self.play_playlist = pill_button("hum-play-symbolic", "Play", main=True)
        self.play_playlist.connect("clicked", self.on_play_playlist)
        buttons.append(self.play_playlist)
        self.shuffle_playlist = pill_button("hum-shuffle-symbolic", "Shuffle")
        self.shuffle_playlist.connect(
            "clicked", lambda *_: self.play_named("playlist", shuffled=True)
        )
        buttons.append(self.shuffle_playlist)
        self.download_playlist = pill_button("hum-download-symbolic", "Download")
        self.download_playlist.connect(
            "clicked", lambda *_: self.download_named("playlist")
        )
        buttons.append(self.download_playlist)
        self.mix_playlist = pill_button("hum-mix-symbolic", "Mix")
        self.mix_playlist.set_tooltip_text(
            "Blend the songs into each other, on the beat where it can be heard clearly"
        )
        self.mix_playlist.connect("clicked", self.on_mix_playlist)
        buttons.append(self.mix_playlist)
        self.playlist_menu = icon_button(
            "hum-more-symbolic", "Cover, rename or delete", "flat", "circular"
        )
        self.playlist_menu.connect("clicked", self.show_playlist_menu)
        buttons.append(self.playlist_menu)
        words.append(buttons)
        top.append(words)
        body.append(top)
        self.playlist_empty = Adw.StatusPage(
            icon_name="hum-plus-symbolic", title="No songs here yet",
            description="Press + on any song to add it.",
        )
        body.append(self.playlist_empty)
        listbox = track_list()
        body.append(self.filter_entry(listbox))
        body.append(listbox)
        self.register_list("playlist", listbox, summary=self.playlist_summary)
        body.set_hexpand(True)
        scroller = Gtk.ScrolledWindow(vexpand=True, hexpand=True, child=body)
        scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        page.append(scroller)
        return page

    def build_player_bar(self):
        bar = Gtk.CenterBox()
        bar.add_css_class("player-bar")

        left = Gtk.Box(spacing=12)
        left.set_size_request(270, -1)
        self.compact.add_setter(left, "width-request", 170)
        self.now_art = Art(58)
        self.now_art.set_seed("")
        left.append(self.now_art)
        labels = Gtk.Box(
            orientation=Gtk.Orientation.VERTICAL, valign=Gtk.Align.CENTER, hexpand=True
        )
        self.now_title = Gtk.Label(
            label="Nothing playing", xalign=0, ellipsize=3, max_width_chars=1, hexpand=True
        )
        self.now_title.add_css_class("now-title")
        self.now_artist = Gtk.Label(
            label="", xalign=0, ellipsize=3, max_width_chars=1, hexpand=True
        )
        self.now_artist.add_css_class("now-artist")
        labels.append(self.now_title)
        labels.append(self.now_artist)
        left.append(labels)
        self.now_like = Gtk.ToggleButton(
            icon_name="hum-heart-symbolic", tooltip_text="Like",
            valign=Gtk.Align.CENTER, sensitive=False,
        )
        self.now_like.add_css_class("flat")
        self.now_like.add_css_class("circular")
        self.now_like.add_css_class("like")
        self.now_like.connect("toggled", self.on_now_like)
        left.append(self.now_like)
        bar.set_start_widget(left)

        middle = Gtk.Box(
            orientation=Gtk.Orientation.VERTICAL, spacing=2, hexpand=True,
            valign=Gtk.Align.CENTER,
        )
        middle.set_margin_start(20)
        middle.set_margin_end(20)
        controls = Gtk.Box(spacing=6, halign=Gtk.Align.CENTER)
        previous = icon_button("hum-previous-symbolic", "Previous", "transport")
        previous.connect("clicked", lambda *_: self.previous())
        self.play_button = icon_button("hum-play-symbolic", "Play or pause", "play-big")
        self.play_button.connect("clicked", lambda *_: self.toggle_play())
        following = icon_button("hum-next-symbolic", "Next", "transport")
        following.connect("clicked", lambda *_: self.next())
        self.skip_back = Gtk.Button(label="−15", tooltip_text="Back 15 seconds")
        self.skip_back.connect("clicked", lambda *_: self.skip(-15))
        self.skip_ahead = Gtk.Button(label="+30", tooltip_text="Ahead 30 seconds")
        self.skip_ahead.connect("clicked", lambda *_: self.skip(30))
        self.speed_button = Gtk.Button(label="1×", tooltip_text="Podcast speed")
        self.speed_button.connect("clicked", self.show_speed_menu)
        for button in (self.skip_back, self.skip_ahead, self.speed_button):
            button.add_css_class("transport")
            button.add_css_class("skip")
            button.set_valign(Gtk.Align.CENTER)
            button.set_visible(False)
        for button in (previous, self.skip_back, self.play_button, self.skip_ahead,
                       following, self.speed_button):
            controls.append(button)
        middle.append(controls)

        seek = Gtk.Box(spacing=10)
        self.elapsed = Gtk.Label(label="0:00", width_chars=5, xalign=1)
        self.elapsed.add_css_class("time")
        seek.append(self.elapsed)
        self.seek_bar = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 1, 1)
        self.seek_bar.add_css_class("slim")
        self.seek_bar.set_hexpand(True)
        self.seek_bar.set_draw_value(False)
        self.seek_bar.connect("change-value", self.on_seek)
        seek.append(self.seek_bar)
        self.total = Gtk.Label(label="0:00", width_chars=5, xalign=0)
        self.total.add_css_class("time")
        seek.append(self.total)
        middle.append(seek)
        bar.set_center_widget(middle)

        right = Gtk.Box(spacing=4, halign=Gtk.Align.END)
        right.set_size_request(300, -1)
        self.compact.add_setter(right, "width-request", 90)
        self.shuffle_button = icon_button("hum-shuffle-symbolic", "Shuffle off", "transport")
        self.shuffle_button.connect("clicked", lambda *_: self.set_shuffle(not self.shuffle))
        how = Gtk.GestureClick(button=Gdk.BUTTON_SECONDARY)
        how.connect("pressed", self.show_shuffle_menu)
        self.shuffle_button.add_controller(how)
        right.append(self.shuffle_button)
        self.loop_button = icon_button("hum-loop-symbolic", "Loop off", "transport")
        self.loop_button.connect("clicked", lambda *_: self.cycle_loop())
        right.append(self.loop_button)
        self.sleep_button = icon_button("hum-moon-symbolic", "Sleep timer", "transport")
        self.sleep_button.connect("clicked", self.show_sleep_menu)
        right.append(self.sleep_button)
        self.sound_button = icon_button("hum-sliders-symbolic", "Sound: speed, bass, effects", "transport")
        self.sound_button.connect("clicked", self.show_sound_panel)
        right.append(self.sound_button)
        lyrics = icon_button("hum-lyrics-symbolic", "Lyrics (Ctrl+Y)", "transport")
        lyrics.connect("clicked", lambda *_: self.toggle_lyrics())
        right.append(lyrics)
        queue = icon_button("hum-queue-symbolic", "Queue", "transport")
        queue.connect("clicked", lambda *_: self.stack.set_visible_child_name("queue"))
        right.append(queue)
        speaker = Gtk.Image(icon_name="hum-volume-symbolic")
        speaker.set_margin_start(6)
        right.append(speaker)
        self.compact.add_setter(speaker, "visible", False)
        self.volume = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 1, 0.05)
        self.volume.add_css_class("slim")
        self.volume.set_size_request(110, -1)
        self.volume.set_valign(Gtk.Align.CENTER)
        self.volume.set_draw_value(False)
        self.volume.connect("value-changed", self.on_volume)
        right.append(self.volume)
        self.compact.add_setter(self.volume, "visible", False)
        bar.set_end_widget(right)
        return bar

    # ------------------------------------------------------- track lists

    def register_list(self, name, box, summary=None, empty=None, actions=None, tiles=False):
        self.lists[name] = {
            "box": box, "tracks": [], "playlist": None,
            "summary": summary, "empty": empty, "actions": actions, "tiles": tiles,
        }
        if not tiles:
            box.connect(
                "row-activated",
                lambda _box, row: self.pick_row(name, row) or self.play_list(
                    self.lists[name]["tracks"], row.get_index(), name
                ),
            )

    def fill(self, name, tracks, playlist_id=None):
        """Shows these songs in a list. The first screenful is there right away and
        the rest of a long list follows as you scroll, without freezing the window."""
        entry = self.lists[name]
        same_list = entry["tracks"] and entry["playlist"] == playlist_id
        if same_list and self.refresh_rows(name, tracks):
            return
        gone = self.one_gone(name, tracks) if same_list else None
        entry["tracks"], entry["playlist"] = tracks, playlist_id
        box = entry["box"]
        if gone:  # one song taken out: no need to build the others again
            box.remove(gone)
            entry["built"] -= 1
            self.grow(name)
            self.show_filled(entry)
            return
        first = len(tracks)
        if not entry["tiles"]:
            first = FIRST_ROWS
            scroller = box.get_ancestor(Gtk.ScrolledWindow)
            if same_list and scroller:  # keep the place you had scrolled to
                place = scroller.get_vadjustment()
                first += int(place.get_value() + place.get_page_size()) // 50
        entry["filling"] = object()  # stops the steps of an earlier fill
        box.remove_all()
        self.add_rows(name, entry, 0, first)
        entry["built"] = min(first, len(tracks))
        self.grow(name)
        self.show_filled(entry)

    def one_gone(self, name, tracks):
        """The row to remove when that's all that changed in a list, else None."""
        entry = self.lists[name]
        rows = list(children_of(entry["box"]))
        if (name not in ("liked", "playlist", "downloads") or len(rows) != entry["built"]
                or len(entry["tracks"]) != len(tracks) + 1):
            return None
        before = [track["id"] for track in entry["tracks"]]
        after = [track["id"] for track in tracks]
        place = next((i for i, new in enumerate(after) if new != before[i]), len(after))
        gone = before[:place] + before[place + 1:] == after
        return rows[place] if gone and place < len(rows) else None

    def show_filled(self, entry):
        self.keep_picked(entry)
        tracks = entry["tracks"]
        entry["box"].set_visible(bool(tracks))
        if entry["summary"]:
            entry["summary"].set_label(song_summary(tracks))
        if entry["empty"]:
            entry["empty"].set_visible(not tracks)
        if entry["actions"]:
            entry["actions"].set_visible(bool(tracks))

    def add_rows(self, name, entry, start, end):
        for index, track in enumerate(entry["tracks"][start:end], start):
            if entry["tiles"]:
                child = self.track_tile(name, index, track)
            else:
                child = self.track_row(track, entry["playlist"], name)
            entry["box"].append(child)
            self.mark_child(child)
            self.show_picked(name, child, index)

    def on_screen(self, name):
        """Whether a list's page is open. Pages are filled again when you return."""
        page = {"playlist": "playlists", "yours": "search"}.get(name, name)
        return (self.stack.get_child_by_name(page) is None
                or self.stack.get_visible_child_name() == page)

    def track_row(self, track, playlist_id, list_name=None):
        subtitle = track["artist"]
        if track["album"]:
            subtitle += f"  ·  {track['album']}"
        if hum_core.is_episode(track):
            heard = hum_podcasts.progress_label(self.library.progress(track["id"]))
            subtitle += f"  ·  {heard}" if heard else ""
        row = Adw.ActionRow(
            title=GLib.markup_escape_text(track["title"]),
            subtitle=GLib.markup_escape_text(subtitle),
            activatable=True,
        )
        row.track = track
        row.set_title_lines(1)
        row.set_subtitle_lines(1)
        art = Art(46)
        art.set_track(track)
        row.add_prefix(art)

        add = icon_button(
            "hum-plus-symbolic", "Add to playlist", "flat", "circular", "track-action"
        )
        add.connect("clicked", self.show_add_popover, track)
        row.add_suffix(add)

        save = icon_button(
            "hum-download-symbolic", "Download", "flat", "circular", "track-action"
        )
        save.connect("clicked", self.on_download_clicked, track)
        row.add_suffix(save)
        row.download_button = save
        self.show_download_state(row)

        like = Gtk.ToggleButton(
            valign=Gtk.Align.CENTER,
            active=self.library.is_liked(track["id"]),
            tooltip_text="Like",
        )
        for name in ("flat", "circular", "track-action", "like"):
            like.add_css_class(name)
        self.show_heart(like)
        like.connect("toggled", self.on_like, track)
        row.add_suffix(like)
        row.like_button = like

        more = icon_button(
            "hum-more-symbolic", "More", "flat", "circular", "track-action"
        )
        more.connect(
            "clicked",
            lambda button: self.show_track_menu(
                button, track, list_name, row.get_index(), playlist_id
            ),
        )
        row.add_suffix(more)

        # Always present, even when blank, so the buttons line up in a column.
        length = Gtk.Label(
            label=format_time(track["duration_ms"] / 1000) if track["duration_ms"] else "",
            width_chars=5, xalign=1,
        )
        length.add_css_class("page-sub")
        length.add_css_class("numeric")
        row.add_suffix(length)
        return row

    def show_download_state(self, row):
        button, track_id = row.download_button, row.track["id"]
        if track_id in self.downloaded:
            button.set_icon_name("hum-downloaded-symbolic")
            button.set_tooltip_text("Downloaded (click to delete the download)")
            button.add_css_class("is-set")
        elif self.downloader.busy(track_id):
            button.set_icon_name("hum-clock-symbolic")
            button.set_tooltip_text("Waiting to download")
            button.add_css_class("is-set")
        else:
            button.set_icon_name("hum-download-symbolic")
            button.set_tooltip_text("Download")
            button.remove_css_class("is-set")

    def show_heart(self, button):
        button.set_icon_name(
            "hum-heart-filled-symbolic" if button.get_active() else "hum-heart-symbolic"
        )

    def tile_labels(self, box, title, subtitle):
        name = Gtk.Label(
            label=title, xalign=0, ellipsize=3, max_width_chars=1, hexpand=True
        )
        name.add_css_class("tile-title")
        box.append(name)
        detail = Gtk.Label(
            label=subtitle, xalign=0, ellipsize=3, max_width_chars=1, hexpand=True
        )
        detail.add_css_class("tile-sub")
        box.append(detail)

    def track_tile(self, list_name, index, track):
        child = Gtk.FlowBoxChild(focusable=False, halign=Gtk.Align.START)
        child.add_css_class("tile-wrap")
        child.track = track
        inside = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        inside.set_size_request(TILE_ART, -1)
        art = Art(TILE_ART)
        art.set_track(track)
        inside.append(art)
        self.tile_labels(inside, track["title"], track["artist"])
        play = Gtk.Button(child=inside, tooltip_text=f"Play {track['title']}")
        play.add_css_class("flat")
        play.add_css_class("tile")
        play.connect(
            "clicked",
            lambda *_: self.play_list(self.lists[list_name]["tracks"], index, list_name),
        )
        child.play_button = play

        # Siblings, not nested: a button inside a button can't be clicked reliably.
        overlay = Gtk.Overlay(child=play)
        badge = Gtk.Image(
            icon_name="hum-play-symbolic", can_target=False,
            halign=Gtk.Align.END, valign=Gtk.Align.START,
        )
        badge.add_css_class("tile-play")
        badge.set_margin_top(10 + TILE_ART - 50)
        badge.set_margin_end(18)
        overlay.add_overlay(badge)
        more = icon_button("hum-more-symbolic", "More", "tile-more")
        more.set_halign(Gtk.Align.END)
        more.set_valign(Gtk.Align.START)
        more.set_margin_top(16)
        more.set_margin_end(16)
        more.connect("clicked", self.show_track_menu, track)
        overlay.add_overlay(more)
        child.set_child(overlay)

        right_click = Gtk.GestureClick(button=Gdk.BUTTON_SECONDARY)
        right_click.connect(
            "pressed", lambda *_: self.show_track_menu(more, track)
        )
        child.add_controller(right_click)
        return child

    def artist_tile(self, artist):
        child = Gtk.FlowBoxChild(focusable=False, halign=Gtk.Align.START)
        child.add_css_class("tile-wrap")
        child.artist = artist
        column = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        inside = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        inside.set_size_request(TILE_ART, -1)
        art = self.artist_art(TILE_ART, artist)
        inside.append(art)
        self.tile_labels(inside, artist["name"], artist.get("detail") or "Artist")
        opener = Gtk.Button(child=inside, tooltip_text=f"Open {artist['name']}")
        opener.add_css_class("flat")
        opener.add_css_class("tile")
        opener.connect("clicked", lambda *_: self.open_artist(artist))
        child.open_button = opener
        column.append(opener)
        follow = self.follow_button(artist)
        follow.set_halign(Gtk.Align.START)
        follow.set_margin_start(10)
        column.append(follow)
        child.set_child(column)
        return child

    def artist_art(self, size, artist):
        art = Art(size, round_shape=True)
        art.set_seed(artist["name"])
        known = self.library.track_by_artist(artist["id"])
        if known:
            art.set_track(known)
        return art

    def follow_button(self, artist):
        following = self.library.is_following(artist["id"])
        button = Gtk.ToggleButton(
            label="Following" if following else "Follow",
            active=following,
            valign=Gtk.Align.CENTER,
        )
        button.add_css_class("follow")
        button.connect("toggled", self.on_follow, artist)
        return button

    def on_follow(self, button, artist):
        following = button.get_active()
        self.library.set_following(artist, following)
        button.set_label("Following" if following else "Follow")
        self.home_stale = True
        if self.stack.get_visible_child_name() == "artists":
            GLib.idle_add(self.refresh_artists)

    def refresh_artists(self):
        artists = self.library.following()
        self.artists_box.remove_all()
        for artist in artists:
            self.artists_box.append(self.artist_tile(artist))
        self.artists_box.set_visible(bool(artists))
        self.artists_empty.set_visible(not artists)
        self.artists_summary.set_label(
            f"{len(artists)} you follow" if artists else ""
        )

    def on_go_to_artist(self, button, track):
        if track.get("artist_id"):
            self.open_artist(
                {"id": track["artist_id"], "name": hum_core.first_artist(track["artist"])}
            )
            return
        name = hum_core.first_artist(track["artist"])
        known = self.library.artist_named(name)
        if known:
            self.open_artist(known)
            return
        button.set_sensitive(False)

        def done(artist):
            button.set_sensitive(True)
            if artist:
                self.library.save_artist(artist)
                self.open_artist(artist)
            else:
                self.toast(f"Couldn't find an artist page for {name}")

        def failed(message):
            button.set_sensitive(True)
            self.toast(message)

        run_in_background(lambda: hum_core.find_artist(name), done, failed)

    def open_artist(self, artist):
        self.library.save_artist(artist)
        dialog = Adw.Dialog(title=artist["name"], content_width=840, content_height=660)
        self.artist_dialog = dialog
        header = Adw.HeaderBar(show_title=False)

        body = page_box()
        top = Gtk.Box(spacing=22)
        top.set_margin_bottom(20)
        art = self.artist_art(136, artist)
        top.append(art)
        words = Gtk.Box(
            orientation=Gtk.Orientation.VERTICAL, spacing=6, hexpand=True,
            valign=Gtk.Align.CENTER,
        )
        words.append(page_title(artist["name"]))
        detail = sub_label(artist.get("detail") or "")
        detail.set_visible(bool(artist.get("detail")))
        words.append(detail)
        buttons = Gtk.Box(spacing=8)
        buttons.set_margin_top(8)
        play = pill_button("hum-play-symbolic", "Play", main=True)
        play.set_sensitive(False)
        shuffle = pill_button("hum-shuffle-symbolic", "Shuffle")
        shuffle.set_sensitive(False)
        save = pill_button("hum-download-symbolic", "Download all")
        save.set_sensitive(False)
        save.connect("clicked", lambda *_: self.download_named("artist"))
        buttons.append(play)
        buttons.append(shuffle)
        buttons.append(save)
        buttons.append(self.follow_button(artist))
        words.append(buttons)
        top.append(words)
        body.append(top)

        status_row = Gtk.Box(spacing=8)
        spinner = Adw.Spinner()
        status_row.append(spinner)
        status = sub_label("Loading songs…")
        status_row.append(status)
        body.append(status_row)
        albums_label = self.section_label("Albums")
        albums_label.set_visible(False)
        body.append(albums_label)
        albums_row = Gtk.Box(spacing=4)
        albums_scroller = Gtk.ScrolledWindow(child=albums_row, visible=False)
        albums_scroller.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.NEVER)
        body.append(albums_scroller)
        songs_label = self.section_label("Songs")
        songs_label.set_visible(False)
        body.append(songs_label)
        listbox = track_list()
        listbox.set_visible(False)
        body.append(listbox)
        self.register_list("artist", listbox)

        def show_albums(albums):
            for album in albums[:40]:
                albums_row.append(self.collection_button(
                    {**album, "subtitle": "  ·  ".join(album["subtitle"].split("  ·  ")[1:])}
                ))
            for widget in (albums_label, albums_scroller, songs_label):
                widget.set_visible(bool(albums))

        run_in_background(
            lambda: hum_browse.albums_by(artist["name"]), show_albums, lambda _m: None
        )
        # Close on play, or the dialog covers the player bar.
        listbox.connect("row-activated", lambda *_: dialog.close())

        def play_tracks(shuffled):
            self.play_named("artist", shuffled)
            dialog.close()

        play.connect("clicked", lambda *_: play_tracks(False))
        shuffle.connect("clicked", lambda *_: play_tracks(True))

        def done(tracks):
            if self.artist_dialog is not dialog:
                return
            spinner.set_visible(False)
            status.set_label("" if tracks else "No songs listed for this artist")
            status_row.set_visible(not tracks)
            if tracks and not art.picture.get_paintable():
                art.set_track(tracks[0])
            play.set_sensitive(bool(tracks))
            shuffle.set_sensitive(bool(tracks))
            save.set_sensitive(bool(tracks))
            self.fill("artist", tracks)

        def failed(message):
            spinner.set_visible(False)
            status.set_label(message)

        run_in_background(lambda: hum_core.artist_tracks(artist["id"]), done, failed)
        view = Adw.ToolbarView()
        view.add_top_bar(header)
        view.set_content(page_scroller(body))
        dialog.set_child(view)
        dialog.present(self)

    # ------------------------------------------- albums, charts and mixes

    def collection_button(self, info, load=None):
        """A tile for an album or mix."""
        inside = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        inside.set_size_request(TILE_ART, -1)
        inside.append(self.collection_art(TILE_ART, info))
        self.tile_labels(inside, info["title"], info["subtitle"])
        button = Gtk.Button(child=inside, tooltip_text=f"Open {info['title']}")
        button.add_css_class("flat")
        button.add_css_class("tile")
        button.connect("clicked", lambda *_: self.open_collection(
            info, load or (lambda: hum_browse.album(info["id"]))
        ))
        return button

    def collection_tile(self, info, load=None):
        child = Gtk.FlowBoxChild(
            child=self.collection_button(info, load), focusable=False, halign=Gtk.Align.START
        )
        child.add_css_class("tile-wrap")
        return child

    def collection_art(self, size, info):
        art = Art(size)
        if info.get("cover_url"):
            art.set_track({
                "id": info["id"], "title": info["title"], "artist": info["title"],
                "album": "", "cover_url": info["cover_url"],
            })
        else:
            art.set_seed(info["title"])
        return art

    def open_collection(self, info, load):
        """Shows an album, chart or mix. load() gives (info, tracks) off the main thread."""
        dialog = Adw.Dialog(title=info["title"], content_width=840, content_height=660)
        self.collection_dialog = dialog
        body = page_box()
        top = Gtk.Box(spacing=22)
        top.set_margin_bottom(20)
        art_slot = Gtk.Box()
        art_slot.append(self.collection_art(136, info))
        top.append(art_slot)
        words = Gtk.Box(
            orientation=Gtk.Orientation.VERTICAL, spacing=6, hexpand=True,
            valign=Gtk.Align.CENTER,
        )
        title = page_title(info["title"])
        words.append(title)
        detail = sub_label(info["subtitle"])
        words.append(detail)
        buttons = Gtk.Box(spacing=8, sensitive=False)
        buttons.set_margin_top(8)

        def play_all(shuffled):
            self.play_named("collection", shuffled)
            self.close_dialogs()

        for icon, text, action in (
            ("hum-play-symbolic", "Play", lambda: play_all(False)),
            ("hum-shuffle-symbolic", "Shuffle", lambda: play_all(True)),
            ("hum-plus-symbolic", "Save as playlist", lambda: self.save_as_playlist(
                title.get_label(), self.lists["collection"]["tracks"])),
            ("hum-download-symbolic", "Download",
             lambda: self.download_named("collection")),
        ):
            button = pill_button(icon, text, main=text == "Play")
            button.connect("clicked", lambda _b, action=action: action())
            buttons.append(button)
        words.append(buttons)
        top.append(words)
        body.append(top)
        status_row = Gtk.Box(spacing=8)
        spinner = Adw.Spinner()
        status_row.append(spinner)
        status = sub_label("Loading songs…")
        status_row.append(status)
        body.append(status_row)
        listbox = track_list()
        listbox.set_visible(False)
        body.append(listbox)
        self.register_list("collection", listbox)
        listbox.connect("row-activated", lambda *_: self.close_dialogs())

        def done(result):
            if self.collection_dialog is not dialog:
                return
            full, tracks = result
            title.set_label(full["title"])
            detail.set_label(f"{full['subtitle']}  ·  {song_summary(tracks)}")
            if full.get("cover_url") and full["cover_url"] != info.get("cover_url"):
                art_slot.remove(art_slot.get_first_child())
                art_slot.append(self.collection_art(136, full))
            status_row.set_visible(False)
            buttons.set_sensitive(True)
            self.fill("collection", self.library.use_saved(tracks, hum_search.song_key))

        def failed(message):
            spinner.set_visible(False)
            status.set_label(message)

        def closed(*_):
            if self.collection_dialog is dialog:
                self.collection_dialog = None

        dialog.connect("closed", closed)
        run_in_background(load, done, failed)
        view = Adw.ToolbarView()
        view.add_top_bar(Adw.HeaderBar(show_title=False))
        view.set_content(page_scroller(body))
        dialog.set_child(view)
        dialog.present(self)

    def close_dialogs(self):
        """After playing something, so nothing covers the player bar."""
        dialog = self.get_visible_dialog()
        while dialog is not None:
            dialog.force_close()
            following = self.get_visible_dialog()
            if following is dialog:
                break
            dialog = following

    def save_as_playlist(self, name, tracks):
        tracks = list(tracks)
        if not tracks:
            return None
        playlist_id = self.library.create_playlist(name)
        with self.library.batch():
            for track in tracks:
                self.library.add_to_playlist(playlist_id, track)
        if self.setting_on("auto_download"):
            self.downloader.add(tracks)
        self.toast(f"Saved {name} to your playlists")
        if self.stack.get_visible_child_name() == "playlists":
            self.refresh_playlists()
        return playlist_id

    def import_spotify(self):
        dialog = Adw.AlertDialog(
            heading="Import from Spotify",
            body="In Spotify, open the playlist, press Share and copy its link. "
                 "The playlist has to be public, and only its first 100 songs come over.",
        )
        entry = Gtk.Entry(placeholder_text="https://open.spotify.com/playlist/…")
        entry.set_activates_default(True)
        dialog.set_extra_child(entry)
        dialog.add_response("cancel", "Cancel")
        dialog.add_response("import", "Import")
        dialog.set_response_appearance("import", Adw.ResponseAppearance.SUGGESTED)
        dialog.set_response_enabled("import", False)
        dialog.set_default_response("import")
        dialog.set_close_response("cancel")
        entry.connect("changed", lambda *_: dialog.set_response_enabled(
            "import", hum_browse.spotify_link(entry.get_text()) is not None
        ))

        def chosen(_dialog, response):
            if response != "import":
                return
            link = entry.get_text()
            self.toast("Importing. This takes about 15 seconds…")

            def done(result):
                name, tracks = result
                tracks = self.library.use_saved(tracks, hum_search.song_key)
                playlist_id = self.save_as_playlist(name, tracks)
                self.selected_playlist = {"id": playlist_id, "name": name}
                if self.stack.get_visible_child_name() == "playlists":
                    self.refresh_playlists()

            run_in_background(lambda: hum_browse.spotify_playlist(link), done, self.toast)

        dialog.connect("response", chosen)
        dialog.present(self)

    # -------------------------------------------------------------- home

    def made_for_you(self):
        """Today's mixes and new releases as saved. Builds new ones when they're old."""
        try:
            saved = json.loads(self.library.setting("made_for_you") or "{}")
        except ValueError:
            saved = {}
        followed = [a["name"] for a in self.library.following()]
        artists = [a["name"] for a in self.library.top_artists(hum_browse.MIXES * 2)]
        # A new library gets more mixes as you play more artists, not only tomorrow.
        few = artists if len(artists) < hum_browse.MIXES else []
        key = [time.strftime("%Y-%m-%d"), followed, few]
        if saved.get("key") != key and (artists or followed) and not self.made_building:
            self.made_building = True

            def done(made):
                self.made_building = False
                if not made["mixes"] and not made["releases"]:
                    return  # probably offline, so keep what there was
                made["key"] = key
                self.library.set_setting("made_for_you", json.dumps(made))
                if self.stack.get_visible_child_name() == "home":
                    self.render_home(self.cached_home() or {})

            def failed(_message):
                self.made_building = False

            run_in_background(
                lambda: hum_browse.made_for_you(artists, followed), done, failed
            )
        return saved

    def build_home(self):
        if self.home_building:
            return
        self.home_building = True
        self.home_stale = False
        self.home_refresh.set_sensitive(False)
        self.home_spinner.set_visible(True)
        self.home_status.set_label("Finding music for you…")
        followed = self.library.following()
        top = self.library.top_artists()
        known_ids, known_names = self.library.known_artists()

        def done(result):
            self.home_building = False
            self.home_refresh.set_sensitive(True)
            self.home_spinner.set_visible(False)
            for artist in result["resolved"]:
                self.library.save_artist(artist)
            result["built_at"] = int(time.time())
            self.library.set_setting("home", json.dumps(result))
            self.home_status.set_label(self.home_summary(result))
            self.render_home(result)

        def failed(message):
            self.home_building = False
            self.home_refresh.set_sensitive(True)
            self.home_spinner.set_visible(False)
            self.home_status.set_label(message)

        run_in_background(
            lambda: hum_core.recommend(followed, top, known_ids, known_names),
            done, failed,
        )

    def home_summary(self, home):
        if home.get("errors") and not (home.get("tagged") or home.get("artists")):
            return "Couldn't load recommendations. Check your connection and refresh."
        if home.get("tags"):
            return "Based on " + ", ".join(home["tags"])
        return ""

    def cached_home(self):
        raw = self.library.setting("home")
        return json.loads(raw) if raw else None

    def show_home(self):
        home = self.cached_home()
        self.render_home(home or {})
        if home:
            self.home_status.set_label(self.home_summary(home))
        old = not home or (
            time.time() - home.get("built_at", 0) > hum_core.HOME_MAX_AGE_SECONDS
        )
        if old or self.home_stale:
            self.build_home()

    def render_home(self, home):
        body = self.home_body
        while body.get_first_child():
            body.remove(body.get_first_child())
        self.home_count = 0

        def add_tracks(title, tracks):
            if not tracks:
                return
            self.home_count += 1
            grid = tile_grid()
            name = f"home{self.home_count}"
            self.register_list(name, grid, tiles=True)
            body.append(self.section_label(title))
            body.append(grid)
            self.fill(name, tracks)

        def add_collections(title, items):
            if not items:
                return
            grid = tile_grid()
            for item in items:
                load = (lambda item=item: (item, item["tracks"])) if "tracks" in item else None
                grid.append(self.collection_tile(item, load))
            body.append(self.section_label(title))
            body.append(grid)

        made = self.made_for_you()
        add_tracks("Play again", self.library.most_played())
        add_collections("Your daily mixes", self.daylists() + (made.get("mixes") or []))
        add_collections("New releases", made.get("releases"))
        add_tracks("From artists you follow", home.get("followed"))
        add_tracks("New to you", home.get("tagged"))
        if home.get("artists"):
            grid = tile_grid()
            for artist in home["artists"]:
                grid.append(self.artist_tile(artist))
            body.append(self.section_label("Artists you might like"))
            body.append(grid)
        if not body.get_first_child() and not self.home_building:
            body.append(
                Adw.StatusPage(
                    icon_name="hum-note-symbolic", title="Nothing here yet",
                    description="Play some songs or follow artists to get recommendations.",
                )
            )

    def menu(self, parent, items):
        """A small popover of text choices. An item with no action is greyed out."""
        popover = Gtk.Popover()
        popover.set_parent(parent)
        # The popover must let go of its parent, or removing a row warns.
        popover.connect(
            "closed", lambda p: GLib.idle_add(lambda: p.unparent() and False)
        )
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        for text, action in items:
            button = Gtk.Button(label=text, sensitive=action is not None)
            button.add_css_class("flat")
            button.get_child().set_xalign(0)

            def clicked(_button, action=action):
                popover.popdown()
                action()

            button.connect("clicked", clicked)
            box.append(button)
        popover.set_child(box)
        popover.popup()
        self.last_menu = popover
        return popover

    def show_track_menu(self, parent, track, list_name=None, index=None, playlist_id=None):
        liked = self.library.is_liked(track["id"])

        def toggle_like():
            self.library.set_liked(track, not liked)
            self.sync_like(track["id"], not liked)
            if self.stack.get_visible_child_name() == "liked":
                self.refresh_visible()

        if track["id"] in self.downloaded:
            download = ("Delete download", lambda: self.forget_download(track))
        elif self.downloader.busy(track["id"]):
            download = ("Downloading…", None)
        else:
            download = ("Download", lambda: self.download_many([track]))
        items = [
            ("Play next", lambda: self.play_next(track)),
            ("Add to queue", lambda: self.add_to_queue(track)),
            ("Remove from liked" if liked else "Like", toggle_like),
            ("Add to playlist…", lambda: self.show_add_popover(parent, track)),
            download,
        ]
        if hum_core.is_episode(track):
            show = {"id": track["podcast_id"], "name": track["artist"],
                    "cover_url": track.get("cover_url")}
            heard = self.library.progress(track["id"])
            played = bool(heard and heard["finished"])
            items += [
                ("Mark as not played" if played else "Mark as played",
                 lambda: self.mark_played(track, not played)),
                ("Go to podcast", lambda: self.podcasts_page.open_show(show)),
            ]
        else:
            items += [
                ("Start radio", lambda: self.start_radio(track)),
                ("Go to album", lambda: self.open_collection(
                    {"id": track["id"], "title": track["album"] or track["title"],
                     "subtitle": track["artist"], "cover_url": track.get("cover_url")},
                    lambda: hum_browse.album_of(track),
                )),
                ("Go to artist", lambda: self.on_go_to_artist(parent, track)),
                ("Use my own audio file…", lambda: self.choose_own_file(track)),
            ]
        if playlist_id is not None:
            items.append(
                ("Remove from this playlist",
                 lambda: self.on_remove_from_playlist(parent, track))
            )
        if list_name == "queue" and index is not None and index != self.queue_index:
            items.append(("Remove from queue", lambda: self.remove_from_queue(index)))
        items += self.track_menu_items(track, list_name, index)
        self.menu(parent, items)

    def show_playlist_menu(self, button):
        playlist = self.selected_playlist
        if playlist is None:
            return
        items = [("Choose cover image…", self.choose_playlist_cover)]
        if hum_core.playlist_cover(playlist["id"]).exists():
            items.append(("Remove cover image", self.remove_playlist_cover))
        items += [
            *self.playlist_menu_items(playlist),
            ("Rename…", self.rename_playlist),
            ("Delete playlist…", lambda: self.on_delete_playlist(button)),
        ]
        self.menu(button, items)

    def show_add_popover(self, button, track):
        popover = Gtk.Popover()
        popover.set_parent(button)
        # The popover must let go of the button, or removing the row warns.
        popover.connect(
            "closed", lambda p: GLib.idle_add(lambda: p.unparent() and False)
        )
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        for playlist in self.library.playlists():
            choice = Gtk.Button(label=playlist["name"])
            choice.add_css_class("flat")
            choice.connect(
                "clicked", self.on_add_to_playlist, track, playlist, popover
            )
            box.append(choice)
        entry = Gtk.Entry(placeholder_text="New playlist")
        entry.connect("activate", self.on_add_to_new_playlist, track, popover)
        box.append(entry)
        popover.set_child(box)
        popover.popup()

    def refresh_visible(self):
        name = self.stack.get_visible_child_name()
        if name == "home":
            self.show_home()
        elif name == "artists":
            self.refresh_artists()
        elif name == "podcasts":
            self.podcasts_page.refresh()
        elif name == "search":
            self.show_yours()
            self.fill("search", self.search_results)
            self.search_artists_box.remove_all()
            for artist in self.search_artist_results:
                self.search_artists_box.append(self.artist_tile(artist))
        elif name == "liked":
            self.fill("liked", self.library.liked())
        elif name == "history":
            self.fill("history", self.library.history())
        elif name == "wrapped":
            self.wrapped_page.refresh()
        elif name == "queue":
            self.fill("queue", self.queue)
        elif name == "downloads":
            self.fill("downloads", self.library.downloads())
            self.on_downloads_changed()
        elif name == "playlists":
            self.refresh_playlists()

    def refresh_playlists(self):
        selected = self.selected_playlist
        self.playlist_list.remove_all()
        playlists = self.library.playlists()
        for playlist in self.in_folders(playlists):
            content = Gtk.Box(spacing=10)
            art = Art(40)
            self.show_playlist_art(art, playlist)
            content.append(art)
            words = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, valign=Gtk.Align.CENTER)
            title = Gtk.Label(label=playlist["name"], xalign=0, ellipsize=3)
            title.add_css_class("heading")
            words.append(title)
            count = sub_label(
                f"{playlist['count']} song" + ("" if playlist["count"] == 1 else "s")
            )
            words.append(count)
            content.append(words)
            row = Gtk.ListBoxRow(child=content)
            row.playlist = playlist
            if playlist["folder"]:
                row.add_css_class("in-folder")
            self.playlist_list.append(row)
            if selected and playlist["id"] == selected["id"]:
                self.playlist_list.select_row(row)
        if selected and not any(p["id"] == selected["id"] for p in playlists):
            self.selected_playlist = None
        self.show_selected_playlist()

    def show_selected_playlist(self):
        selected = self.selected_playlist
        has_playlist = selected is not None
        self.playlist_art.set_visible(has_playlist)
        self.playlist_menu.set_visible(has_playlist)
        if has_playlist:
            tracks = self.library.playlist_tracks(selected["id"])
            self.playlist_title.set_label(selected["name"])
            self.show_playlist_art(self.playlist_art, selected, tracks)
            self.fill("playlist", tracks, selected["id"])
        else:
            tracks = []
            self.playlist_title.set_label("Create or pick a playlist")
            self.fill("playlist", [])
        self.play_playlist.set_visible(bool(tracks))
        self.shuffle_playlist.set_visible(bool(tracks))
        self.download_playlist.set_visible(bool(tracks))
        self.mix_playlist.set_visible(bool(tracks))
        self.show_mix()
        self.playlist_empty.set_visible(has_playlist and not tracks)

    def on_mix_playlist(self, _button):
        playlist = self.selected_playlist
        if playlist:
            on = playlist["id"] not in self.flow.mixed()
            self.flow.set_mixed(playlist["id"], on)
            self.show_mix()
            self.toast("Songs in this playlist blend into each other" if on else "Mix is off")

    def show_mix(self):
        playlist = self.selected_playlist
        on = bool(playlist) and playlist["id"] in self.flow.mixed()
        (self.mix_playlist.add_css_class if on else self.mix_playlist.remove_css_class)("on")

    def show_playlist_art(self, art, playlist, tracks=None):
        """The playlist's own image, else its first song's cover, else a tile."""
        cover = hum_core.playlist_cover(playlist["id"])
        if cover.exists():
            art.set_image(cover, playlist["name"])
            return
        if tracks is None:
            tracks = self.library.playlist_tracks(playlist["id"])[:1]
        if tracks:
            art.set_track(tracks[0])
        else:
            art.set_seed(playlist["name"])

    def choose_playlist_cover(self):
        playlist = self.selected_playlist
        if playlist is None:
            return
        images = Gtk.FileFilter(name="Images")
        images.add_pixbuf_formats()
        filters = Gio.ListStore.new(Gtk.FileFilter)
        filters.append(images)
        dialog = Gtk.FileDialog(
            title=f"Cover for {playlist['name']}", filters=filters,
            default_filter=images,
        )

        def chosen(dialog, result):
            try:
                file = dialog.open_finish(result)
            except GLib.Error:
                return  # cancelled
            self.set_playlist_cover(playlist["id"], file)

        dialog.open(self, None, chosen)

    def set_playlist_cover(self, playlist_id, file):
        """Crops the image to a square, shrinks it and keeps a copy."""
        try:
            stream = file.read(None)
            image = GdkPixbuf.Pixbuf.new_from_stream(stream, None)
            stream.close(None)
            image = image.apply_embedded_orientation() or image
            side = min(image.get_width(), image.get_height())
            square = image.new_subpixbuf(
                (image.get_width() - side) // 2, (image.get_height() - side) // 2,
                side, side,
            )
            size = min(side, 600)
            square = square.scale_simple(size, size, GdkPixbuf.InterpType.BILINEAR)
            hum_core.PLAYLIST_COVER_DIR.mkdir(parents=True, exist_ok=True)
            square.savev(str(hum_core.playlist_cover(playlist_id)), "png", [], [])
        except GLib.Error as error:
            self.toast(f"Couldn't use that image: {error.message}")
            return
        self.refresh_playlists()

    def remove_playlist_cover(self):
        if self.selected_playlist:
            hum_core.playlist_cover(self.selected_playlist["id"]).unlink(missing_ok=True)
            self.refresh_playlists()

    def rename_playlist(self):
        playlist = self.selected_playlist
        if playlist is None:
            return
        entry = Gtk.Entry(text=playlist["name"], activates_default=True)
        dialog = Adw.AlertDialog(heading="Rename playlist", extra_child=entry)
        dialog.add_response("cancel", "Cancel")
        dialog.add_response("rename", "Rename")
        dialog.set_response_appearance("rename", Adw.ResponseAppearance.SUGGESTED)
        dialog.set_default_response("rename")
        dialog.set_close_response("cancel")

        def answered(_dialog, response):
            name = entry.get_text().strip()
            if response == "rename" and name:
                self.library.rename_playlist(playlist["id"], name)
                self.selected_playlist = {**playlist, "name": name}
                self.refresh_playlists()

        dialog.connect("response", answered)
        dialog.present(self)

    def confirm(self, heading, body, action, then):
        dialog = Adw.AlertDialog(heading=heading, body=body)
        dialog.add_response("cancel", "Cancel")
        dialog.add_response("go", action)
        dialog.set_response_appearance("go", Adw.ResponseAppearance.DESTRUCTIVE)
        dialog.set_close_response("cancel")
        dialog.connect("response", lambda _d, r: r == "go" and then())
        dialog.present(self.settings_dialog or self)

    # --------------------------------------------------------- downloads

    def download_many(self, tracks):
        if not tracks:
            return
        count = self.downloader.add(tracks)
        if count:
            self.toast(f"Downloading {count} song" + ("" if count == 1 else "s"))
        elif all(t["id"] in self.downloaded for t in tracks):
            self.toast("Already downloaded")
        else:
            self.toast("Already downloading")

    def forget_download(self, track):
        self.library.forget_download(track["id"])
        self.on_downloads_changed(finished=track)

    def on_download_clicked(self, _button, track):
        if track["id"] in self.downloaded:
            self.forget_download(track)
            self.toast("Download deleted")
        elif not self.downloader.busy(track["id"]):
            self.download_many([track])

    def on_downloads_changed(self, finished=None):
        """Refreshes every download button, the badge and the Downloads page."""
        self.downloaded = self.library.downloaded_ids()
        for entry in self.lists.values():
            for child in children_of(entry["box"]):
                if hasattr(child, "download_button"):
                    self.show_download_state(child)
        busy = self.downloader.busy()
        left = len(self.downloader.pending) + (1 if self.downloader.active else 0)
        self.download_badge.set_label(str(left))
        self.download_badge.set_visible(busy)
        self.download_progress.set_visible(busy)
        self.download_status.set_label(self.downloader.status())
        if finished and self.stack.get_visible_child_name() == "downloads":
            self.refresh_visible()
        if self.settings_dialog:
            self.update_storage_rows()

    # ------------------------------------------------------------ search

    def show_yours(self):
        """Matches among the songs you already have, as you type and without internet."""
        query = self.search_entry.get_text()
        found, count = self.library.find(query, None if self.yours_open == query else 8)
        self.yours_label.set_visible(bool(found))
        self.yours_all.set_label(f"Show all {count}")
        self.yours_all.set_visible(count > len(found))
        self.fill("yours", found)

    def show_all_yours(self):
        self.yours_open = self.search_entry.get_text()
        self.show_yours()

    def on_search_changed(self, entry):
        self.show_yours()
        if entry.get_text().strip():
            return
        # Cleared: back to browsing.
        self.search_number += 1
        self.search_results, self.search_artist_results = [], []
        self.fill("search", [])
        for widget in (self.search_status, self.search_songs_label, self.search_artists_label,
                       self.search_artists_box, self.search_albums_label,
                       self.search_albums_box):
            widget.set_visible(False)
        self.browse_box.set_visible(True)

    def do_search(self):
        query = self.search_entry.get_text().strip()
        if not query:
            return
        self.browse_box.set_visible(False)
        self.search_status.set_label("Searching…")
        self.search_status.set_margin_top(28)
        self.search_status.set_visible(True)
        self.search_number += 1
        number = self.search_number

        def show(results, finished):
            if number != self.search_number:
                return False
            songs, artists = results
            songs = self.library.use_saved(songs, hum_search.song_key)
            found = bool(songs or artists)
            self.search_status.set_label(
                f"No results for “{query}”" if finished else "Searching…"
            )
            self.search_status.set_visible(not found)
            # The second round often changes nothing; leave the list alone then.
            if [t["id"] for t in songs] != [t["id"] for t in self.search_results]:
                self.search_results = songs
                self.fill("search", songs)
            self.search_songs_label.set_visible(bool(songs))
            self.search_artist_results = artists
            self.search_artists_box.remove_all()
            for artist in artists:
                self.search_artists_box.append(self.artist_tile(artist))
            self.search_artists_box.set_visible(bool(artists))
            self.search_artists_label.set_visible(bool(artists))
            return False

        def failed(message):
            if number == self.search_number:
                self.search_status.set_label(message)

        def show_albums(albums):
            if number != self.search_number:
                return
            self.search_albums_box.remove_all()
            for album in albums:
                self.search_albums_box.append(self.collection_tile(album))
            for widget in (self.search_albums_label, self.search_albums_box):
                widget.set_visible(bool(albums))

        show_albums([])
        run_in_background(
            lambda: hum_browse.search_albums(query), show_albums, lambda _m: None
        )
        run_in_background(
            lambda: hum_search.search(
                query, early=lambda results: GLib.idle_add(show, results, False)
            ),
            lambda results: show(results, True), failed,
        )

    # ---------------------------------------------------------- playback

    def play_list(self, tracks, index, source=None):
        if source != "queue":
            self.dj.stop()
            shown = source == "playlist" and self.selected_playlist
            self.flow.playlist = shown["id"] if shown else None
        if source == "queue":
            self.queue_index = index
        elif source in ("podcast", "pod-continue", "pod-new", "pod-found"):
            # One episode at a time: nobody wants the whole back catalogue queued.
            self.queue, self.queue_index = [tracks[index]], 0
            self.unshuffled = None
            if self.loop_mode == "one":
                self.set_loop_mode("off")  # left over from a song
        else:
            self.queue = list(tracks)
            self.queue_index = index
            self.unshuffled = None
            if self.shuffle:
                self.shuffle_queue()
        self.start_current()

    def start_dj_queue(self, tracks):
        """The DJ's songs, in the DJ's order."""
        self.queue, self.queue_index = list(tracks), 0
        self.unshuffled = self.flow.playlist = None
        if self.loop_mode == "one":
            self.set_loop_mode("off")  # or it would never get past the first
        self.start_current()
        if self.stack.get_visible_child_name() == "queue":
            self.refresh_visible()

    def shuffle_queue(self):
        """Keeps the current song, shuffles everything after it."""
        self.unshuffled = list(self.queue)
        upcoming = self.queue[self.queue_index + 1:]
        upcoming = self.mixed_up(upcoming, self.queue[self.queue_index])
        before = self.queue[:self.queue_index + 1]
        self.queue = before + upcoming

    def mixed_up(self, tracks, after=None):
        """Shuffled songs, in the way picked for the shuffle button."""
        if self.library.setting("shuffle_kind", "random") == "fewer":
            heard = hum_shuffle.last_heard(self.library, time.time() - hum_shuffle.LATELY)
            return hum_shuffle.fewer_repeats(tracks, heard, after)
        tracks = list(tracks)
        random.shuffle(tracks)
        return tracks

    def show_shuffle_menu(self, *_):
        fewer = self.library.setting("shuffle_kind", "random") == "fewer"
        self.menu(self.shuffle_button, [
            ("Random" + ("" if fewer else "  ✓"), lambda: self.set_shuffle_kind("random")),
            ("Fewer repeats" + ("  ✓" if fewer else ""), lambda: self.set_shuffle_kind("fewer")),
        ])

    def set_shuffle_kind(self, kind):
        """Picks how songs are shuffled, and shuffles what's still to come again."""
        if kind == self.library.setting("shuffle_kind", "random"):
            return
        self.library.set_setting("shuffle_kind", kind)
        self.show_shuffle(self.shuffle)
        if self.shuffle and 0 <= self.queue_index < len(self.queue):
            original = self.unshuffled
            self.shuffle_queue()
            self.unshuffled = original or self.unshuffled
            if self.stack.get_visible_child_name() == "queue":
                self.refresh_visible()

    def show_shuffle(self, on):
        self.shuffle = on
        fewer = self.library.setting("shuffle_kind", "random") == "fewer"
        self.shuffle_button.set_tooltip_text(
            ("Shuffle on, fewer repeats" if fewer else "Shuffle on") if on
            else "Shuffle off. Right-click to choose how"
        )
        if on:
            self.shuffle_button.add_css_class("accent")
        else:
            self.shuffle_button.remove_css_class("accent")

    def set_shuffle(self, on):
        if on == self.shuffle:
            return
        self.show_shuffle(on)
        self.library.set_setting("shuffle", "1" if on else "0")
        if on and self.queue:
            self.shuffle_queue()
        elif not on and self.unshuffled:
            current = self.current["id"] if self.current else None
            self.queue = self.unshuffled
            self.unshuffled = None
            self.queue_index = next(
                (i for i, t in enumerate(self.queue) if t["id"] == current), 0
            )
        if self.stack.get_visible_child_name() == "queue":
            self.refresh_visible()

    def play_next(self, track):
        if self.current is None:
            self.play_list([track], 0)
            return
        self.queue.insert(self.queue_index + 1, dict(track))
        self.toast(f"{track['title']} plays next")
        self.after_queue_change()

    def add_to_queue(self, track):
        if self.current is None:
            self.play_list([track], 0)
            return
        self.queue.append(dict(track))
        self.toast(f"Added {track['title']} to the queue")
        self.after_queue_change()

    def remove_from_queue(self, index):
        if 0 <= index < len(self.queue) and index != self.queue_index:
            del self.queue[index]
            if index < self.queue_index:
                self.queue_index -= 1
            self.after_queue_change()

    def clear_queue(self):
        if self.current and 0 <= self.queue_index < len(self.queue):
            self.queue = [self.queue[self.queue_index]]
            self.queue_index = 0
        else:
            self.queue, self.queue_index = [], -1
        self.unshuffled = None
        self.after_queue_change()

    def after_queue_change(self, redraw=True):
        if self.unshuffled is not None:
            # A hand-made change wins over the remembered order.
            self.unshuffled = None
        if redraw and self.stack.get_visible_child_name() == "queue":
            self.refresh_visible()

    def stop_playback(self):
        if self.loading:
            self.generation += 1  # or the song would start once it's found
            self.loading = False
            self.now_artist.set_label(self.current["artist"])
        self.resume_at = None
        self.player.stop()
        self.seek_bar.set_value(0)

    def start_current(self, fresh_url=False, resume=False, retry=False, playing=False):
        """resume starts at resume_at. fresh_url and retry are second attempts after
        an error: the first gets the audio again, the second plays the same file.
        playing means hum_mix already has the song going, and only the rest is left."""
        if not resume:
            self.resume_at = None
        if not 0 <= self.queue_index < len(self.queue):
            return
        self.save_progress()
        track = self.queue[self.queue_index]
        episode = hum_core.is_episode(track)
        if episode and not self.resume_at:
            heard = self.library.progress(track["id"])
            if heard and not heard["finished"]:
                self.resume_at = heard["position"] or None
        self.current = track
        self.generation += 1
        self.finding = None
        generation = self.generation
        if not (resume or fresh_url or retry):
            self.recorded = False
        self.loading = True
        self.hold = False
        if not (fresh_url or retry):
            self.retried = False
        if not playing:
            self.player.stop()
        self.now_title.set_label(track["title"])
        self.now_artist.set_label("Finding audio…")
        self.elapsed.set_label("0:00")
        self.seek_bar.set_value(0)
        self.library.note_played(track)
        video_id = self.library.video_id(track["id"])
        local = self.library.download_path(track["id"])
        if local is None and track["id"] in self.downloaded:
            self.on_downloads_changed()  # the file was deleted outside Hum
        broken = None
        if fresh_url and local:
            broken, local = local, None
        self.now_art.set_track({**track, "video_id": video_id})
        self.show_skip_buttons()
        self.use_saved_speed()
        self.now_like.set_sensitive(True)
        self.sync_like(track["id"], self.library.is_liked(track["id"]))
        self.mark_playing()
        self.lyrics_page.load(track)
        if playing:
            self.loading = False
            self.now_artist.set_label(track["artist"])
            self.notify_song(track)
            return

        def lookup():
            if local:
                return video_id, local  # downloaded: no internet needed
            if episode:
                # Episodes can be 200 MB, so they stream instead of being cached.
                if not track["audio_url"].lower().startswith(("http://", "https://")):
                    raise HumError("This episode has no playable link")
                return None, track["audio_url"]
            found_id, path = hum_mix.find_audio(track, video_id, fresh_url)
            if broken and not hum_core.is_own_file(broken):
                path = hum_core.keep_download(found_id, path, replace=True)
            return found_id, path

        def done(result):
            if generation != self.generation:
                return
            found_id, path = result
            if not episode:
                self.library.set_video_id(track["id"], found_id)
            if broken and not hum_core.is_own_file(broken):
                if path != broken:
                    self.library.forget_download(track["id"])
                self.library.save_download(track, path)
            self.loading = False
            self.now_artist.set_label(track["artist"])
            if self.hold:
                return  # play picks it up from here
            self.flow.play(track, path, self.resume_at or 0.0)
            self.notify_song(track)

        def failed(message):
            if generation != self.generation:
                return
            self.stop_with_message(message)

        run_in_background(lookup, done, failed)

    def stop_with_message(self, message):
        self.loading = False
        self.player.stop()
        if self.current:
            self.now_artist.set_label(self.current["artist"])
            if hum_core.is_episode(self.current):
                self.toast(message)
            else:
                self.offer_own_file(self.current, message)
        else:
            self.toast(message)

    # ---------------------------------------------------- your own files

    def offer_own_file(self, track, message):
        """An error toast with a way out: play a file from this computer instead."""
        self.last_offer = track
        toast = Adw.Toast(
            title=GLib.markup_escape_text(message),
            button_label="Use my own file", timeout=15,
        )
        toast.connect("button-clicked", lambda *_: self.choose_own_file(track))
        self.toasts.add_toast(toast)

    def choose_own_file(self, track):
        audio = Gtk.FileFilter(name="Audio files")
        audio.add_mime_type("audio/*")
        filters = Gio.ListStore.new(Gtk.FileFilter)
        filters.append(audio)
        dialog = Gtk.FileDialog(
            title=f"Audio file for {track['title']}", filters=filters,
            default_filter=audio,
        )

        def chosen(dialog, result):
            try:
                file = dialog.open_finish(result)
            except GLib.Error:
                return  # cancelled
            self.use_own_file(track, file)

        dialog.open(self, None, chosen)

    def use_own_file(self, track, file):
        """Keeps a copy of the file as this song's download, then plays it."""
        source = file.get_path()
        if not source:
            self.toast("Hum can only use files saved on this computer")
            return

        def done(saved):
            old = self.library.download_path(track["id"])
            if old and old != saved:
                self.library.forget_download(track["id"])
            self.library.save_download(track, saved)
            self.on_downloads_changed(finished=track)
            self.toast(f"Using your file for {track['title']}")
            if self.current and self.current["id"] == track["id"]:
                self.start_current()

        run_in_background(
            lambda: hum_core.import_audio(track, source), done, self.toast
        )

    def on_player_error(self, message, output=False, position=0.0):
        if not self.current:
            return
        self.resume_at = self.resume_at or (position if position > 1 else None)
        again = self.resume_at is not None
        if output:
            # The speakers or headphones went away. The song is fine, so leave its
            # file alone and try once more when the sound system has settled.
            if self.retried:
                self.loading = False
                self.toast(f"Can't play sound right now: {message}")
                return
            self.retried = self.loading = True
            self.hold = False
            generation = self.generation

            def retry():
                if generation == self.generation:
                    held = self.hold
                    self.start_current(resume=again, retry=True)
                    self.hold = held
                return False

            GLib.timeout_add(1000, retry)
            return
        # A cached file may be damaged, so download it again once before giving up.
        # Never skip ahead on errors: running through the queue hides the fault.
        if not self.retried:
            self.retried = True
            self.start_current(fresh_url=True, resume=again)
            return
        kind = "episode" if hum_core.is_episode(self.current) else "song"
        self.stop_with_message(f"Couldn't play this {kind}: {message}")

    def mark_playing(self):
        """Highlights the current song wherever it's listed."""
        for entry in self.lists.values():
            for child in children_of(entry["box"]):
                self.mark_child(child)

    def mark_child(self, child):
        current = self.current["id"] if self.current else None
        if current and getattr(child, "track", {}).get("id") == current:
            child.add_css_class("now-playing")
        else:
            child.remove_css_class("now-playing")

    def set_loop_mode(self, mode):
        self.loop_mode = mode if mode in LOOP_LABELS else "off"
        self.loop_button.set_icon_name(LOOP_ICONS[self.loop_mode])
        self.loop_button.set_tooltip_text(LOOP_LABELS[self.loop_mode])
        if self.loop_mode == "off":
            self.loop_button.remove_css_class("accent")
        else:
            self.loop_button.add_css_class("accent")

    def cycle_loop(self):
        modes = list(LOOP_LABELS)
        mode = modes[(modes.index(self.loop_mode) + 1) % len(modes)]
        self.set_loop_mode(mode)
        self.library.set_setting("loop", mode)

    def notify_song(self, track):
        """A desktop notification, only when Hum isn't the window in front."""
        if not self.setting_on("notify") or self.is_active():
            return
        note = Gio.Notification.new(track["title"])
        note.set_body(track["artist"])
        cover = self.cover_if_saved(track)
        if cover:
            note.set_icon(Gio.FileIcon.new(Gio.File.new_for_path(str(cover))))
        self.get_application().send_notification("now-playing", note)

    def toggle_lyrics(self):
        if self.stack.get_visible_child_name() == "lyrics":
            self.stack.set_visible_child_name(self.before_lyrics or "home")
        else:
            self.before_lyrics = self.stack.get_visible_child_name()
            self.stack.set_visible_child_name("lyrics")

    def save_progress(self, finished=False):
        """Remembers the place in the current episode. Does nothing for songs."""
        if not hum_core.is_episode(self.current):
            return
        duration = self.player.duration() or self.current["duration_ms"] / 1000
        if finished:
            self.library.save_progress(self.current, duration, duration, True)
            return
        position = self.player.position()
        # Until the saved place is restored, the player is still at the start.
        if self.loading or self.resume_at or position < 5:
            return
        self.library.save_progress(self.current, position, duration)

    def show_skip_buttons(self):
        episode = hum_core.is_episode(self.current)
        self.skip_back.set_visible(episode)
        self.skip_ahead.set_visible(episode)
        self.speed_button.set_visible(episode)

    def use_saved_speed(self):
        """Podcasts and songs each keep their own speed."""
        kind = "pod" if hum_core.is_episode(self.current) else "fx"
        self.player.set_effects(
            speed=float(self.library.setting(f"{kind}_speed", "1")),
            keep_pitch=self.library.setting(f"{kind}_keep_pitch", "1") == "1",
        )
        self.show_sound_changed()

    def show_speed_menu(self, button):
        self.menu(button, [
            (f"{speed:g}×", lambda speed=speed: self.set_sound(speed=speed))
            for speed in PODCAST_SPEEDS
        ])

    def mark_played(self, track, played):
        if played:
            length = track["duration_ms"] / 1000
            self.library.save_progress(track, length, length, True)
        else:
            self.library.forget_progress(track["id"])
        if self.podcasts_page.refill:
            self.podcasts_page.refill()
        self.refresh_visible()

    # --------------------------------------------------------- autoplay

    def keep_playing(self):
        """For when the queue runs out: finds the next episode of the series, or
        similar songs, and plays on. Returns False when that's turned off."""
        if self.dj.carry_on():
            return True
        track = self.current
        episode = hum_core.is_episode(track)
        key = "autoplay_podcasts" if episode else "autoplay_songs"
        if not track or not self.setting_on(key, True):
            return False
        if self.finding is not None:
            return True
        token = self.finding = object()
        self.now_artist.set_label(
            "Finding the next episode…" if episode else "Finding similar songs…"
        )
        seeds = [track, *reversed(self.queue[-12:])]
        show = {"id": track.get("podcast_id"), "name": track["artist"],
                "cover_url": track.get("cover_url")}

        def work():
            if episode:
                return hum_podcasts.load_show(show)[1]
            return hum_search.similar(seeds)

        def finish():
            if self.finding is not token:
                return False  # something else was played, or the sleep timer ended
            self.finding = None
            self.now_artist.set_label(track["artist"])
            return True

        def done(found):
            if not finish():
                return
            if self.queue_index + 1 >= len(self.queue):
                if episode:
                    following = hum_podcasts.following_episode(
                        found, track, lambda i: (self.library.progress(i) or {}).get("finished")
                    )
                    if following is None:
                        self.toast("That was the last episode")
                        return
                    self.queue.append(following)
                else:
                    self.queue += self.library.use_saved(found, hum_search.song_key)
            self.queue_index += 1
            self.start_current()
            if self.stack.get_visible_child_name() == "queue":
                self.refresh_visible()

        def failed(message):
            if finish():
                self.toast(message)

        run_in_background(work, done, failed)
        return True

    def start_radio(self, track):
        """Plays a song, then songs like it."""
        self.toast(f"Starting {track['title']} radio…")
        generation = self.generation

        def done(found):
            if generation == self.generation:  # nothing else was started meanwhile
                songs = self.library.use_saved(found, hum_search.song_key)
                self.play_list([track, *songs], 0)

        run_in_background(lambda: hum_search.similar([track]), done, self.toast)

    def skip(self, seconds):
        if self.current and not self.loading and self.player.duration() > 0:
            target = self.position() + seconds
            self.player.seek(min(max(target, 0), self.player.duration() - 1))

    def position(self):
        """Where the song is, or where it will start when it isn't playing yet."""
        return self.player.position() if self.resume_at is None else self.resume_at

    def seek(self, seconds):
        seconds = max(seconds, 0)
        if self.loading or not self.player.duration():
            self.resume_at = seconds or None  # used when it starts
        else:
            self.resume_at = None
            self.player.seek(seconds)

    def play(self):
        if self.loading:
            self.hold = False
        elif not self.player.is_playing():
            self.toggle_play()

    def pause(self):
        if self.loading:
            self.hold = True
        elif self.player.is_playing():
            self.player.pause()

    def on_track_end(self):
        self.save_progress(finished=True)
        if self.lyrics_page.typer is not None:
            # Typing to the beat: stay on this song instead of moving on.
            self.player.stop()
            self.seek_bar.set_value(0)
            return
        if self.sleep_after_song:
            self.cancel_sleep()
            self.stop_playback()
            self.toast("Sleep timer: stopped after the song")
            return
        if self.loop_mode == "one":
            self.start_current()
        elif self.queue_index + 1 < len(self.queue):
            self.queue_index += 1
            self.start_current()
        elif self.series_goes_on():
            self.stop_playback()
        elif self.loop_mode == "all" and self.queue:
            self.queue_index = 0
            self.start_current()
        else:
            self.stop_playback()
            self.keep_playing()

    def series_goes_on(self):
        """A series moves on even in Loop all, which people leave on for music."""
        return hum_core.is_episode(self.current) and self.keep_playing()

    def next(self):
        # Next always moves on, even in Loop one, so you can't get stuck on a song.
        if self.queue_index + 1 < len(self.queue):
            self.queue_index += 1
            self.start_current()
        elif self.series_goes_on():
            pass
        elif self.loop_mode == "all" and self.queue:
            self.queue_index = 0
            self.start_current()
        else:
            self.keep_playing()

    def previous(self):
        if self.position() > 3 or self.queue_index <= 0:
            if self.current:
                self.seek(0)
            return
        self.queue_index -= 1
        self.start_current()

    def toggle_play(self):
        if self.current is None:
            return
        if self.loading:
            self.hold = not self.hold
        elif self.player.is_playing():
            self.player.pause()
        elif self.player.position() > 0:
            self.player.resume()
        else:
            self.start_current(resume=self.resume_at is not None)

    def tick(self):
        playing = self.player.is_playing() or (self.loading and not self.hold)
        self.play_button.set_icon_name(
            "hum-pause-symbolic" if playing else "hum-play-symbolic"
        )
        if self.current and not self.loading:
            if self.player.duration() > 0 and not self.player.starting():
                self.resume_at = None  # it's there now
            position = self.position()
            duration = self.player.duration() or self.current["duration_ms"] / 1000
            if duration:
                self.seek_bar.set_range(0, duration)
                self.total.set_label(format_time(duration))
            self.seek_bar.set_value(position)
            self.elapsed.set_label(format_time(position))
            if self.player.position() > 1 and not self.recorded:
                self.recorded = True
                # Episodes stay out of History, so Wrapped and Home are only music.
                if not hum_core.is_episode(self.current):
                    self.library.add_history(self.current)
        self.flow.tick()
        self.update_presence()
        self.media.update()
        self.update_bridge()
        if self.discord_status:
            self.discord_status.set_subtitle(self.presence.status)
        if self.sleep_deadline:
            left = self.sleep_deadline - time.monotonic()
            if left <= 0:
                self.cancel_sleep()
                self.finding = None
                self.dj.waiting = False
                self.pause()
                self.toast("Sleep timer: paused")
            else:
                self.sleep_button.set_tooltip_text(
                    f"Sleep timer: {format_time(left)} left"
                )
        self.ticks += 1
        if self.ticks % 10 == 0:
            self.save_session()
            if self.player.is_playing():
                self.save_progress()
        return GLib.SOURCE_CONTINUE

    # ------------------------------------------------------ sleep timer

    def show_sleep_menu(self, button):
        items = []
        for label, value in SLEEP_CHOICES:
            items.append((label, lambda value=value: self.set_sleep(value)))
        if self.sleep_deadline or self.sleep_after_song:
            items.append(("Turn off the timer", self.cancel_sleep))
        self.menu(button, items)

    def set_sleep(self, value):
        self.cancel_sleep()
        if value == "song":
            self.sleep_after_song = True
            self.sleep_button.set_tooltip_text("Sleep timer: stops after this song")
            self.toast("Hum will stop after this song")
        else:
            self.sleep_deadline = time.monotonic() + value * 60
            self.toast(f"Hum will pause in {value} minutes")
        self.sleep_button.add_css_class("accent")

    def cancel_sleep(self):
        self.sleep_deadline = None
        self.sleep_after_song = False
        self.sleep_button.remove_css_class("accent")
        self.sleep_button.set_tooltip_text("Sleep timer")

    # --------------------------------------------------- resume session

    def save_session(self):
        if not self.setting_on("resume", True) or self.library.private:
            return
        position = self.player.position() if self.current else 0
        if self.resume_at and position <= 0:
            position = self.resume_at
        # A very long queue is saved as the part around the current song.
        first = max(0, min(self.queue_index - 100, len(self.queue) - SESSION_SONGS))
        data = json.dumps({
            "queue": self.queue[first:first + SESSION_SONGS],
            "index": self.queue_index - first,
            "position": round(position, 1),
            "playlist": self.flow.playlist,
        })
        if data != self.session_saved:
            self.session_saved = data
            self.library.set_setting("session", data)

    def restore_session(self):
        """Puts back the last queue and song, paused, ready to continue."""
        try:
            data = json.loads(self.library.setting("session", "") or "{}")
            queue, index = data.get("queue") or [], int(data.get("index", -1))
        except (ValueError, TypeError):
            return
        if not 0 <= index < len(queue):
            return
        self.queue, self.queue_index = queue, index
        self.flow.playlist = data.get("playlist")
        track = self.current = queue[index]
        self.resume_at = float(data.get("position") or 0) or None
        self.recorded = (self.resume_at or 0) > 1  # already in History
        self.now_title.set_label(track["title"])
        self.now_artist.set_label(track["artist"])
        self.show_skip_buttons()
        self.use_saved_speed()
        self.now_art.set_track({**track, "video_id": self.library.video_id(track["id"])})
        self.now_like.set_sensitive(True)
        self.sync_like(track["id"], self.library.is_liked(track["id"]))
        self.lyrics_page.load(track)
        if self.resume_at:
            self.elapsed.set_label(format_time(self.resume_at))
        if track.get("duration_ms"):
            self.seek_bar.set_range(0, track["duration_ms"] / 1000)
            self.seek_bar.set_value(self.resume_at or 0)
            self.total.set_label(format_time(track["duration_ms"] / 1000))

    # -------------------------------------------------------- shortcuts

    def add_shortcuts(self):
        def volume(step):
            self.volume.set_value(min(max(self.volume.get_value() + step, 0), 1))

        def search():
            self.stack.set_visible_child_name("search")
            self.search_entry.grab_focus()

        def like():
            if self.current:
                self.now_like.set_active(not self.now_like.get_active())

        actions = {
            "space": self.toggle_play,
            "<Control>Right": self.next,
            "<Control>Left": self.previous,
            "<Control>Up": lambda: volume(0.05),
            "<Control>Down": lambda: volume(-0.05),
            "<Control>f": search,
            "<Control>y": self.toggle_lyrics,
            "<Control>l": like,
            "<Control>s": lambda: self.set_shuffle(not self.shuffle),
            "<Control>r": self.cycle_loop,
            "<Control><Shift>p": lambda: self.set_private(not self.library.private),
            "<Control>comma": self.open_settings,
            "<Control>q": self.close,
        }
        controller = Gtk.ShortcutController()
        for trigger, action in actions.items():
            controller.add_shortcut(
                Gtk.Shortcut.new(
                    Gtk.ShortcutTrigger.parse_string(trigger),
                    Gtk.CallbackAction.new(lambda *_a, action=action: action() or True),
                )
            )
        self.add_controller(controller)

    # ----------------------------------------------------------- discord

    def apply_discord_settings(self):
        client_id = self.library.setting("discord_id", "")
        enabled = self.library.setting("discord_on", "0") == "1"
        valid = hum_discord.is_valid_id(client_id)
        self.presence.configure(client_id if enabled and valid else None)
        self.presence_sent = None

    def update_presence(self):
        """Tells Discord what's playing. Called on every tick; sends only changes."""
        if self.library.private:
            return  # set_private took the last song off Discord
        if self.loading:
            return  # keep showing the last song until the next one starts
        position = self.player.position()
        playing = self.player.is_playing()
        if not self.current or not (playing or position > 0):
            if self.presence_sent is not None:
                self.presence_sent = None
                self.presence.update(None)
            return
        if playing and position <= 0:
            return  # still starting, so there's no time to show yet
        track = self.current
        duration = self.player.duration() or track["duration_ms"] / 1000
        start = time.time() - position
        previous = self.presence_sent
        if (
            previous
            and previous["id"] == track["id"]
            and previous["playing"] == playing
            and previous["duration"] == duration
            # Normal drift is tiny, so a bigger jump means someone seeked.
            and (not playing or abs(previous["start"] - start) < 3)
        ):
            return
        self.presence_sent = {
            "id": track["id"], "playing": playing,
            "duration": duration, "start": start,
        }
        self.presence.update(
            hum_discord.make_activity(
                track["title"], track["artist"], playing,
                int(start * 1000),
                int((start + duration) * 1000) if duration else None,
            )
        )

    def open_settings(self, *_):
        if self.settings_dialog:
            return
        dialog = Adw.PreferencesDialog(title="Settings")
        self.settings_dialog = dialog
        page = Adw.PreferencesPage(title="General", icon_name="hum-gear-symbolic")
        dialog.add(page)

        def switch(group, key, title, subtitle, default, changed=None):
            row = Adw.SwitchRow(
                title=title, subtitle=subtitle, active=self.setting_on(key, default)
            )

            def flipped(row, _param):
                self.library.set_setting(key, "1" if row.get_active() else "0")
                if changed:
                    changed(row.get_active())

            row.connect("notify::active", flipped)
            group.add(row)
            return row

        def button_row(group, title, subtitle, label, action, danger=False):
            row = Adw.ActionRow(title=title, subtitle=subtitle)
            button = Gtk.Button(label=label, valign=Gtk.Align.CENTER)
            if danger:
                button.add_css_class("destructive-action")
            button.connect("clicked", lambda *_: action(button))
            row.add_suffix(button)
            group.add(row)
            return row

        downloads = Adw.PreferencesGroup(title="Downloads")
        self.auto_download_row = switch(
            downloads, "auto_download", "Download playlist songs automatically",
            "Every song in your playlists is saved, so it plays without internet",
            False, self.on_auto_download_changed,
        )
        self.saved_row = button_row(
            downloads, "Saved songs", "", "Open folder",
            lambda _b: self.open_folder(hum_core.DOWNLOAD_DIR),
        )
        button_row(
            downloads, "Delete all downloads", "Songs stay in your library and playlists",
            "Delete", lambda _b: self.confirm(
                "Delete all downloads?",
                "Songs will stream again until you download them again.",
                "Delete", self.forget_all_downloads,
            ), danger=True,
        )
        page.add(downloads)

        playback = Adw.PreferencesGroup(title="Playback")
        switch(playback, "resume", "Pick up where you left off",
               "Reopening Hum brings back your queue and song", True)
        switch(playback, "autoplay_podcasts", "Play the next podcast episode",
               "When an episode ends, the series carries on by itself", True)
        switch(playback, "autoplay_songs", "Keep playing similar songs",
               "When the queue runs out. Loop has to be off", True)
        switch(playback, "notify", "Notify when a song starts",
               "Only while Hum isn't the window in front", False)
        fade = Adw.ComboRow(
            title="Crossfade", subtitle="Songs fade into each other. Not used for podcasts",
            model=Gtk.StringList.new(
                ["Off"] + [f"{n} second" + ("" if n == 1 else "s") for n in range(1, 13)]
            ),
        )
        fade.set_selected(self.flow.crossfade())
        fade.connect("notify::selected", lambda row, _param: self.library.set_setting(
            "crossfade", row.get_selected()
        ))
        playback.add(fade)
        switch(playback, "same_volume", "Same volume for every song",
               "Turns loud songs down, and quiet ones up as far as they allow", False)
        kinds = ("random", "fewer")
        shuffle = Adw.ComboRow(
            title="Shuffle", subtitle="Fewer repeats spreads out artists and songs "
                                      "you just heard",
            model=Gtk.StringList.new(["Random", "Fewer repeats"]),
        )
        shuffle.set_selected(kinds.index(self.library.setting("shuffle_kind", "random")))
        shuffle.connect("notify::selected", lambda row, _param: self.set_shuffle_kind(
            kinds[row.get_selected()]
        ))
        playback.add(shuffle)
        switch(playback, "looping_video", "Video behind the lyrics",
               "A few silent seconds of the music video, for songs that have one", False,
               self.looping_video.turn)
        # A dropdown, not a spin button: some icon themes hide the spin's "+".
        cache = Adw.ComboRow(
            title="Streaming cache size",
            subtitle="Recently played songs kept so they start instantly",
            model=Gtk.StringList.new([f"{size:g} GB" for size in CACHE_SIZES]),
        )
        current = float(self.library.setting("cache_gb", "1"))
        cache.set_selected(min(
            range(len(CACHE_SIZES)), key=lambda i: abs(CACHE_SIZES[i] - current)
        ))
        cache.connect("notify::selected", self.on_cache_size_changed)
        playback.add(cache)
        self.cache_row = button_row(
            playback, "Clear streaming cache", "", "Clear",
            lambda _b: (hum_core.clear_cache(), self.update_storage_rows(),
                        self.toast("Cache cleared")),
        )
        page.add(playback)

        library = Adw.PreferencesGroup(title="Library")
        switch(library, "private_session", "Private session",
               "Plays don't count in History, mixes or Wrapped and don't show on "
               "Discord, until you turn it off", False, self.set_private)
        button_row(
            library, "Clear listening history",
            "Also resets Play again and the songs recommendations are based on",
            "Clear", lambda _b: self.confirm(
                "Clear your listening history?", "This can't be undone.",
                "Clear", self.clear_history,
            ), danger=True,
        )
        page.add(library)

        discord = Adw.PreferencesGroup(
            title="Discord",
            description="Create an application called Hum in the Discord Developer "
                        "Portal, then paste its Application ID here.",
        )
        self.discord_switch = Adw.SwitchRow(
            title="Show what you're playing on Discord",
            active=self.setting_on("discord_on"),
        )
        discord.add(self.discord_switch)
        self.discord_entry = Adw.EntryRow(
            title="Application ID", text=self.library.setting("discord_id", "")
        )
        discord.add(self.discord_entry)
        self.discord_status = Adw.ActionRow(title="Status", subtitle=self.presence.status)
        portal = Gtk.Button(label="Developer Portal", valign=Gtk.Align.CENTER)
        portal.connect(
            "clicked",
            lambda *_: Gtk.UriLauncher.new(
                "https://discord.com/developers/applications"
            ).launch(self, None, None),
        )
        self.discord_status.add_suffix(portal)
        discord.add(self.discord_status)

        def save_discord(*_):
            text = self.discord_entry.get_text().strip()
            valid = hum_discord.is_valid_id(text)
            if text and not valid:
                self.discord_entry.add_css_class("error")
            else:
                self.discord_entry.remove_css_class("error")
            if valid or not text:
                self.library.set_setting("discord_id", text)
            self.library.set_setting(
                "discord_on", "1" if self.discord_switch.get_active() else "0"
            )
            self.apply_discord_settings()

        self.discord_entry.connect("changed", save_discord)
        self.discord_switch.connect("notify::active", save_discord)
        page.add(discord)

        upkeep = Adw.PreferencesGroup(title="Maintenance")
        button_row(upkeep, "Update yt-dlp", "Try this if songs stop playing",
                   "Update", self.on_update_clicked)
        page.add(upkeep)

        keys = Adw.PreferencesPage(title="Shortcuts", icon_name="hum-keyboard-symbolic")
        keys_group = Adw.PreferencesGroup(title="Keyboard shortcuts")
        for _trigger, shown, meaning in SHORTCUTS:
            row = Adw.ActionRow(title=meaning)
            key = Gtk.Label(label=shown)
            key.add_css_class("keycap")
            row.add_suffix(key)
            keys_group.add(row)
        keys.add(keys_group)
        dialog.add(keys)

        self.update_storage_rows()
        dialog.connect("closed", self.on_settings_closed)
        dialog.present(self)

    def on_settings_closed(self, _dialog):
        self.settings_dialog = None
        self.discord_status = None

    def update_storage_rows(self):
        count = len(self.downloaded)
        self.saved_row.set_subtitle(
            f"{count} song" + ("" if count == 1 else "s")
            + f"  ·  {format_size(hum_core.folder_bytes(hum_core.DOWNLOAD_DIR))}"
        )
        self.cache_row.set_subtitle(
            f"Using {format_size(hum_core.folder_bytes(hum_core.CACHE_DIR))}"
        )

    def on_auto_download_changed(self, on):
        if on:
            self.download_many(self.library.all_playlist_tracks())

    def on_cache_size_changed(self, row, _param):
        size = CACHE_SIZES[row.get_selected()]
        self.library.set_setting("cache_gb", size)
        hum_core.CACHE_LIMIT_BYTES = int(size * 1024 ** 3)

    def forget_all_downloads(self):
        self.downloader.cancel()
        self.library.forget_all_downloads()
        self.on_downloads_changed(finished=True)
        self.toast("All downloads deleted")

    def clear_history(self):
        self.library.clear_history()
        self.home_stale = True
        self.toast("History cleared")
        self.refresh_visible()

    def open_folder(self, folder):
        folder.mkdir(parents=True, exist_ok=True)
        Gtk.FileLauncher.new(Gio.File.new_for_path(str(folder))).launch(
            self, None, None
        )

    def on_seek(self, _scale, _scroll, value):
        if self.current:
            self.seek(value)
        return False

    # ------------------------------------------------------------ sound

    SOUND_PRESETS = (
        ("Normal", {}),
        ("Slowed + reverb", {"speed": 0.85, "keep_pitch": False, "reverb": 0.6, "bass": 3}),
        ("Nightcore", {"speed": 1.25, "keep_pitch": False, "treble": 2}),
        ("Bass boost", {"bass": 8}),
        ("Karaoke", {"karaoke": True}),
    )

    def load_sound(self):
        saved = {}
        for key, default in hum_core.Player.DEFAULT_EFFECTS.items():
            raw = self.library.setting(f"fx_{key}", None)
            if raw is None and key == "bass":
                raw = self.library.setting("bass", None)  # from the first bass slider
            if raw is not None:
                saved[key] = raw == "1" if isinstance(default, bool) else float(raw)
        self.player.set_effects(**saved)
        self.show_sound_changed()

    def show_sound_changed(self):
        changed = self.player.has_effects() and any(
            self.player.effects[k] != v for k, v in hum_core.Player.DEFAULT_EFFECTS.items()
        )
        if changed:
            self.sound_button.add_css_class("accent")
        else:
            self.sound_button.remove_css_class("accent")
        self.speed_button.set_label(f"{self.player.effects['speed']:g}×")

    def set_sound(self, **changes):
        self.player.set_effects(**changes)
        for key in changes:
            value = self.player.effects[key]
            own = key in ("speed", "keep_pitch") and hum_core.is_episode(self.current)
            self.library.set_setting(
                f"{'pod' if own else 'fx'}_{key}", ("1" if value else "0") if isinstance(value, bool) else value
            )
        self.show_sound_changed()

    def show_sound_panel(self, button):
        if not self.player.has_effects():
            self.toast("Sound effects need gst-plugins-good and gst-plugins-bad")
            return
        popover = Gtk.Popover()
        popover.set_parent(button)
        popover.connect("closed", lambda p: GLib.idle_add(p.unparent))
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        for side in ("top", "bottom", "start", "end"):
            getattr(box, f"set_margin_{side}")(12)
        box.set_size_request(320, -1)
        title = Gtk.Label(label="Sound", xalign=0)
        title.add_css_class("title-4")
        box.append(title)

        presets = Gtk.FlowBox(selection_mode=Gtk.SelectionMode.NONE,
                              max_children_per_line=3, column_spacing=6, row_spacing=6)
        box.append(presets)
        controls = {}

        def slider(key, label, low, high, step, describe):
            row = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
            head = Gtk.Box()
            head.append(Gtk.Label(label=label, xalign=0, hexpand=True))
            value_label = Gtk.Label(xalign=1)
            value_label.add_css_class("dim-label")
            head.append(value_label)
            row.append(head)
            scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, low, high, step)
            scale.add_css_class("slim")
            scale.set_draw_value(False)
            scale.set_value(self.player.effects[key])
            neutral = hum_core.Player.DEFAULT_EFFECTS[key]
            scale.add_mark(neutral, Gtk.PositionType.BOTTOM, None)
            value_label.set_label(describe(scale.get_value()))

            def moved(scale):
                value = round(scale.get_value() / step) * step
                value_label.set_label(describe(value))
                if abs(value - self.player.effects[key]) > 1e-6:
                    self.set_sound(**{key: value})

            scale.connect("value-changed", moved)
            row.append(scale)
            box.append(row)
            controls[key] = scale.set_value

        def toggle(key, label, subtitle):
            row = Gtk.Box(spacing=12)
            text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, hexpand=True)
            text.append(Gtk.Label(label=label, xalign=0))
            hint = Gtk.Label(label=subtitle, xalign=0, wrap=True)
            hint.add_css_class("dim-label")
            hint.add_css_class("caption")
            text.append(hint)
            row.append(text)
            switch = Gtk.Switch(active=self.player.effects[key], valign=Gtk.Align.CENTER)
            switch.connect("notify::active",
                           lambda sw, _p: sw.get_active() != self.player.effects[key]
                           and self.set_sound(**{key: sw.get_active()}))
            row.append(switch)
            box.append(row)
            controls[key] = switch.set_active

        def db(value):
            value = round(value)
            return "Normal" if value == 0 else f"{'+' if value > 0 else '−'}{abs(value)} dB"

        slider("speed", "Speed", 0.5, 2.0, 0.05,
               lambda v: "Normal" if abs(v - 1) < 1e-6 else f"{v:.2f}×")
        toggle("keep_pitch", "Keep the voice pitch",
               "Off makes faster songs higher and slower songs deeper")
        slider("bass", "Bass", -12, 12, 1, db)
        slider("treble", "Treble", -12, 12, 1, db)
        slider("reverb", "Reverb", 0, 1, 0.05,
               lambda v: "Off" if v <= 0 else f"{round(v * 100)}%")
        toggle("karaoke", "Remove vocals",
               "Karaoke mode; works best on songs with centered vocals")

        def apply_preset(changes):
            values = dict(hum_core.Player.DEFAULT_EFFECTS, **changes)
            self.set_sound(**values)
            for key, value in values.items():
                controls[key](value)

        for name, changes in self.SOUND_PRESETS:
            chip = Gtk.Button(label=name)
            chip.add_css_class("pill")
            chip.connect("clicked", lambda _b, c=changes: apply_preset(c))
            presets.append(chip)

        popover.set_child(box)
        popover.popup()

    def on_volume(self, scale):
        value = scale.get_value()
        self.player.set_volume(value)
        if self.volume_timer:
            GLib.source_remove(self.volume_timer)
        self.volume_timer = GLib.timeout_add(400, self.save_volume)  # not on every step

    def save_volume(self):
        self.volume_timer = None
        self.library.set_setting("volume", self.volume.get_value())
        return False

    # ----------------------------------------------------------- actions

    def on_like(self, button, track):
        self.show_heart(button)
        if self.syncing_likes:
            return
        self.library.set_liked(track, button.get_active())
        self.sync_like(track["id"], button.get_active())
        if self.stack.get_visible_child_name() == "liked":
            GLib.idle_add(self.refresh_visible)

    def on_now_like(self, button):
        self.show_heart(button)
        if self.syncing_likes or self.current is None:
            return
        self.library.set_liked(self.current, button.get_active())
        self.sync_like(self.current["id"], button.get_active())
        if self.stack.get_visible_child_name() == "liked":
            GLib.idle_add(self.refresh_visible)

    def sync_like(self, track_id, liked):
        """Makes every heart showing this song agree, without saving again."""
        self.syncing_likes = True
        for entry in self.lists.values():
            for child in children_of(entry["box"]):
                if (
                    getattr(child, "track", {}).get("id") == track_id
                    and hasattr(child, "like_button")
                ):
                    child.like_button.set_active(liked)
        if self.current and self.current["id"] == track_id:
            self.now_like.set_active(liked)
        self.syncing_likes = False

    def add_track(self, playlist, track, popover):
        popover.popdown()
        self.add_songs(playlist, track if isinstance(track, list) else [track])

    def on_add_to_playlist(self, _button, track, playlist, popover):
        self.add_track(playlist, track, popover)

    def on_add_to_new_playlist(self, entry, track, popover):
        name = entry.get_text().strip()
        if not name:
            return
        playlist_id = self.library.create_playlist(name)
        self.add_track({"id": playlist_id, "name": name}, track, popover)

    def on_new_playlist(self, entry):
        name = entry.get_text().strip()
        if not name:
            return
        playlist_id = self.library.create_playlist(name)
        entry.set_text("")
        self.selected_playlist = {"id": playlist_id, "name": name}
        self.refresh_playlists()

    def on_playlist_selected(self, _list, row):
        if row is None:
            return
        if self.selected_playlist != row.playlist:
            self.selected_playlist = row.playlist
            self.show_selected_playlist()

    def on_play_playlist(self, _button):
        tracks = self.lists["playlist"]["tracks"]
        if tracks:
            self.play_list(tracks, 0, "playlist")
        else:
            self.toast("This playlist is empty")

    def on_delete_playlist(self, _button):
        selected = self.selected_playlist
        if selected is None:
            return
        dialog = Adw.AlertDialog(
            heading=f"Delete “{selected['name']}”?",
            body="The songs stay in your library, but this list can't be restored.",
        )
        dialog.add_response("cancel", "Cancel")
        dialog.add_response("delete", "Delete")
        dialog.set_response_appearance(
            "delete", Adw.ResponseAppearance.DESTRUCTIVE
        )
        dialog.set_close_response("cancel")

        def answered(_dialog, response):
            if response == "delete":
                self.library.delete_playlist(selected["id"])
                self.selected_playlist = None
                self.refresh_playlists()

        dialog.connect("response", answered)
        dialog.present(self)

    def on_remove_from_playlist(self, _button, track):
        if self.selected_playlist:
            self.library.remove_from_playlist(
                self.selected_playlist["id"], track["id"]
            )
            GLib.idle_add(self.refresh_playlists)

    def on_update_clicked(self, button):
        button.set_sensitive(False)
        self.toast("Updating yt-dlp…")

        def done(version):
            button.set_sensitive(True)
            self.toast(f"yt-dlp is up to date ({version})")

        def failed(message):
            button.set_sensitive(True)
            self.toast(message)

        run_in_background(hum_core.update_ytdlp, done, failed)

    def toast(self, message):
        self.toasts.add_toast(Adw.Toast(title=GLib.markup_escape_text(message)))

    def update_bridge(self):
        track = self.current
        lyrics = None
        page = getattr(self, "lyrics_page", None)
        if track and page is not None and page.track and page.track.get("id") == track.get("id"):
            lyrics = page.lyrics
        loading = self.loading
        self.bridge.update(
            track,
            self.player.is_playing() and not loading,
            0 if loading else self.position(),
            (self.player.duration() or (track or {}).get("duration_ms", 0) / 1000) if track else 0,
            lyrics,
            self.player.effects.get("speed", 1.0),
        )

    def on_close(self, *_):
        self.save_session()
        self.save_progress()
        if self.volume_timer:
            GLib.source_remove(self.volume_timer)
            self.save_volume()
        self.dj.stop()
        self.player.stop()
        self.bridge.close()
        return False


class HumApp(Adw.Application):
    def __init__(self):
        super().__init__(application_id=APP_ID)
        self.window = None

    def do_activate(self):
        if self.window is None:
            self.window = HumWindow(self)
        self.window.present()


def main():
    return HumApp().run(sys.argv)


if __name__ == "__main__":
    sys.exit(main())
