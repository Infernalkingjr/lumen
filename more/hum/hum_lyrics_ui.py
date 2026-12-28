"""Hum lyrics screens: the live word-by-word view and "Type to the beat"."""
import threading
import time

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Adw, Gdk, GLib, Gtk  # noqa: E402

import hum_lyrics  # noqa: E402
from hum_core import HumError  # noqa: E402

DIM = "40%"  # how faint words are before they're sung
HOLD_AFTER_LINE = 1.5  # seconds a line stays lit after it ends
MANUAL_SCROLL_PAUSE = 4  # seconds auto-scroll waits after you scroll yourself


def in_background(work, done, failed):
    def runner():
        try:
            result = work()
        except HumError as error:
            GLib.idle_add(failed, str(error))
        except Exception as error:  # noqa: BLE001
            GLib.idle_add(failed, f"Something went wrong: {error}")
        else:
            GLib.idle_add(done, result)

    threading.Thread(target=runner, daemon=True).start()


def escape(text):
    return GLib.markup_escape_text(text)


def current_line(lines, position):
    """Index of the line being sung, or None between lines."""
    index = None
    for i, line in enumerate(lines):
        if line["start"] is not None and line["start"] <= position:
            index = i
        else:
            break
    if index is None:
        return None
    line = lines[index]
    following = lines[index + 1]["start"] if index + 1 < len(lines) else None
    end = line["end"] if line["end"] is not None else line["start"] + 4
    if position > end + HOLD_AFTER_LINE and (following is None or position < following):
        return None
    return index


def line_markup(line, position):
    """Sung words in full colour, the word being sung filling letter by letter."""
    words = line["words"]
    if not words:
        return "♪"
    end = line["end"] if line["end"] is not None else words[-1]["start"] + 1
    parts = []
    for i, word in enumerate(words):
        start = word["start"]
        stop = words[i + 1]["start"] if i + 1 < len(words) else max(end, start + 0.3)
        text = word["text"]
        if position >= stop:
            parts.append(escape(text))
        elif position < start:
            parts.append(f'<span alpha="{DIM}">{escape(text)}</span>')
        else:
            body = text.rstrip()
            filled = round(len(body) * (position - start) / max(stop - start, 0.05))
            filled = min(max(filled, 1), len(body))
            parts.append(
                escape(body[:filled])
                + f'<span alpha="{DIM}">{escape(body[filled:] + text[len(body):])}</span>'
            )
    return "".join(parts)


def line_text(line):
    return "".join(w["text"] for w in line["words"]).strip()


