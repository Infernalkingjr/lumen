"""Podcasts for Hum: finding shows, reading their feeds, and the Podcasts page.

Shows come from Apple's public podcast directory. Episodes come straight from
each show's own feed. An episode is an ordinary Hum track with a podcast_id and
an audio_url, so the queue, playlists, likes and downloads all work on it.
"""
import email.utils
import hashlib
import json
import threading
import time
import urllib.parse
import xml.etree.ElementTree as ElementTree

from gi.repository import Adw, Gtk

import hum_core
from hum_core import HumError

ITUNES = "{http://www.itunes.com/dtds/podcast-1.0.dtd}"
FEED_LIMIT_BYTES = 40 * 1024 ** 2
PAGE_SIZE = 60  # episodes shown at a time; some shows have thousands
CHART_MAX_AGE_SECONDS = 12 * 60 * 60
NEW_MAX_AGE_SECONDS = 30 * 60
NEW_EPISODE_DAYS = 30


# -------------------------------------------------------------- directory


def _date_label(seconds):
    if not seconds:
        return ""
    moment = time.localtime(seconds)
    return f"{time.strftime('%b', moment)} {moment.tm_mday}, {moment.tm_year}"


def _episode(show, guid, title, audio_url, duration_ms, published):
    """An episode as a Hum track. The date goes where a song has its album."""
    tag = hashlib.sha1(f"{show['id']}|{guid or audio_url}".encode()).hexdigest()[:20]
    return {
        "id": f"pod:{tag}",
        "title": title or "Untitled episode",
        "artist": show["name"],
        "album": _date_label(published),
        "duration_ms": duration_ms,
        "cover_url": show.get("cover_url"),
        "audio_url": audio_url,
        "podcast_id": show["id"],
        "published": published,
    }


def _show(item):
    return {
        "id": str(item["collectionId"]),
        "name": item.get("collectionName") or "Unknown podcast",
        "author": item.get("artistName") or "",
        "feed_url": item.get("feedUrl"),
        "cover_url": hum_core.apple_art(
            item.get("artworkUrl100") or item.get("artworkUrl160")
            or item.get("artworkUrl600")
        ),
    }


def _apple(path, **params):
    query = urllib.parse.urlencode(params)
    payload = hum_core.get_json(f"https://itunes.apple.com/{path}?{query}", "Apple Podcasts")
    return payload.get("results") or []


def search_shows(query, limit=12):
    found = _apple("search", media="podcast", entity="podcast", term=query, limit=limit)
    return [_show(item) for item in found if item.get("feedUrl")]


def search_episodes(query, limit=25):
    episodes = []
    for item in _apple(
        "search", media="podcast", entity="podcastEpisode", term=query, limit=limit
    ):
        url = item.get("episodeUrl")
        if not url or not item.get("collectionId"):
            continue
        if item.get("episodeContentType") == "video":
            continue
        try:
            published = time.mktime(
                time.strptime(item.get("releaseDate", ""), "%Y-%m-%dT%H:%M:%SZ")
            ) - time.timezone
        except ValueError:
            published = 0
        episodes.append(_episode(
            _show(item), item.get("episodeGuid"), item.get("trackName"), url,
            item.get("trackTimeMillis") or 0, published,
        ))
    return episodes


def popular_shows(limit=24):
    """Apple's chart of the most popular podcasts right now."""
    payload = hum_core.get_json(
        f"https://itunes.apple.com/us/rss/toppodcasts/limit={limit}/json", "Apple Podcasts"
    )
    shows = []
    for entry in payload.get("feed", {}).get("entry") or []:
        try:
            shows.append({
                "id": entry["id"]["attributes"]["im:id"],
                "name": entry["im:name"]["label"],
                "author": entry.get("im:artist", {}).get("label", ""),
                "feed_url": None,  # looked up when the show is opened
                "cover_url": entry["im:image"][-1]["label"].replace(
                    "170x170bb.png", "300x300bb.jpg"
                ),
            })
        except (KeyError, IndexError, TypeError):
            continue
    return shows


