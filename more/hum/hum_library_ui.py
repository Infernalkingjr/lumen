"""The window's library features: order, folders, choosing songs, taste, private
session, credits, vibe playlists and files for friends.

A mixin for HumWindow, so hum.py only calls into it. `ui` is hum.py itself, whose
rows, buttons and dialogs everything here is made of.
"""
import json
import time
import types

from gi.repository import Adw, Gdk, Gio, GLib, GObject, Gtk

import hum_core
import hum_credits
import hum_library
import hum_share
import hum_vibe
import hum_video
from hum_core import HumError

ui = None
EDGE = 60  # dragging this close to the edge scrolls the list
REORDER = ("queue", "playlist")
PICKABLE = ("search", "yours", "liked", "playlist", "history", "queue", "downloads")


def songs(count):
    return f"{count} song" + ("" if count == 1 else "s")


def use(module):
    global ui
    ui = module


class LibraryFeatures:
    def setup_library_features(self):
        """Called once by the window, when its pages are there."""
        self.dragging = None  # (list name, row) while a song is being dragged
        self.drop_row = None
        self.drag_scroll = None
        for name in REORDER:
            self.allow_reorder(name)
        for name in PICKABLE:
            self.allow_picking(name)
        self.stack.connect("notify::visible-child", lambda *_: self.end_picking())
        self.playlist_list.connect("row-activated", self.on_folder_activated)
        GLib.timeout_add_seconds(60, self.check_daylist)
        self.looping_video.turn(self.setting_on("looping_video"))

    def ask_name(self, heading, action, then, text="", hint=""):
        """A small question for one name. then(name) runs if there is one."""
        entry = Gtk.Entry(text=text, placeholder_text=hint, activates_default=True)
        dialog = Adw.AlertDialog(heading=heading, extra_child=entry)
        dialog.add_response("cancel", "Cancel")
        dialog.add_response("go", action)
        dialog.set_response_appearance("go", Adw.ResponseAppearance.SUGGESTED)
        dialog.set_default_response("go")
        dialog.set_close_response("cancel")

        def answered(_dialog, response):
            name = entry.get_text().strip()
            if response == "go" and name:
                then(name)

        dialog.connect("response", answered)
        dialog.present(self)
        self.last_dialog = dialog

    # ------------------------------------------------- things in menus

    def show_new_menu(self, button):
        self.menu(button, [
            ("New folder…", lambda: self.ask_name(
                "New folder", "Create", lambda name: self.new_folder(name))),
            ("Playlist from a vibe…", self.ask_vibe),
            ("Make a file for a Blend…", self.share_taste),
            ("Open a file from a friend…", self.choose_friend_file),
        ])

    def playlist_menu_items(self, playlist):
        return [
            ("Move to folder…", lambda: self.show_folder_menu(playlist)),
            self.taste_item("playlist", playlist["id"]),
            ("Share as a file…", lambda: self.share_playlist(playlist)),
        ]

    def track_menu_items(self, track, list_name, index):
        items = []
        if list_name in PICKABLE and index is not None and not self.picked:
            items.append(("Select songs", lambda: self.pick(list_name, index)))
        if not hum_core.is_episode(track):
            items += [
                ("Song credits", lambda: self.show_credits(track)),
                self.taste_item("song", track["id"], track),
            ]
        return items

    # ------------------------------------------------ taste and private

    def taste_item(self, kind, item, track=None):
        out = self.library.is_left_out(kind, item)

        def change():
            if track and not out:
                self.library.save_track(track)
            self.library.leave_out(kind, item, not out)
            self.taste_changed()
            self.toast("Counts in your taste again" if out else
                       "Left out of your mixes and recommendations")

        return ("Count in my taste again" if out else "Leave out of my taste", change)

    def taste_changed(self):
        """Mixes and recommendations are made again the next time Home is open."""
        try:
            made = json.loads(self.library.setting("made_for_you") or "{}")
        except ValueError:
            made = {}
        if made:
            made["key"] = None
            self.library.set_setting("made_for_you", json.dumps(made))
        self.home_stale = True
        if self.stack.get_visible_child_name() == "home":
            self.refresh_visible()

    def build_private_sign(self, side_button):
        self.private_sign = side_button(
            "hum-lock-symbolic", "Private session",
            "Private session is on: nothing you play is counted. Click to turn it off.",
        )
        self.private_sign.add_css_class("private")
        self.private_sign.set_visible(self.library.private)
        self.private_sign.connect("clicked", lambda *_: self.set_private(False))
        return self.private_sign

    def set_private(self, on):
        self.library.set_private(on)
        self.private_sign.set_visible(on)
        self.presence_sent = None
        if on:
            self.presence.update(None)
        elif self.current and self.player.position() > 0:
            self.recorded = True  # this song began in private
        self.toast("Private session is on" if on else "Private session is off")

    def behind_lyrics(self, page):
        self.looping_video = hum_video.LoopingVideo(self, page)
        return self.looping_video.widget

    # --------------------------------------------------------- daylist

    daylist_id = None

    def daylists(self):
        """The daylist as a list for Home: one, or none when there's too little to go on."""
        made = self.library.daylist()
        self.daylist_id = self.daylist_now()
        return [made] if made else []

    @staticmethod
    def daylist_now():
        now = time.localtime()
        return now.tm_yday, hum_library.day_part(now.tm_hour)

    def check_daylist(self):
        """Home left open gets the next daylist when that part of the day begins."""
        if (self.stack.get_visible_child_name() == "home" and self.daylist_id
                and self.daylist_id != self.daylist_now()):
            self.render_home(self.cached_home() or {})
        return True

    # ------------------------------------------------- vibe playlists

    def ask_vibe(self):
        known = self.library.favourites(hum_vibe.KNOWN_SONGS)
        entry = Gtk.Entry(
            placeholder_text="rainy bus ride, late 2000s", activates_default=True,
            max_length=hum_vibe.WORDS,
        )
        dialog = Adw.AlertDialog(
            heading="Playlist from a vibe",
            body="Claude picks the songs. It gets what you type here"
                 + (f" and the titles and artists of {songs(len(known))} you like, "
                    if known else ", ") + "nothing else.",
            extra_child=entry,
        )
        dialog.add_response("cancel", "Cancel")
        dialog.add_response("go", "Make it")
        dialog.set_response_appearance("go", Adw.ResponseAppearance.SUGGESTED)
        dialog.set_response_enabled("go", False)
        dialog.set_default_response("go")
        dialog.set_close_response("cancel")
        entry.connect("changed", lambda *_: dialog.set_response_enabled(
            "go", bool(entry.get_text().strip())))
        dialog.connect("response", lambda _d, answer: answer == "go"
                       and self.make_vibe(" ".join(entry.get_text().split()), known))
        dialog.present(self)
        self.last_dialog = dialog

    def make_vibe(self, words, known):
        mine = self.library.favourites(5000)
        asking = hum_vibe.Asking()
        self.open_collection(
            {"id": "vibe", "title": "Picking songs…", "subtitle": "About half a minute"},
            lambda: hum_vibe.playlist(asking, words, known, mine),
        )
        self.collection_dialog.connect("closed", lambda *_: asking.stop())

    # --------------------------------------------------------- friends

    def share_playlist(self, playlist):
        count = len(self.library.playlist_ids(playlist["id"]))
        if not count:
            self.toast("This playlist is empty")
        elif count > hum_share.MAX_SONGS:
            self.toast(f"Only playlists up to {hum_share.MAX_SONGS} songs can be shared")
        else:
            self.preview_file(
                "Share this playlist",
                "This is everything in the file. Send it to a friend, and open theirs when "
                "they send it back: changes from both of you are put together. A song you "
                "remove stays in the file as removed, so it goes for your friend too.",
                hum_share.write_playlist(self.library.shared_state(playlist["id"])),
                hum_share.file_name(playlist["name"], "playlist"),
            )

    def share_taste(self):
        tracks = self.library.favourites(hum_share.TASTE_SONGS)
        if not tracks:
            self.toast("Play or like some songs first")
            return

        def named(name):
            self.library.set_setting("share_name", hum_share.clean(name, hum_share.MAX_NAME))
            self.preview_file(
                "Your file for a Blend",
                f"Your name as you typed it and {songs(len(tracks))} you play or like most. "
                "No dates, no play counts. This is everything in it.",
                hum_share.write_taste(name, tracks), hum_share.file_name(name, "taste"),
            )

        self.ask_name("What should your friend see as your name?", "Next", named,
                      self.library.setting("share_name", ""), "Name")

    def preview_file(self, heading, about, text, name):
        """Shows a whole file before it's saved anywhere."""
        dialog = Adw.Dialog(title=heading, content_width=640, content_height=560)
        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        for side in ("start", "end", "bottom"):
            getattr(body, f"set_margin_{side}")(24)
        body.append(ui.page_title(heading))
        body.append(Gtk.Label(label=about, xalign=0, wrap=True))
        view = Gtk.TextView(editable=False, cursor_visible=False, monospace=True)
        view.add_css_class("file-text")
        view.get_buffer().set_text(text)
        body.append(Gtk.ScrolledWindow(child=view, vexpand=True))
        save = ui.pill_button("hum-download-symbolic", "Save file", main=True)
        save.set_halign(Gtk.Align.END)
        body.append(save)

        def chosen(picker, result):
            try:
                path = picker.save_finish(result).get_path()
            except GLib.Error:
                return  # cancelled
            if self.save_friend_file(path, text):
                dialog.close()

        save.connect("clicked", lambda *_: Gtk.FileDialog(
            title=heading, initial_name=name).save(self, None, chosen))
        frame = Adw.ToolbarView(content=body)
        frame.add_top_bar(Adw.HeaderBar(show_title=False))
        dialog.set_child(frame)
        dialog.present(self)
        self.last_dialog = dialog

    def save_friend_file(self, path, text):
        if not path:
            self.toast("Hum can only save files on this computer")
            return False
        try:
            hum_share.save_file(path, text)
        except HumError as error:
            self.toast(str(error))
            return False
        self.toast("File saved")
        return True

    def choose_friend_file(self):
        def chosen(picker, result):
            try:
                path = picker.open_finish(result).get_path()
            except GLib.Error:
                return  # cancelled
            if path:
                self.open_friend_file(path)
            else:
                self.toast("Hum can only open files on this computer")

        kind = Gtk.FileFilter(name="Files from hum")
        kind.add_pattern("*.json")
        filters = Gio.ListStore.new(Gtk.FileFilter)
        filters.append(kind)
        Gtk.FileDialog(title="File from a friend", filters=filters).open(self, None, chosen)

    def open_friend_file(self, path):
        try:
            found = hum_share.read_file(path)
        except HumError as error:
            self.toast(str(error))
            return
        if found["kind"] == "taste":
            self.open_blend(found)
        else:
            self.open_shared(found)

    def open_blend(self, friend):
        mine = self.library.favourites(hum_share.MAX_TASTE)
        info, chosen = hum_share.blend(mine, friend["songs"], friend["name"])

        def load():
            theirs = [s for s in chosen if "id" not in s]
            real = iter(hum_share.look_up(theirs))
            return info, [s if "id" in s else next(real) for s in chosen]

        if chosen:
            self.open_collection(info, load)
        else:
            self.toast("There are no songs in that file")

    def open_shared(self, theirs):
        """Shows what a friend's playlist file would change, then does it."""
        playlist = self.library.shared_playlist(theirs["id"])
        if playlist is None:
            mine = {**theirs, "songs": {}, "name_edit": 0}
        else:
            mine = self.library.shared_state(playlist)
        try:
            state = hum_share.merge(mine, theirs)
        except HumError as error:
            self.toast(str(error))
            return
        new = hum_share.differences(mine, state)
        if playlist is not None and not any(new.values()):
            self.library.save_shared_state(playlist, state)
            self.toast(f"{state['name']} is up to date")
            return
        lines = [f"+  {s['title']}  ·  {s['artist']}" for s in new["added"]]
        lines += [f"−  {s['title']}  ·  {s['artist']}" for s in new["removed"]]
        if len(lines) > 200:
            lines[200:] = [f"and {len(lines) - 200} more"]
        parts = [f"{songs(len(new['added']))} added"] if new["added"] else []
        if new["removed"]:
            parts.append(f"{songs(len(new['removed']))} removed")
        if new["moved"]:
            parts.append("a new order")
        if new["name"] and playlist is not None:
            parts.append(f"a new name, {new['name']}")
        about = ", ".join(parts) or "No songs in it"
        dialog = Adw.AlertDialog(
            heading=f"Add {state['name']}?" if playlist is None
            else f"Update {mine['name']}?",
            body=about[:1].upper() + about[1:],
        )
        if lines:
            listed = Gtk.Label(label="\n".join(lines), xalign=0, wrap=True)
            dialog.set_extra_child(Gtk.ScrolledWindow(
                child=listed, propagate_natural_height=True, max_content_height=260,
                hscrollbar_policy=Gtk.PolicyType.NEVER,
            ))
        dialog.add_response("cancel", "Cancel")
        dialog.add_response("go", "Add" if playlist is None else "Update")
        dialog.set_response_appearance("go", Adw.ResponseAppearance.SUGGESTED)
        dialog.set_default_response("go")
        dialog.set_close_response("cancel")
        dialog.connect("response", lambda _d, answer: answer == "go"
                       and self.take_shared(theirs, new["added"]))
        dialog.present(self)
        self.last_dialog = dialog

    def take_shared(self, theirs, added):
        tracks = self.library.saved_copies(added)
        missing = [s for s in added if hum_share.key_of(s) not in tracks]

        def done(found):
            tracks.update(zip(map(hum_share.key_of, missing), found))
            # Merged only now, as the playlist may have changed during the lookup.
            playlist = self.library.shared_playlist(theirs["id"])
            mine = (self.library.shared_state(playlist) if playlist is not None
                    else {**theirs, "songs": {}, "name_edit": 0})
            try:
                state = hum_share.merge(mine, theirs)
            except HumError as error:
                self.toast(str(error))
                return
            playlist = self.library.apply_shared(playlist, state, tracks)
            if self.setting_on("auto_download"):
                self.downloader.add(self.library.playlist_tracks(playlist))
            self.selected_playlist = {"id": playlist, "name": state["name"]}
            self.toast(f"{state['name']} is up to date")
            if self.stack.get_visible_child_name() == "playlists":
                self.refresh_playlists()

        if missing:
            self.toast(f"Looking up {songs(len(missing))}…")
            ui.run_in_background(lambda: hum_share.look_up(missing), done, self.toast)
        else:
            done([])

    # --------------------------------------------------------- credits

    def show_credits(self, track):
        dialog = Adw.Dialog(title="Song credits", content_width=460, content_height=560)
        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        for side in ("start", "end", "bottom"):
            getattr(body, f"set_margin_{side}")(24)
        title = ui.page_title(track["title"])
        title.set_wrap(True)
        title.set_ellipsize(0)
        body.append(title)
        body.append(ui.sub_label(track["artist"]))
        status = Gtk.Box(spacing=8)
        status.set_margin_top(16)
        status.append(Adw.Spinner())
        status.append(ui.sub_label("Looking it up…"))
        body.append(status)

        def show(found):
            body.remove(status)
            for heading, people in found["groups"]:
                body.append(self.section_label(heading))
                for name, did in people:
                    line = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
                    line.set_margin_bottom(8)
                    line.append(Gtk.Label(label=name, xalign=0, wrap=True))
                    what = ui.sub_label(did)
                    what.set_ellipsize(0)
                    what.set_wrap(True)
                    line.append(what)
                    body.append(line)
            text = "MusicBrainz has no credits for this song."
            if found["groups"]:
                text = (f"From MusicBrainz, for {found['title']} by {found['artist']}. "
                        "It may not list everyone.")
            note = ui.sub_label(text)
            note.set_ellipsize(0)
            note.set_wrap(True)
            note.set_margin_top(16)
            body.append(note)

        def done(found):
            if found["groups"]:
                self.library.save_credits(track["id"], found)
            show(found)

        def failed(message):
            status.remove(status.get_first_child())
            status.get_first_child().set_label(message)

        saved = self.library.saved_credits(track["id"])
        if saved:
            show(saved)
        else:
            ui.run_in_background(lambda: hum_credits.credits(track), done, failed)
        scroller = Gtk.ScrolledWindow(child=body, vexpand=True)
        scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        view = Adw.ToolbarView(content=scroller)
        view.add_top_bar(Adw.HeaderBar(show_title=False))
        dialog.set_child(view)
        dialog.present(self)
        self.last_dialog = dialog

    # ---------------------------------------------------------- folders

    def in_folders(self, playlists):
        """Yields the playlists in the order they're listed: each folder's own, then
        the rest. Adds the folders' rows to the list on the way."""
        inside = self.library.folder_of()
        for playlist in playlists:
            playlist["folder"] = inside.get(playlist["id"])
        for folder in self.library.folders():
            own = [p for p in playlists if p["folder"] == folder["id"]]
            self.playlist_list.append(self.folder_row(folder, len(own)))
            if not folder["closed"]:
                yield from own
        yield from (p for p in playlists if p["folder"] is None)

    def folder_row(self, folder, count):
        content = Gtk.Box(spacing=8)
        content.append(Gtk.Image(
            icon_name="pan-end-symbolic" if folder["closed"] else "pan-down-symbolic"
        ))
        content.append(Gtk.Image(icon_name="hum-folder-symbolic"))
        title = Gtk.Label(label=folder["name"], xalign=0, ellipsize=3, hexpand=True)
        title.add_css_class("heading")
        content.append(title)
        content.append(ui.sub_label(str(count)))
        more = ui.icon_button(
            "hum-more-symbolic", "Rename or delete the folder", "flat", "circular"
        )
        more.connect("clicked", lambda button: self.menu(button, [
            ("Rename folder…", lambda: self.ask_name(
                "Rename folder", "Rename", lambda name: (
                    self.library.rename_folder(folder["id"], name), self.refresh_playlists(),
                ), folder["name"])),
            ("Delete folder, keep playlists", lambda: (
                self.library.delete_folder(folder["id"]), self.refresh_playlists())),
        ]))
        content.append(more)
        row = Gtk.ListBoxRow(child=content, selectable=False)
        row.add_css_class("folder")
        row.folder = folder
        return row

    def on_folder_activated(self, _list, row):
        folder = getattr(row, "folder", None)
        if folder:
            self.library.close_folder(folder["id"], not folder["closed"])
            place = row.get_index()
            self.refresh_playlists()
            self.playlist_list.get_row_at_index(place).grab_focus()

    def show_folder_menu(self, playlist):
        def put(folder_id):
            self.library.put_in_folder(playlist["id"], folder_id)
            self.refresh_playlists()

        now = self.library.folder_of().get(playlist["id"])
        items = [
            (folder["name"], (lambda i=folder["id"]: put(i)) if folder["id"] != now else None)
            for folder in self.library.folders()
        ]
        if now is not None:
            items.append(("Not in a folder", lambda: put(None)))
        items.append(("New folder…", lambda: self.ask_name(
            "New folder", "Create", lambda name: self.new_folder(name, playlist["id"]))))
        self.menu(self.playlist_menu, items)

    def new_folder(self, name, playlist_id=None):
        folder = self.library.create_folder(name)
        if playlist_id is not None:
            self.library.put_in_folder(playlist_id, folder)
        self.refresh_playlists()

    # ----------------------------------------------- choosing many songs

    picked = None  # {"name", "places", "last", "ids"} while songs are being chosen

    def build_pick_bar(self):
        bar = Gtk.Box(spacing=4, visible=False)
        bar.add_css_class("pick-bar")
        self.pick_label = Gtk.Label(xalign=0, hexpand=True, ellipsize=3)
        self.pick_label.add_css_class("now-title")
        bar.append(self.pick_label)
        everything = Gtk.Button(label="Select all")
        everything.add_css_class("flat")
        everything.connect("clicked", lambda *_: self.pick_all(self.picked["name"]))
        bar.append(everything)
        self.pick_buttons = {}
        for key, icon, tip, action in (
            ("add", "hum-plus-symbolic", "Add to a playlist", self.add_picked),
            ("queue", "hum-queue-symbolic", "Add to the queue", self.queue_picked),
            ("like", "hum-heart-symbolic", "Like, or remove the like if all have one",
             self.like_picked),
            ("download", "hum-download-symbolic", "Download", self.download_picked),
            ("remove", "hum-trash-symbolic", "Remove from this list (Delete)",
             self.remove_picked),
            ("done", "hum-cross-symbolic", "Stop selecting (Esc)", self.end_picking),
        ):
            button = ui.icon_button(icon, tip, "flat", "circular")
            button.connect("clicked", lambda _b, action=action: action())
            bar.append(button)
            self.pick_buttons[key] = button
        self.pick_bar = bar
        return bar

    def allow_picking(self, name):
        box = self.lists[name]["box"]
        click = Gtk.GestureClick(propagation_phase=Gtk.PropagationPhase.CAPTURE)
        click.connect("pressed", self.on_pick_click, name)
        box.add_controller(click)
        keys = Gtk.EventControllerKey(propagation_phase=Gtk.PropagationPhase.CAPTURE)
        keys.connect("key-pressed", self.on_pick_key, name)
        box.add_controller(keys)

    def on_pick_click(self, click, _count, _x, y, name):
        state = click.get_current_event_state()
        row = self.lists[name]["box"].get_row_at_y(int(y))
        if row is None or not state & (Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.SHIFT_MASK):
            return
        click.set_state(Gtk.EventSequenceState.CLAIMED)  # or the song would play
        self.pick(name, row.get_index(), bool(state & Gdk.ModifierType.SHIFT_MASK))

    def on_pick_key(self, _keys, key, _code, state, name):
        held = state & Gtk.accelerator_get_default_mod_mask()
        box = self.lists[name]["box"]
        if held == Gdk.ModifierType.CONTROL_MASK and key in (Gdk.KEY_a, Gdk.KEY_A):
            self.pick_all(name)
            return True
        if not self.picked or self.picked["name"] != name or held:
            return False
        if key == Gdk.KEY_Escape:
            self.end_picking()
        elif key == Gdk.KEY_Delete and self.pick_buttons["remove"].get_visible():
            self.remove_picked()
        elif key == Gdk.KEY_space and self.get_focus() is box.get_focus_child():
            self.pick(name, box.get_focus_child().get_index())
        else:
            return False
        return True

    def pick_row(self, name, row):
        """For a plain click on a song: True if it was only selected, not played."""
        if not self.picked or self.picked["name"] != name:
            return False
        self.pick(name, row.get_index())
        return True

    def matching(self, name, places):
        """The places that the box above the list isn't hiding."""
        matches = getattr(self.lists[name]["box"], "matches", None)
        tracks = self.lists[name]["tracks"]
        return {
            i for i in places
            if not matches or matches(types.SimpleNamespace(track=tracks[i]))
        }

    def pick(self, name, place, up_to_here=False):
        """Selects a song or takes it out again. up_to_here selects from the last one."""
        if self.picked and self.picked["name"] != name:
            self.end_picking()
        if not self.picked:
            self.picked = {
                "name": name, "places": set(), "last": place,
                "ids": [t["id"] for t in self.lists[name]["tracks"]],
            }
        picked = self.picked
        if up_to_here:
            first, last = sorted((picked["last"], place))
            picked["places"] |= self.matching(name, range(first, last + 1))
        else:
            picked["places"] ^= {place}
        picked["last"] = place
        self.show_picking()

    def pick_all(self, name):
        tracks = self.lists[name]["tracks"]
        if not tracks:
            return
        if self.picked and self.picked["name"] != name:
            self.end_picking()
        self.picked = {
            "name": name, "places": self.matching(name, range(len(tracks))), "last": 0,
            "ids": [t["id"] for t in tracks],
        }
        self.show_picking()

    def end_picking(self):
        if self.picked:
            name, self.picked = self.picked["name"], None
            for row in ui.children_of(self.lists[name]["box"]):
                row.remove_css_class("picked")
        self.pick_bar.set_visible(False)

    def show_picking(self):
        name, places = self.picked["name"], self.picked["places"]
        if not places:
            self.end_picking()
            return
        for index, row in enumerate(ui.children_of(self.lists[name]["box"])):
            self.show_picked(name, row, index)
        self.pick_label.set_label(f"{songs(len(places))} selected")
        for key, hidden in (("remove", ("search", "yours", "history")),
                            ("like", ("liked",)), ("queue", ("queue",))):
            self.pick_buttons[key].set_visible(name not in hidden)
        self.pick_bar.set_visible(True)

    def show_picked(self, name, row, index):
        if self.picked and self.picked["name"] == name and index in self.picked["places"]:
            row.add_css_class("picked")
        else:
            row.remove_css_class("picked")

    def keep_picked(self, entry):
        """After a list was filled again: the selection only holds for the same songs."""
        if (self.picked and self.lists[self.picked["name"]] is entry
                and self.picked["ids"] != [t["id"] for t in entry["tracks"]]):
            self.end_picking()

    def picked_songs(self):
        tracks = self.lists[self.picked["name"]]["tracks"]
        return [tracks[i] for i in sorted(self.picked["places"])]

    def add_picked(self):
        self.show_add_popover(self.pick_buttons["add"], self.picked_songs())

    def queue_picked(self):
        tracks = self.picked_songs()
        self.end_picking()
        if self.current is None:
            self.play_list(tracks, 0)
            return
        self.queue += [dict(t) for t in tracks]
        self.toast(f"Added {songs(len(tracks))} to the queue")
        self.after_queue_change()

    def like_picked(self):
        tracks, liked = self.picked_songs(), self.library.liked_ids()
        like = not all(t["id"] in liked for t in tracks)
        self.library.like_many(tracks, like)
        self.end_picking()
        self.show_hearts()
        self.toast(f"Liked {songs(len(tracks))}" if like
                   else f"{songs(len(tracks))} not liked any more")

    def show_hearts(self):
        """Makes every heart agree with the library after many changed."""
        liked = self.library.liked_ids()
        self.syncing_likes = True
        for entry in self.lists.values():
            for child in ui.children_of(entry["box"]):
                if hasattr(child, "like_button"):
                    child.like_button.set_active(child.track["id"] in liked)
        if self.current:
            self.now_like.set_active(self.current["id"] in liked)
        self.syncing_likes = False

    def download_picked(self):
        tracks = self.picked_songs()
        self.end_picking()
        self.download_many(tracks)

    def remove_picked(self):
        name, tracks = self.picked["name"], self.picked_songs()
        ids = [t["id"] for t in tracks]
        if name == "queue":
            gone = self.picked["places"] - {self.queue_index}  # not what's playing
            self.end_picking()
            before = sum(i < self.queue_index for i in gone)
            self.queue = [t for i, t in enumerate(self.queue) if i not in gone]
            self.queue_index -= before
            self.after_queue_change()
            return
        playlist = self.lists["playlist"]["playlist"]

        def remove():
            if name == "playlist":
                self.library.remove_many(playlist, ids)
            elif name == "liked":
                self.library.like_many(tracks, False)
                self.show_hearts()
            else:
                with self.library.batch():
                    for track_id in ids:
                        self.library.forget_download(track_id)
                self.on_downloads_changed()
            self.end_picking()
            self.refresh_visible()

        where = {"playlist": "this playlist", "liked": "your liked songs"}.get(name)
        self.confirm(
            f"Remove {songs(len(ids))} from {where}?" if where
            else f"Delete {songs(len(ids))} from your downloads?",
            "You can add them again later." if where
            else "They stream again until you download them again.",
            "Remove" if where else "Delete", remove,
        )

    # -------------------------------------------------- adding to a list

    def add_songs(self, playlist, tracks):
        """Adds songs to a playlist, and asks first if it has them already."""
        same, copies = self.library.already_in(playlist["id"], tracks)
        name, there = playlist["name"], {t["id"] for t in same}

        def add(chosen):
            new = self.library.add_many(playlist["id"], chosen)
            if new and self.setting_on("auto_download"):
                self.downloader.add(new)
            if len(tracks) == 1:
                self.toast(f"Added to {name}" if new else f"Already in {name}")
            else:
                left = len(tracks) - len(new)
                self.toast(f"Added {songs(len(new))} to {name}"
                           + (f". {left} already there" if left else ""))
            self.end_picking()
            if self.stack.get_visible_child_name() == "playlists":
                GLib.idle_add(self.refresh_playlists)

        if not copies:
            add(tracks)
            return
        fresh = [t for t in tracks if t["id"] not in there and t not in copies]
        if len(tracks) == 1:
            body = f"{tracks[0]['title']} by {tracks[0]['artist']} is in {name} already."
        else:
            body = f"{len(same) + len(copies)} of these {len(tracks)} songs are in {name} already."
        dialog = Adw.AlertDialog(heading="Add it again?" if len(tracks) == 1
                                 else "Add them again?", body=body)
        dialog.add_response("cancel", "Cancel")
        if fresh:
            dialog.add_response("fresh", "Add only the new ones")
        dialog.add_response("all", "Add again" if len(tracks) == 1 else "Add all")
        dialog.set_close_response("cancel")
        dialog.set_default_response("fresh" if fresh else "cancel")
        dialog.connect("response", lambda _d, answer: answer in ("fresh", "all") and add(
            fresh if answer == "fresh" else tracks))
        dialog.present(self)
        self.last_dialog = dialog

    # ------------------------------------------------------- long lists

    def list_of(self, box):
        return next((n for n, entry in self.lists.items() if entry["box"] is box), None)

    def grow(self, name):
        """Adds rows in small steps until there are enough for where you've scrolled
        to, or all of them while the list is being filtered."""
        entry, filling = self.lists[name], self.lists[name]["filling"]
        box, count = entry["box"], len(entry["tracks"])
        scroller = None if entry["tiles"] else box.get_ancestor(Gtk.ScrolledWindow)
        place = scroller.get_vadjustment() if scroller else None
        if place and entry.get("watching") is not place:
            entry["watching"] = place
            place.connect("value-changed", lambda *_: (
                self.lists.get(name) is entry and entry["built"] < len(entry["tracks"])
                and self.grow(name)
            ))
        first = box.get_first_child()
        height = max(first.measure(Gtk.Orientation.VERTICAL, -1)[1], 30) if first else 50
        whole = entry.get("filtered") or not place or entry["built"] >= count
        # As tall as the whole list, so the scrollbar is right from the start.
        box.set_size_request(-1, -1 if whole else height * count)
        if entry["built"] >= count or entry.get("growing") is filling:
            return
        entry["growing"] = filling

        def step():
            enough = count
            if place and not entry.get("filtered"):
                enough = (place.get_value() + 3 * max(place.get_page_size(), 600)) / height
            start = entry["built"]
            if entry["filling"] is not filling:
                return False
            if start >= min(enough, count) or not self.on_screen(name):
                entry["growing"] = None
                if start >= count:
                    box.set_size_request(-1, -1)
                return False
            self.add_rows(name, entry, start, start + ui.ROWS_AT_ONCE)
            entry["built"] = min(start + ui.ROWS_AT_ONCE, count)
            return True

        GLib.idle_add(step)

    def grow_for_filter(self, box, filtered):
        name = self.list_of(box)
        if name:
            self.lists[name]["filtered"] = filtered
            if self.picked and self.picked["name"] == name:
                self.picked["places"] = self.matching(name, self.picked["places"])
                self.show_picking()
            if self.lists[name]["tracks"]:
                self.grow(name)

    def refresh_rows(self, name, tracks):
        """Keeps the rows of a list that has the same songs as before, and only brings
        them up to date. Returns False if it has to be built again."""
        entry = self.lists[name]
        rows = list(ui.children_of(entry["box"]))
        if (name not in ("liked", "playlist", "downloads") or len(rows) != entry.get("built")
                or [t["id"] for t in entry["tracks"]] != [t["id"] for t in tracks]):
            return False
        entry["tracks"] = tracks
        liked = self.library.liked_ids()
        self.syncing_likes = True
        for place, (row, track) in enumerate(zip(rows, tracks)):
            # The video a song plays from isn't shown, so it alone is no reason.
            if {**row.track, "video_id": None} != {**track, "video_id": None}:
                entry["box"].remove(row)
                row = self.track_row(track, entry["playlist"], name)
                entry["box"].insert(row, place)
            else:
                row.like_button.set_active(track["id"] in liked)
                self.show_download_state(row)
            self.mark_child(row)
        self.syncing_likes = False
        self.grow(name)
        self.show_filled(entry)
        return True

    # ------------------------------------------------------------ order

    def allow_reorder(self, name):
        """Songs in this list can be dragged, or moved with Alt and the arrows."""
        box = self.lists[name]["box"]
        source = Gtk.DragSource(actions=Gdk.DragAction.MOVE)
        source.connect("prepare", self.on_drag_prepare, name)
        source.connect("drag-begin", self.on_drag_begin)
        source.connect("drag-end", lambda *_: self.end_drag())
        box.add_controller(source)
        target = Gtk.DropTarget.new(GObject.TYPE_STRING, Gdk.DragAction.MOVE)
        target.connect("motion", self.on_drag_motion, name)
        target.connect("leave", lambda *_: self.show_drop(None))
        target.connect("drop", self.on_drop, name)
        box.add_controller(target)
        keys = Gtk.EventControllerKey(propagation_phase=Gtk.PropagationPhase.CAPTURE)
        keys.connect("key-pressed", self.on_order_key, name)
        box.add_controller(keys)

    def on_drag_prepare(self, source, _x, y, name):
        row = self.lists[name]["box"].get_row_at_y(int(y))
        if row is None:
            return None
        self.dragging = (name, row)
        track = row.track
        return Gdk.ContentProvider.new_for_value(f"{track['artist']} - {track['title']}")

    def on_drag_begin(self, source, _drag):
        if self.dragging:
            row = self.dragging[1]
            source.set_icon(Gtk.WidgetPaintable.new(row), 24, 24)
            row.add_css_class("dragging")

    def end_drag(self):
        if self.dragging:
            self.dragging[1].remove_css_class("dragging")
        self.dragging = None
        self.show_drop(None)
        if self.drag_scroll:
            GLib.source_remove(self.drag_scroll)
            self.drag_scroll = None

    def drop_place(self, name, y):
        """(row under the pointer, whether the pointer is on its lower half)."""
        row = self.lists[name]["box"].get_row_at_y(int(y))
        if row is None:
            return None, False
        area = row.get_allocation()
        return row, y > area.y + area.height / 2

    def show_drop(self, row, below=False):
        """Draws the line where the song will land."""
        if self.drop_row:
            self.drop_row.remove_css_class("drop-above")
            self.drop_row.remove_css_class("drop-below")
        self.drop_row = row
        if row:
            row.add_css_class("drop-below" if below else "drop-above")

    def on_drag_motion(self, _target, _x, y, name):
        if not self.dragging or self.dragging[0] != name:
            return 0
        self.show_drop(*self.drop_place(name, y))
        box = self.lists[name]["box"]
        scroller = box.get_ancestor(Gtk.ScrolledWindow)
        inside = box.translate_coordinates(scroller, 0, y)
        height = scroller.get_height()
        shown = inside[1] if inside else height / 2
        self.drag_speed = -12 if shown < EDGE else 12 if shown > height - EDGE else 0
        if self.drag_speed and not self.drag_scroll:
            place = scroller.get_vadjustment()

            def scroll():
                if not self.drag_speed or not self.dragging:
                    self.drag_scroll = None
                    return False
                place.set_value(place.get_value() + self.drag_speed)
                return True

            self.drag_scroll = GLib.timeout_add(16, scroll)
        return Gdk.DragAction.MOVE

    def on_drop(self, _target, _value, _x, y, name):
        if not self.dragging or self.dragging[0] != name:
            return False
        moving = self.dragging[1]
        row, below = self.drop_place(name, y)
        if row is None or moving.get_parent() is None:  # the list was filled again
            return False
        start, to = moving.get_index(), row.get_index() + below
        self.move_song(name, start, to - (start < to))
        return True

    def on_order_key(self, _keys, key, _code, state, name):
        held = state & Gtk.accelerator_get_default_mod_mask()
        if held != Gdk.ModifierType.ALT_MASK or key not in (Gdk.KEY_Up, Gdk.KEY_Down):
            return False
        box = self.lists[name]["box"]
        row = box.get_focus_child()
        if row is None:
            return False
        step = -1 if key == Gdk.KEY_Up else 1
        to = row.get_index() + step
        following = box.get_row_at_index(to) if to >= 0 else None
        while following and not following.get_child_visible():  # hidden by the filter
            to += step
            following = box.get_row_at_index(to) if to >= 0 else None
        if following:
            self.move_song(name, row.get_index(), to)
        return True

    def move_song(self, name, start, to):
        """Moves one song in the queue or the open playlist."""
        entry = self.lists[name]
        row, last = entry["box"].get_row_at_index(start), len(entry["tracks"]) - 1
        if row is None or start == to or not 0 <= to <= last:
            return
        self.end_picking()
        if name == "queue":
            if entry["tracks"] is not self.queue:
                self.refresh_visible()  # it changed since it was drawn
                return
            hum_library.move(self.queue, start, to)
            self.queue_index = hum_library.moved_index(self.queue_index, start, to)
            self.after_queue_change(redraw=False)
        else:
            song = row.track["id"]
            if not self.library.move_in_playlist(entry["playlist"], song, start, to):
                self.refresh_visible()
                return
            hum_library.move(entry["tracks"], start, to)
        focused = entry["box"].get_focus_child() is row
        if focused:
            self.set_focus(None)  # or the window thinks the row still has it
        entry["box"].remove(row)
        entry["box"].insert(row, to)
        if focused:
            row.grab_focus()
        if name == "playlist" and 0 in (start, to):  # the first song is its cover
            self.show_playlist_art(self.playlist_art, self.selected_playlist, entry["tracks"])
            shown = self.playlist_list.get_selected_row()
            if shown:
                self.show_playlist_art(
                    shown.get_child().get_first_child(), self.selected_playlist, entry["tracks"]
                )