class LyricsPage(Gtk.Box):
    """The Lyrics page. The window calls load() whenever the song changes."""

    def __init__(self, window, page_title, sub_label, pill_button, icon_button):
        super().__init__(orientation=Gtk.Orientation.VERTICAL)
        self.window = window
        self.track = None
        self.lyrics = None
        self.labels = []
        self.lit = None  # (line, markup) currently shown, to skip needless redraws
        self.number = 0
        self.scrolled_by_hand = 0
        self.scroll_animation = None
        self.typer = None

        top = Gtk.Box(spacing=10)
        top.set_margin_start(28)
        top.set_margin_end(28)
        top.set_margin_top(6)
        top.set_margin_bottom(6)
        words = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4, hexpand=True)
        words.append(page_title("Lyrics"))
        self.summary = sub_label()
        words.append(self.summary)
        top.append(words)
        self.type_button = pill_button("hum-keyboard-symbolic", "Type to the beat", main=True)
        self.type_button.set_tooltip_text(
            "Type the words as they're sung to time the lyrics yourself"
        )
        self.type_button.connect("clicked", lambda *_: self.open_typer())
        top.append(self.type_button)
        self.more = Gtk.MenuButton(
            icon_name="hum-more-symbolic", tooltip_text="More", valign=Gtk.Align.CENTER
        )
        self.more.add_css_class("flat")
        self.more.add_css_class("circular")
        self.more.set_popover(self.build_menu())
        top.append(self.more)
        self.append(top)

        self.stack = Gtk.Stack(
            vexpand=True, transition_type=Gtk.StackTransitionType.CROSSFADE,
            transition_duration=140,
        )
        self.status = Adw.StatusPage(icon_name="hum-lyrics-symbolic")
        self.status_button = Gtk.Button(halign=Gtk.Align.CENTER)
        self.status_button.add_css_class("pill")
        self.status_button.add_css_class("suggested-action")
        self.status_button.connect("clicked", self.on_status_button)
        self.status.set_child(self.status_button)
        self.stack.add_named(self.status, "status")
        spinner = Adw.Spinner(halign=Gtk.Align.CENTER, valign=Gtk.Align.CENTER)
        spinner.set_size_request(32, 32)
        self.stack.add_named(spinner, "loading")

        self.note = Gtk.Label(wrap=True, xalign=0, visible=False)
        self.note.add_css_class("lyrics-note")
        self.lines_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        self.lines_box.add_css_class("lyrics")
        column = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        column.set_margin_start(28)
        column.set_margin_end(28)
        column.append(self.note)
        column.append(self.lines_box)
        self.clamp = Adw.Clamp(maximum_size=860, tightening_threshold=700, child=column)
        self.scroller = Gtk.ScrolledWindow(vexpand=True, child=self.clamp)
        self.scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.scroller.add_css_class("lyrics-scroller")
        by_hand = Gtk.EventControllerScroll(
            flags=Gtk.EventControllerScrollFlags.VERTICAL
        )
        by_hand.connect("scroll", self.on_scrolled_by_hand)
        self.scroller.add_controller(by_hand)
        self.stack.add_named(self.scroller, "lines")
        self.append(self.stack)

        # Only while the page is showing, or Hum would redraw all day for nothing.
        self.frames = None
        self.connect("map", self.watch_frames, True)
        self.connect("unmap", self.watch_frames, False)
        self.show_nothing_playing()

    # ------------------------------------------------------------ menu

    def build_menu(self):
        popover = Gtk.Popover()
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.use_lrclib = Gtk.Button(label="Use LRCLIB lyrics instead")
        self.use_lrclib.set_tooltip_text("Delete the timing you typed for this song")
        self.use_lrclib.connect("clicked", lambda *_: self.forget_mine(popover))
        again = Gtk.Button(label="Look up lyrics again")
        again.connect("clicked", lambda *_: (popover.popdown(), self.load(self.track, True)))
        for button in (self.use_lrclib, again):
            button.add_css_class("flat")
            button.get_child().set_xalign(0)
            box.append(button)
        popover.set_child(box)
        return popover

    def forget_mine(self, popover):
        popover.popdown()
        track = self.track
        if not track:
            return
        dialog = Adw.AlertDialog(
            heading="Delete your timing?",
            body=f"The lyrics you typed for “{track['title']}” will be deleted.",
        )
        dialog.add_response("cancel", "Keep")
        dialog.add_response("delete", "Delete")
        dialog.set_response_appearance("delete", Adw.ResponseAppearance.DESTRUCTIVE)

        def answered(_dialog, response):
            if response == "delete":
                hum_lyrics.forget_mine(track)
                self.load(track)

        dialog.connect("response", answered)
        dialog.present(self.window)

    # ------------------------------------------------------------ loading

    def show_nothing_playing(self):
        self.status.set_title("Nothing playing")
        self.status.set_description("Play a song and its lyrics will show up here.")
        self.status_button.set_visible(False)
        self.stack.set_visible_child_name("status")
        self.type_button.set_sensitive(False)
        self.more.set_sensitive(False)
        self.summary.set_label("")

    def load(self, track, refresh=False):
        if track is None:
            self.track = None
            self.show_nothing_playing()
            return
        same = self.track and self.track["id"] == track["id"]
        if same and not refresh and self.lyrics is not None:
            return
        self.track = track
        self.lyrics = None
        self.number += 1
        number = self.number
        self.type_button.set_sensitive(True)
        self.more.set_sensitive(True)
        self.summary.set_label(f"{track['title']}  ·  {track['artist']}")
        if track.get("podcast_id"):
            self.use_lrclib.set_visible(False)
            self.type_button.set_sensitive(False)
            self.more.set_sensitive(False)
            self.status.set_title("No lyrics for podcasts")
            self.status.set_description("Lyrics come back with the next song.")
            self.status_button.set_visible(False)
            self.stack.set_visible_child_name("status")
            return
        self.stack.set_visible_child_name("loading")

        def done(lyrics):
            if number == self.number:
                self.show(lyrics)

        def failed(message):
            if number != self.number:
                return
            self.status.set_title("Couldn't load lyrics")
            self.status.set_description(message)
            self.status_button.set_label("Try again")
            self.status_button.action = "retry"
            self.status_button.set_visible(True)
            self.stack.set_visible_child_name("status")

        in_background(lambda: hum_lyrics.lookup(track, refresh), done, failed)

    def show(self, lyrics):
        self.lyrics = lyrics or {}
        self.use_lrclib.set_visible(bool(lyrics) and lyrics.get("source") == "mine")
        if not lyrics:
            self.status.set_title("No lyrics found")
            self.status.set_description(
                "LRCLIB doesn't have this song. Type the words along with the "
                "music and Hum will remember when each one is sung."
            )
            self.status_button.set_label("Type to the beat")
            self.status_button.action = "type"
            self.status_button.set_visible(True)
            self.stack.set_visible_child_name("status")
            return
        source = {"mine": "Timed by you", "lrclib": "From LRCLIB"}[lyrics["source"]]
        if lyrics["synced"] and not lyrics.get("words"):
            source += "  ·  word timing estimated"
        self.summary.set_label(
            f"{self.track['title']}  ·  {self.track['artist']}  ·  {source}"
        )
        self.note.set_visible(not lyrics["synced"])
        self.note.set_label(
            "These lyrics aren't timed yet. Use Type to the beat to time them."
        )
        while child := self.lines_box.get_first_child():
            self.lines_box.remove(child)
        self.labels = []
        self.lit = None
        for line in lyrics["lines"]:
            label = Gtk.Label(wrap=True, xalign=0, use_markup=True)
            label.set_natural_wrap_mode(Gtk.NaturalWrapMode.WORD)
            label.add_css_class("lyric-line")
            text = line_text(line)
            if lyrics["synced"]:
                label.set_markup(escape(text) if text else "♪")
                label.add_css_class("future")
                label.set_cursor_from_name("pointer")
                click = Gtk.GestureClick()
                click.connect("released", self.on_line_clicked, line)
                label.add_controller(click)
            else:
                label.set_markup(escape(text))
                label.add_css_class("plain")
            self.lines_box.append(label)
            self.labels.append(label)
        self.stack.set_visible_child_name("lines")
        self.scroller.get_vadjustment().set_value(0)
        self.scrolled_by_hand = 0

    def on_status_button(self, button):
        if getattr(button, "action", None) == "retry":
            self.load(self.track, refresh=True)
        else:
            self.open_typer()

    # ------------------------------------------------------- live update

    def playing_this(self):
        current = self.window.current
        return bool(self.track and current and current["id"] == self.track["id"]
                    and not self.window.loading)

    def watch_frames(self, _page, on):
        if on and self.frames is None:
            self.frames = self.add_tick_callback(self.on_frame)
        elif not on and self.frames is not None:
            self.remove_tick_callback(self.frames)
            self.frames = None

    def on_frame(self, _widget, _clock):
        lyrics = self.lyrics
        if not lyrics or not lyrics.get("synced") or not self.labels:
            return GLib.SOURCE_CONTINUE
        position = self.window.player.position() if self.playing_this() else 0
        lines = lyrics["lines"]
        index = current_line(lines, position) if self.playing_this() else None
        markup = line_markup(lines[index], position) if index is not None else None
        if (index, markup) == self.lit:
            return GLib.SOURCE_CONTINUE
        previous = self.lit[0] if self.lit else None
        self.lit = (index, markup)
        if index != previous:
            # Lines before the current one are "past", after it "future".
            reference = index
            if reference is None:
                reference = max((i for i, line in enumerate(lines)
                                 if line["start"] <= position), default=-1) + 0.5
            for i, label in enumerate(self.labels):
                for name in ("past", "current", "future"):
                    label.remove_css_class(name)
                if i == index:
                    label.add_css_class("current")
                elif i < reference:
                    label.add_css_class("past")
                else:
                    label.add_css_class("future")
                if i != index:
                    text = line_text(lines[i])
                    label.set_markup(escape(text) if text else "♪")
            if index is not None:
                self.scroll_to(self.labels[index])
        if index is not None:
            self.labels[index].set_markup(markup)
        return GLib.SOURCE_CONTINUE

    def on_scrolled_by_hand(self, *_):
        self.scrolled_by_hand = time.monotonic()
        if self.scroll_animation:
            self.scroll_animation.pause()
        return False

    def scroll_to(self, label):
        if time.monotonic() - self.scrolled_by_hand < MANUAL_SCROLL_PAUSE:
            return
        ok, bounds = label.compute_bounds(self.clamp)
        if not ok:
            return
        adjustment = self.scroller.get_vadjustment()
        middle = bounds.get_y() + bounds.get_height() / 2
        target = middle - adjustment.get_page_size() * 0.4
        target = max(0, min(target, adjustment.get_upper() - adjustment.get_page_size()))
        if self.scroll_animation:
            self.scroll_animation.pause()
        self.scroll_animation = Adw.TimedAnimation(
            widget=self.scroller, value_from=adjustment.get_value(), value_to=target,
            duration=450, target=Adw.PropertyAnimationTarget.new(adjustment, "value"),
            easing=Adw.Easing.EASE_OUT_CUBIC,
        )
        self.scroll_animation.play()

    def on_line_clicked(self, _gesture, _presses, _x, _y, line):
        if not self.playing_this():
            return
        player = self.window.player
        player.seek(max(0, line["start"] - 0.05))
        if not player.is_playing():
            player.resume()
        self.scrolled_by_hand = 0

    # ------------------------------------------------------------ typer

    def open_typer(self):
        track = self.track
        if not track:
            return
        if not self.playing_this():
            self.window.toast("Play the song first, then type along with it")
            return
        guide = []
        if self.lyrics and self.lyrics.get("source") == "lrclib":
            guide = [line_text(line) for line in self.lyrics["lines"] if line_text(line)]
        self.typer = BeatTyper(self.window, track, guide, self.after_typing)
        self.typer.present(self.window)

    def after_typing(self, saved):
        self.typer = None
        if saved:
            self.load(self.track, refresh=True)
            self.window.toast("Saved — your lyrics will play word by word")