def with_feed(show):
    """Fills in what's missing about a show, using its ID."""
    if show.get("feed_url") and show.get("cover_url"):
        return show
    found = _apple("lookup", id=show["id"], entity="podcast")
    if not found or not found[0].get("feedUrl"):
        raise HumError("This podcast doesn't have a public feed")
    return _show(found[0])


# ------------------------------------------------------------------ feeds


def _seconds(text):
    """Feeds write lengths as 3725, 62:05 or 1:02:05."""
    total = 0
    try:
        for part in (text or "").strip().split(":"):
            total = total * 60 + float(part or 0)
        return int(total)
    except (ValueError, OverflowError):
        return 0


def _published(text):
    try:
        return email.utils.parsedate_to_datetime((text or "").strip()).timestamp()
    except (ValueError, TypeError, IndexError, OverflowError):
        return 0


def parse_feed(data, show):
    try:
        root = ElementTree.fromstring(data)
    except ElementTree.ParseError:
        raise HumError(f"Couldn't read the feed of {show['name']}")
    episodes = []
    for item in root.iter("item"):
        enclosure = item.find("enclosure")
        if enclosure is None or not enclosure.get("url"):
            continue
        if enclosure.get("type", "").startswith("video"):
            continue
        url = enclosure.get("url").strip()
        episodes.append(_episode(
            show,
            (item.findtext("guid") or "").strip(),
            " ".join((item.findtext("title") or "").split()),
            url,
            _seconds(item.findtext(f"{ITUNES}duration")) * 1000,
            _published(item.findtext("pubDate")),
        ))
    episodes.sort(key=lambda e: -e["published"])
    return episodes


def load_show(show):
    """Returns (show, episodes), newest first. Safe on worker threads."""
    show = with_feed(show)
    try:
        with hum_core.open_url(show["feed_url"], timeout=30) as response:
            data = response.read(FEED_LIMIT_BYTES + 1)
    except OSError:
        raise HumError(f"Can't reach {show['name']} right now")
    if len(data) > FEED_LIMIT_BYTES:
        raise HumError(f"The feed of {show['name']} is too big")
    return show, parse_feed(data, show)


def new_episodes(shows, limit=12):
    """The latest episodes of the shows you follow. One broken feed is skipped."""
    found, gate = [], threading.Semaphore(6)

    def fetch(show):
        with gate:
            try:
                found.extend(load_show(show)[1][:3])
            except Exception:
                pass

    threads = [threading.Thread(target=fetch, args=(s,), daemon=True) for s in shows]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join(45)
    oldest = time.time() - NEW_EPISODE_DAYS * 24 * 60 * 60
    recent = [e for e in list(found) if e["published"] > oldest]
    return sorted(recent, key=lambda e: -e["published"])[:limit]


def episode_place(episodes, track):
    """Where an episode is in its show's list, or None. Feeds sometimes change IDs."""
    for key in ("id", "audio_url", "title"):
        for place, episode in enumerate(episodes):
            if track.get(key) and episode[key] == track[key]:
                return place
    return None


def following_episode(episodes, track, finished):
    """What to play after an episode. `episodes` is newest first.

    Moves forward through the series, skipping what you've heard. Once you're up
    to date it goes back to the newest one you missed. When you've heard them all
    you're listening again, so it's simply the next one. None means that's it.
    """
    place = episode_place(episodes, track)
    if place is None:
        return None
    newer = episodes[:place][::-1]
    for episode in newer + episodes[place + 1:]:
        if not finished(episode["id"]):
            return episode
    return newer[0] if newer else None


def progress_label(progress):
    """'Played', '42 min left', or nothing for an episode you haven't started."""
    if not progress:
        return ""
    if progress["finished"]:
        return "Played"
    if not progress["duration"]:
        return "Started"
    left = max(round((progress["duration"] - progress["position"]) / 60), 1)
    return f"{left // 60} h {left % 60} min left" if left >= 60 else f"{left} min left"