class BeatTyper(Adw.Dialog):
    """Type the words as they're sung. Each word is timed by its first letter."""

    def __init__(self, window, track, guide, closed):
        super().__init__(title="Type to the beat", content_width=760, content_height=640)
        self.window = window
        self.player = window.player
        self.track = track
        self.guide = guide
        self.closed = closed
        self.saved = False
        self.lines = []  # finished lines, in the same shape hum_lyrics uses
        self.times = []  # start time of each word typed on the current line
        self.word_start = None  # when the first key of the next word was pressed
        self.lost_song = False
        self.delay = float(window.library.setting("beat_delay", "0.25"))

        view = Adw.ToolbarView()
        header = Adw.HeaderBar()
        self.save_button = Gtk.Button(label="Save", sensitive=False)
        self.save_button.add_css_class("suggested-action")
        self.save_button.connect("clicked", lambda *_: self.save())
        header.pack_end(self.save_button)
        view.add_top_bar(header)

        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        body.set_margin_start(24)
        body.set_margin_end(24)
        body.set_margin_bottom(20)

        song = Gtk.Box(spacing=12)
        names = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, hexpand=True)
        title = Gtk.Label(label=track["title"], xalign=0, ellipsize=3)
        title.add_css_class("now-title")
        names.append(title)
        artist = Gtk.Label(label=track["artist"], xalign=0, ellipsize=3)
        artist.add_css_class("now-artist")
        names.append(artist)
        song.append(names)
        back = Gtk.Button(icon_name="hum-previous-symbolic", valign=Gtk.Align.CENTER,
                          tooltip_text="Back 5 seconds (Alt+←)")
        back.add_css_class("circular")
        back.connect("clicked", lambda *_: self.rewind(5))
        song.append(back)
        self.play_button = Gtk.Button(icon_name="hum-pause-symbolic",
                                      valign=Gtk.Align.CENTER,
                                      tooltip_text="Play or pause (Ctrl+P)")
        self.play_button.add_css_class("play-big")
        self.play_button.connect("clicked", lambda *_: self.toggle_play())
        song.append(self.play_button)
        self.clock = Gtk.Label(label="0:00.0", width_chars=7, xalign=1)
        self.clock.add_css_class("beat-clock")
        song.append(self.clock)
        body.append(song)

        self.help = Gtk.Label(wrap=True, xalign=0)
        self.help.add_css_class("page-sub")
        self.help.set_label(
            "Press Start, then type each word as you hear it. A word is timed the "
            "moment you type its first letter. Press Space between words and Enter "
            "at the end of each line. Enter on an empty line marks where the "
            "singing stops."
        )
        body.append(self.help)

        self.list = Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE)
        self.list.add_css_class("beat-lines")
        self.list.set_placeholder(Gtk.Label(label="Lines you type show up here"))
        self.list_scroller = Gtk.ScrolledWindow(vexpand=True, child=self.list)
        self.list_scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        body.append(self.list_scroller)

        self.hint = Gtk.Label(xalign=0, ellipsize=3, visible=bool(guide))
        self.hint.add_css_class("beat-hint")
        body.append(self.hint)
        self.entry = Gtk.Entry(placeholder_text="Type the words as they're sung…")
        self.entry.add_css_class("beat-entry")
        self.entry.connect("changed", self.on_changed)
        self.entry.connect("activate", lambda *_: self.finish_line())
        keys = Gtk.EventControllerKey(propagation_phase=Gtk.PropagationPhase.CAPTURE)
        keys.connect("key-pressed", self.on_key)
        self.entry.add_controller(keys)
        body.append(self.entry)

        bottom = Gtk.Box(spacing=8)
        self.start_button = Gtk.Button(label="Start")
        self.start_button.add_css_class("pill")
        self.start_button.connect("clicked", lambda *_: self.start_over())
        bottom.append(self.start_button)
        undo = Gtk.Button(label="Undo line", tooltip_text="Remove the last line and go "
                          "back so you can type it again (Ctrl+Z)")
        undo.add_css_class("pill")
        undo.connect("clicked", lambda *_: self.undo_line())
        bottom.append(undo)
        bottom.append(Gtk.Box(hexpand=True))
        bottom.append(Gtk.Label(label="Typing delay"))
        delay = Gtk.Box(valign=Gtk.Align.CENTER)
        delay.add_css_class("linked")
        delay.set_tooltip_text(
            "How late you usually type behind the singer, in seconds. "
            "Hum moves every word this much earlier."
        )
        less = Gtk.Button(icon_name="hum-minus-symbolic", tooltip_text="Less delay")
        less.connect("clicked", lambda *_: self.change_delay(-0.05))
        self.delay_label = Gtk.Label(width_chars=6)
        self.delay_label.add_css_class("beat-delay")
        more = Gtk.Button(icon_name="hum-plus-symbolic", tooltip_text="More delay")
        more.connect("clicked", lambda *_: self.change_delay(0.05))
        for widget in (less, self.delay_label, more):
            delay.append(widget)
        bottom.append(delay)
        self.change_delay(0)
        body.append(bottom)

        view.set_content(body)
        self.set_child(view)

        shortcuts = Gtk.ShortcutController(propagation_phase=Gtk.PropagationPhase.CAPTURE)
        for trigger, action in (
            ("<Control>p", self.toggle_play),
            ("<Alt>Left", lambda: self.rewind(5)),
            ("<Control>z", self.undo_line),
            ("<Control>s", self.save),
        ):
            shortcuts.add_shortcut(Gtk.Shortcut.new(
                Gtk.ShortcutTrigger.parse_string(trigger),
                Gtk.CallbackAction.new(lambda *_a, action=action: action() or True),
            ))
        self.add_controller(shortcuts)

        self.set_can_close(False)  # so closing asks first if there's unsaved typing
        self.connect("close-attempt", self.on_close_attempt)
        self.connect("closed", lambda *_: self.closed(self.saved))
        self.timer = GLib.timeout_add(50, self.on_timer)
        self.show_hint()
        GLib.idle_add(lambda: self.entry.grab_focus() and False)

    # ------------------------------------------------------------ timing

    def now(self):
        return max(0.0, self.player.position() - self.delay)

    def change_delay(self, step):
        self.delay = round(min(max(self.delay + step, 0), 1.5), 2)
        self.delay_label.set_label(f"{self.delay:.2f} s")
        if step:
            self.window.library.set_setting("beat_delay", str(self.delay))

    def on_key(self, _controller, keyval, _keycode, state):
        if state & (Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.ALT_MASK):
            return False
        char = chr(Gdk.keyval_to_unicode(keyval) or 0)
        if char.isspace() or char == "\0":
            return False
        text = self.entry.get_text()
        cursor = self.entry.get_position()
        starts_word = not text[:cursor].strip() or text[:cursor][-1:].isspace()
        if starts_word and cursor >= len(text.rstrip()) and self.word_start is None:
            self.word_start = self.now()
        return False

    def on_changed(self, entry):
        if self.lost_song:
            return
        words = entry.get_text().split()
        if len(words) < len(self.times):
            del self.times[len(words):]
        while len(self.times) < len(words):
            # Pasted or typed: a new word takes the time of its first key.
            at = self.word_start if self.word_start is not None else self.now()
            if self.times:
                at = max(at, self.times[-1])
            self.times.append(at)
            self.word_start = None
        if self.player.is_playing() and words:
            self.start_button.set_label("Start over")

    def finish_line(self):
        if self.lost_song:
            return
        words = self.entry.get_text().split()
        if not words:
            if self.lines and self.lines[-1]["end"] is None:
                self.lines[-1]["end"] = self.now()
                self.refresh_list()
            return
        times = list(self.times)
        start = times[0]
        # Typing after rewinding replaces the lines from that point on.
        self.lines = [line for line in self.lines if line["start"] < start]
        if self.lines and (self.lines[-1]["end"] is None or self.lines[-1]["end"] > start):
            self.lines[-1]["end"] = start
        self.lines.append({
            "start": start, "end": None,
            "words": [{"start": t, "text": w + (" " if i + 1 < len(words) else "")}
                      for i, (t, w) in enumerate(zip(times, words))],
        })
        self.times = []
        self.word_start = None
        self.entry.set_text("")
        self.refresh_list()

    def refresh_list(self):
        self.list.remove_all()
        for line in self.lines:
            row = Gtk.Box(spacing=12)
            stamp = Gtk.Label(label=hum_lyrics.stamp(line["start"]), xalign=0)
            stamp.add_css_class("beat-stamp")
            row.append(stamp)
            row.append(Gtk.Label(label=line_text(line), xalign=0, wrap=True, hexpand=True))
            self.list.append(row)
        self.save_button.set_sensitive(bool(self.lines))
        self.show_hint()
        GLib.idle_add(self.scroll_to_end)

    def scroll_to_end(self):
        adjustment = self.list_scroller.get_vadjustment()
        adjustment.set_value(adjustment.get_upper())

    def show_hint(self):
        if not self.guide:
            return
        index = len(self.lines)
        self.hint.set_label(
            f"Next: {self.guide[index]}" if index < len(self.guide) else "That's every line"
        )

    # ------------------------------------------------------------ control

    def song_is_ours(self):
        current = self.window.current
        return current is not None and current["id"] == self.track["id"]

    def on_timer(self):
        if not self.song_is_ours():
            if not self.lost_song:
                self.lost_song = True
                self.entry.set_sensitive(False)
                self.help.set_label(
                    f"The song changed. Save what you've typed for "
                    f"“{self.track['title']}”, or play it again to keep going."
                )
            return GLib.SOURCE_CONTINUE
        if self.lost_song and not self.window.loading:
            self.lost_song = False
            self.entry.set_sensitive(True)
        position = self.player.position()
        self.clock.set_label(f"{int(position // 60)}:{position % 60:04.1f}")
        self.play_button.set_icon_name(
            "hum-pause-symbolic" if self.player.is_playing() else "hum-play-symbolic"
        )
        return GLib.SOURCE_CONTINUE

    def toggle_play(self):
        if not self.song_is_ours():
            return
        if self.player.is_playing():
            self.player.pause()
        elif self.player.position() > 0:
            self.player.resume()
        else:
            self.window.toggle_play()

    def rewind(self, seconds):
        if self.song_is_ours():
            self.player.seek(max(0, self.player.position() - seconds))

    def start_over(self):
        if not self.song_is_ours():
            return
        self.lines, self.times, self.word_start = [], [], None
        self.entry.set_text("")
        self.refresh_list()
        self.player.seek(0)
        if not self.player.is_playing():
            self.toggle_play()
        self.start_button.set_label("Start over")
        self.entry.grab_focus_without_selecting()

    def undo_line(self):
        if not self.lines:
            return
        line = self.lines.pop()
        self.times, self.word_start = [], None
        self.entry.set_text("")
        self.refresh_list()
        if self.song_is_ours():
            self.player.seek(max(0, line["start"] - 2))
        self.entry.grab_focus_without_selecting()

    def save(self):
        if self.entry.get_text().strip():
            self.finish_line()
        if not self.lines:
            return
        hum_lyrics.save_mine(self.track, self.lines)
        self.saved = True
        self.force_close()

    def on_close_attempt(self, _dialog):
        if not self.lines and not self.entry.get_text().strip():
            self.force_close()
            return
        dialog = Adw.AlertDialog(
            heading="Save your timing?",
            body="You've typed lyrics for this song that aren't saved yet.",
        )
        dialog.add_response("cancel", "Keep typing")
        dialog.add_response("discard", "Discard")
        dialog.add_response("save", "Save")
        dialog.set_response_appearance("discard", Adw.ResponseAppearance.DESTRUCTIVE)
        dialog.set_response_appearance("save", Adw.ResponseAppearance.SUGGESTED)
        dialog.set_default_response("save")

        def answered(_dialog, response):
            if response == "save":
                self.save()
            elif response == "discard":
                self.force_close()

        dialog.connect("response", answered)
        dialog.present(self)

    def force_close(self):
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = None
        self.set_can_close(True)
        self.close()