# --------------------------------------------------------------------- page


class PodcastsPage(Gtk.Box):
    """`ui` is the hum module's widget helpers, handed over to avoid a circular import."""

    def __init__(self, window, ui):
        super().__init__(orientation=Gtk.Orientation.VERTICAL)
        self.window, self.ui = window, ui
        self.number = 0
        self.results = None  # (shows, episodes) while a search is showing
        self.chart_loading = False
        self.new, self.new_key, self.new_at = [], None, 0
        self.dialog = None
        self.refill = None  # redraws the open show's episodes

        page = ui.page_box()
        page.append(ui.page_title("Podcasts"))
        self.entry = Gtk.SearchEntry(
            placeholder_text="Podcasts or episodes, then press Enter"
        )
        self.entry.add_css_class("search-big")
        self.entry.set_margin_top(16)
        self.entry.connect("activate", lambda *_: self.do_search())
        self.entry.connect("search-changed", self.on_changed)
        page.append(self.entry)
        self.status = Gtk.Label(visible=False, wrap=True)
        self.status.add_css_class("search-hint")
        self.status.set_margin_top(28)
        page.append(self.status)

        self.sections = {}
        for name, title, grid in (
            ("pod-continue", "Keep listening", False),
            ("pod-new", "New episodes", False),
            ("following", "Your podcasts", True),
            ("popular", "Popular right now", True),
            ("found", "Podcasts", True),
            ("pod-found", "Episodes", False),
        ):
            label = window.section_label(title)
            box = ui.tile_grid() if grid else ui.track_list()
            for widget in (label, box):
                widget.set_visible(False)
                page.append(widget)
            self.sections[name] = (label, box)
            if not grid:
                window.register_list(name, box)
        self.append(ui.page_scroller(page))

    # Filling the page
    def show_episodes(self, name, episodes):
        self.sections[name][0].set_visible(bool(episodes))
        self.window.fill(name, episodes)

    def show_tiles(self, name, shows):
        label, grid = self.sections[name]
        grid.remove_all()
        for show in shows:
            grid.append(self.show_tile(show))
        for widget in (label, grid):
            widget.set_visible(bool(shows))

    def refresh(self):
        library = self.window.library
        if self.results is not None:
            shows, episodes = self.results
            for name in ("pod-continue", "pod-new"):
                self.show_episodes(name, [])
            for name in ("following", "popular"):
                self.show_tiles(name, [])
            self.show_tiles("found", shows)
            self.show_episodes("pod-found", episodes)
            return
        self.show_tiles("found", [])
        self.show_episodes("pod-found", [])
        following = library.followed_podcasts()
        self.show_episodes("pod-continue", library.unfinished_episodes())
        self.show_tiles("following", following)
        self.load_new(following)
        self.load_chart()

    def show_new(self):
        """Leaves out episodes you've started; those are under Keep listening."""
        self.show_episodes("pod-new", [
            e for e in self.new if not self.window.library.progress(e["id"])
        ])

    def load_new(self, following):
        key = tuple(sorted(show["id"] for show in following))
        if key == self.new_key and time.time() - self.new_at < NEW_MAX_AGE_SECONDS:
            self.show_new()
            return
        self.new = [e for e in self.new if e["podcast_id"] in key]
        self.show_new()
        self.new_key, self.new_at = key, time.time()
        if not following:
            return

        def done(episodes):
            if key != self.new_key:
                return
            self.new = episodes
            if self.results is None:
                self.show_new()

        self.ui.run_in_background(lambda: new_episodes(following), done, lambda _m: None)

    def load_chart(self):
        try:
            saved = json.loads(self.window.library.setting("podcast_chart") or "{}")
        except ValueError:
            saved = {}
        shows = saved.get("shows") or []
        self.show_tiles("popular", shows)
        if self.chart_loading or (
            shows and time.time() - saved.get("at", 0) < CHART_MAX_AGE_SECONDS
        ):
            return
        self.chart_loading = True
        if not shows:
            self.say("Loading popular podcasts…")

        def done(found):
            self.chart_loading = False
            self.window.library.set_setting(
                "podcast_chart", json.dumps({"at": int(time.time()), "shows": found})
            )
            if self.results is None:
                self.say("")
                self.show_tiles("popular", found)

        def failed(message):
            self.chart_loading = False
            if self.results is None:
                self.say("" if shows else message)

        self.ui.run_in_background(popular_shows, done, failed)

    def say(self, text):
        self.status.set_label(text)
        self.status.set_visible(bool(text))

    # Searching
    def on_changed(self, entry):
        if not entry.get_text().strip() and self.results is not None:
            self.number += 1
            self.results = None
            self.say("")
            self.refresh()

    def do_search(self):
        query = self.entry.get_text().strip()
        if not query:
            return
        self.number += 1
        number = self.number
        self.results = ([], [])
        self.refresh()
        self.say("Searching…")

        def done(results):
            if number != self.number:
                return
            self.results = results
            self.say("" if any(results) else f"No podcasts found for “{query}”")
            self.refresh()

        def failed(message):
            if number == self.number:
                self.say(message)

        self.ui.run_in_background(
            lambda: (search_shows(query), search_episodes(query)), done, failed
        )

    # Shows
    def show_art(self, size, show):
        art = self.ui.Art(size)
        art.set_track({
            "id": f"show:{show['id']}", "title": show["name"], "artist": show["name"],
            "album": "", "cover_url": show.get("cover_url"),
        })
        return art

    def show_tile(self, show):
        child = Gtk.FlowBoxChild(focusable=False, halign=Gtk.Align.START)
        child.add_css_class("tile-wrap")
        inside = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        inside.set_size_request(self.ui.TILE_ART, -1)
        inside.append(self.show_art(self.ui.TILE_ART, show))
        self.window.tile_labels(inside, show["name"], show.get("author") or "Podcast")
        opener = Gtk.Button(child=inside, tooltip_text=f"Open {show['name']}")
        opener.add_css_class("flat")
        opener.add_css_class("tile")
        opener.connect("clicked", lambda *_: self.open_show(show))
        child.open_button = opener
        child.set_child(opener)
        return child

    def open_show(self, show):
        ui, window = self.ui, self.window
        dialog = Adw.Dialog(title=show["name"], content_width=840, content_height=660)
        self.dialog = dialog
        state = {"show": show, "episodes": [], "shown": PAGE_SIZE}

        body = ui.page_box()
        top = Gtk.Box(spacing=22)
        top.set_margin_bottom(20)
        art_slot = Gtk.Box()
        art_slot.append(self.show_art(136, show))
        top.append(art_slot)
        words = Gtk.Box(
            orientation=Gtk.Orientation.VERTICAL, spacing=6, hexpand=True,
            valign=Gtk.Align.CENTER,
        )
        words.append(ui.page_title(show["name"]))
        author = ui.sub_label(show.get("author") or "")
        words.append(author)
        buttons = Gtk.Box(spacing=8)
        buttons.set_margin_top(8)
        latest = ui.pill_button("hum-play-symbolic", "Play latest")
        latest.set_sensitive(False)
        carry_on = ui.pill_button("hum-play-symbolic", "Start from the beginning", main=True)
        carry_on.set_visible(False)
        buttons.append(carry_on)
        buttons.append(latest)
        following = window.library.is_following_podcast(show["id"])
        follow = Gtk.ToggleButton(
            label="Following" if following else "Follow", active=following,
            valign=Gtk.Align.CENTER,
        )
        follow.add_css_class("follow")
        buttons.append(follow)
        words.append(buttons)
        top.append(words)
        body.append(top)

        status_row = Gtk.Box(spacing=8)
        spinner = Adw.Spinner()
        status_row.append(spinner)
        status = ui.sub_label("Loading episodes…")
        status_row.append(status)
        body.append(status_row)
        order = Gtk.Button(halign=Gtk.Align.END, visible=False)
        order.add_css_class("flat")
        body.append(order)
        listbox = ui.track_list()
        listbox.set_visible(False)
        body.append(listbox)
        more = Gtk.Button(label="Show more episodes", halign=Gtk.Align.CENTER, visible=False)
        more.add_css_class("pill-action")
        more.set_margin_top(14)
        body.append(more)
        window.register_list("podcast", listbox)
        listbox.connect("row-activated", lambda *_: dialog.close())

        def oldest_first():
            return window.library.setting(f"pod_oldest_{show['id']}", "0") == "1"

        def carry_on_with():
            """The episode to continue with: (button text, episode)."""
            episodes, library = state["episodes"], window.library
            last = library.last_episode(show["id"])
            if last is None:
                return "Start from the beginning", episodes[-1]
            if not library.progress(last["id"])["finished"]:
                return "Continue", last
            return "Play next episode", following_episode(
                episodes, last, lambda i: (library.progress(i) or {}).get("finished")
            )

        def fill():
            episodes = state["episodes"]
            if oldest_first():
                episodes = episodes[::-1]
            order.set_label("Oldest first" if oldest_first() else "Newest first")
            order.set_tooltip_text("Change the order")
            order.set_visible(len(episodes) > 1)
            shown = episodes[:state["shown"]]
            window.fill("podcast", shown)
            more.set_visible(len(shown) < len(episodes))
            text, episode = carry_on_with() if episodes else ("", None)
            state["next"] = episode
            carry_on.set_visible(episode is not None)
            if episode is not None:
                carry_on.get_child().get_last_child().set_label(text)
                carry_on.set_tooltip_text(episode["title"])

        def flip_order(*_):
            window.library.set_setting(
                f"pod_oldest_{show['id']}", "0" if oldest_first() else "1"
            )
            fill()

        def play_carry_on(*_):
            window.play_list([state["next"]], 0, "podcast")
            dialog.close()

        def show_more(*_):
            state["shown"] += PAGE_SIZE
            fill()

        def play_latest(*_):
            window.play_list(state["episodes"][:1], 0, "podcast")
            dialog.close()

        def on_follow(button):
            on = button.get_active()
            window.library.set_following_podcast(state["show"], on)
            button.set_label("Following" if on else "Follow")
            if window.stack.get_visible_child_name() == "podcasts":
                self.refresh()

        more.connect("clicked", show_more)
        latest.connect("clicked", play_latest)
        carry_on.connect("clicked", play_carry_on)
        order.connect("clicked", flip_order)
        self.refill = fill

        def closed(*_):
            if self.dialog is dialog:
                self.dialog = self.refill = None

        dialog.connect("closed", closed)
        follow.connect("toggled", on_follow)

        def done(result):
            if self.dialog is not dialog:
                return
            full, episodes = result
            state["show"], state["episodes"] = full, episodes
            if window.library.is_following_podcast(full["id"]):
                window.library.set_following_podcast(full, True)  # keeps the feed fresh
            author.set_label(
                f"{full['author']}  ·  {len(episodes)} episode"
                + ("" if len(episodes) == 1 else "s")
            )
            if not show.get("cover_url"):
                art_slot.remove(art_slot.get_first_child())
                art_slot.append(self.show_art(136, full))
            spinner.set_visible(False)
            status.set_label("No episodes in this podcast's feed")
            status_row.set_visible(not episodes)
            latest.set_sensitive(bool(episodes))
            fill()

        def failed(message):
            spinner.set_visible(False)
            status.set_label(message)

        ui.run_in_background(lambda: load_show(show), done, failed)
        view = Adw.ToolbarView()
        view.add_top_bar(Adw.HeaderBar(show_title=False))
        view.set_content(ui.page_scroller(body))
        dialog.set_child(view)
        dialog.present(window)
