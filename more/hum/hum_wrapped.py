"""Hum Wrapped: your listening history told as a stack of colourful cards.

Everything comes from the local `history` table, so it works offline. Minutes
are an estimate: each play counts the song's full length (Hum doesn't record
how long you actually listened).
"""
import collections
import datetime
import functools
import math
import re
import time
from pathlib import Path

from gi.repository import Adw, Gdk, GLib, Graphene, Gtk

import hum_core

CARD_WIDTH, CARD_HEIGHT, CARD_PAD = 400, 560, 30
CARD_TEXT = CARD_WIDTH - 2 * CARD_PAD
FALLBACK_SECONDS = 210  # songs with no known length count as 3.5 minutes
DAYS = ("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
# Artists to count as someone else: {their name, lowercase: name to show}. Only
# Wrapped uses this; the library keeps the original credits.
ALIASES = {
    "s0rrow": "wifiskeleton",
    "mthu": "i wanna be a jack-o-lantern",
}
PERIODS = (("year", None), ("30", "Last 30 days"), ("all", "All time"))


# ------------------------------------------------------------------ stats

def period_range(key, now=None):
    """(since, label) for a period key. since=0 means all of it."""
    now = now or time.time()
    if key == "year":
        year = datetime.date.fromtimestamp(now).year
        start = datetime.datetime(year, 1, 1).timestamp()
        return int(start), str(year)
    if key == "30":
        return int(now - 30 * 86400), "Last 30 days"
    if key.isdigit() and len(key) == 4:  # an earlier year
        return int(datetime.datetime(int(key), 1, 1).timestamp()), key
    return 0, "All time"


def period_end(key):
    """When a period is over, or None for the ones that run until now."""
    if key.isdigit() and len(key) == 4:
        return int(datetime.datetime(int(key) + 1, 1, 1).timestamp())
    return None


def years(db):
    """The years there are plays from, newest first."""
    return [int(row[0]) for row in db.execute(
        """SELECT DISTINCT strftime('%Y', played_at, 'unixepoch', 'localtime') AS y
           FROM history WHERE played_at > 0 ORDER BY y DESC"""
    )]


def when_text(timestamp):
    when = datetime.datetime.fromtimestamp(timestamp)
    return when.strftime("%A, %B %-d"), when.strftime("%-I:%M %p")


def look_back(db):
    """[{year, plays, minutes, artist, song}] for each year with plays, newest first."""
    return [
        {"year": year, "plays": s["plays"], "minutes": s["minutes"],
         "artist": s["top_artists"][0], "song": s["top_songs"][0]}
        for year in years(db)
        for s in (compute(db, period_range(str(year))[0], period_end(str(year))),) if s
    ]


def hour_text(hour):
    if hour == 0:
        return "midnight"
    if hour == 12:
        return "noon"
    return f"{hour % 12} {'AM' if hour < 12 else 'PM'}"


def personality(hour):
    if 5 <= hour <= 10:
        return ("Early bird", "You start the day with music. Most of your "
                "listening happens before lunch.")
    if 11 <= hour <= 16:
        return ("Daytime regular", "Music keeps your afternoons moving. "
                "That's when you listen most.")
    if 17 <= hour <= 21:
        return ("Sunset listener", "Evenings are your time. You press play "
                "most once the day winds down.")
    return ("Night owl", "While everyone sleeps, you're listening. Your "
            "peak is late at night.")


def shown_credit(credit):
    """A song's credit with aliases swapped in, for display."""
    for other, name in ALIASES.items():
        credit = re.sub(rf"(?<!\w){re.escape(other)}(?!\w)", name, credit, flags=re.I)
    for name in set(ALIASES.values()):  # 'a & a' -> 'a'
        same = re.escape(name)
        credit = re.sub(rf"(?<!\w){same}(?:(?:, | & | w/ | feat\.? | ft\.? ){same})+(?!\w)",
                        name, credit, flags=re.I)
    return credit


def under_alias(credit):
    """The name to show if this credit only uses someone's other name, else None.

    A song that also credits their main name counts as a main-name song.
    """
    for other, name in ALIASES.items():
        if re.search(rf"(?<!\w){re.escape(name)}(?!\w)", credit, flags=re.I):
            continue
        if re.search(rf"(?<!\w){re.escape(other)}(?!\w)", credit, flags=re.I):
            return name
    return None


def spread_alias_plays(song_plays, song_seconds, tracks, split):
    """Shares the plays of songs under an aliased name evenly between that
    person's other songs, so the aliased songs drop out of the song ranking.

    Only the song ranking uses the result. Totals, artists and days stay real.
    """
    plays, seconds = song_plays.copy(), song_seconds.copy()
    for name in set(ALIASES.values()):
        aliased = [t for t in song_plays if under_alias(tracks[t]["artist"]) == name]
        songs = [t for t, _ in song_plays.most_common()
                 if t not in aliased and name in split(tracks[t]["artist"])]
        if not aliased or not songs:
            continue
        each, extra = divmod(sum(song_plays[t] for t in aliased), len(songs))
        for t in aliased:
            del plays[t], seconds[t]
        for i, t in enumerate(songs):
            more = each + (i < extra)  # leftovers go to the most played songs
            plays[t] += more
            seconds[t] += more * ((tracks[t].get("duration_ms") or 0) / 1000
                                  or FALLBACK_SECONDS)
    return plays, seconds


def credit_splitter(db):
    """Returns a function that turns a credit like 'a, b & c' into ['a', 'b', 'c'].

    ',', 'feat.', 'ft.' and 'w/' always split. '&' only splits when one side is
    an artist you also play on their own, so 'Simon & Garfunkel' stays one act.
    """
    solo = set()
    for (credit,) in db.execute("SELECT DISTINCT artist FROM tracks"):
        if not re.search(r",| feat\.? | ft\.? | w/ | & ", credit):
            solo.add(credit.strip().casefold())

    @functools.lru_cache(maxsize=None)
    def split(credit):
        names = []
        for part in re.split(r",| feat\.? | ft\.? | w/ ", credit):
            part = part.strip()
            pieces = [x.strip() for x in part.split(" & ")]
            if len(pieces) > 1 and any(x.casefold() in solo for x in pieces):
                names.extend(pieces)
            elif part:
                names.append(part)
        names = [ALIASES.get(n.casefold(), n) for n in names]
        seen = set()
        return [n for n in names if not (n.casefold() in seen or seen.add(n.casefold()))]

    return split


def compute(db, since=0, until=None):
    """All the numbers for the cards, from plays at or after `since`, before `until`."""
    until = until or 2 ** 60
    rows = db.execute(
        """SELECT h.played_at, t.* FROM history h JOIN tracks t ON t.id = h.track_id
           WHERE h.played_at >= ? AND h.played_at < ? ORDER BY h.played_at, h.id""",
        (since, until),
    ).fetchall()
    if not rows:
        return None
    first_plays = {
        r[0]: r[1] for r in db.execute(
            "SELECT track_id, MIN(played_at) FROM history GROUP BY track_id"
        )
    }
    split = credit_splitter(db)
    tracks = {}
    song_plays = collections.Counter()
    song_seconds = collections.Counter()
    artist_plays = collections.Counter()
    artist_seconds = collections.Counter()
    artist_days = collections.defaultdict(set)
    artist_first = {}  # artist -> (when, title) of the first play in this time
    artist_track = {}  # artist -> their most played track, for a picture
    hours = [0] * 24
    weekdays = [0] * 7
    per_day = collections.Counter()
    total_seconds = 0
    for row in rows:
        track = {k: row[k] for k in row.keys() if k != "played_at"}
        tid = track["id"]
        tracks[tid] = track
        seconds = (track.get("duration_ms") or 0) / 1000 or FALLBACK_SECONDS
        when = datetime.datetime.fromtimestamp(row["played_at"])
        credited = split(track["artist"]) or [track["artist"]]
        song_plays[tid] += 1
        song_seconds[tid] += seconds
        for artist in credited:  # every artist on the song gets the play
            artist_plays[artist] += 1
            artist_seconds[artist] += seconds
            artist_days[artist].add(when.date())
            artist_first.setdefault(artist, (row["played_at"], track["title"]))
        hours[when.hour] += 1
        weekdays[when.weekday()] += 1
        per_day[when.date()] += 1
        total_seconds += seconds

    songs_of = collections.defaultdict(list)
    for t in song_plays:
        for artist in split(tracks[t]["artist"]):
            songs_of[artist].append(t)
    for artist in artist_plays:
        # Their most played song, preferring ones credited to them alone.
        best = max(
            songs_of[artist],
            key=lambda t: (not under_alias(tracks[t]["artist"]),  # their main name's cover
                           tracks[t]["artist"] == artist, song_plays[t]),
            default=None,
        )
        artist_track[artist] = tracks[best] if best else None

    ranked_plays, ranked_seconds = spread_alias_plays(
        song_plays, song_seconds, tracks, split)
    top_songs = [
        dict(tracks[t], plays=n, minutes=round(ranked_seconds[t] / 60))
        for t, n in ranked_plays.most_common(5)
    ]
    def best_song(artist):
        return max(songs_of[artist], key=lambda t: song_plays[t])

    top_artists = [
        {"first": artist_first[a], "songs": len(songs_of[a]),
         "best": (tracks[best_song(a)]["title"], song_plays[best_song(a)]), "name": a, "plays": n, "minutes": round(artist_seconds[a] / 60),
         "days": len(artist_days[a]), "track": artist_track[a]}
        for a, n in artist_plays.most_common(5)
    ]

    # Peak hour, smoothed over its neighbours so one odd hour doesn't win.
    smooth = [hours[h - 1] + 2 * hours[h] + hours[(h + 1) % 24] for h in range(24)]
    peak = max(range(24), key=lambda h: smooth[h])

    days = sorted(per_day)
    streak = best_streak = 1
    for a, b in zip(days, days[1:]):
        streak = streak + 1 if (b - a).days == 1 else 1
        best_streak = max(best_streak, streak)
    big_day, big_count = max(per_day.items(), key=lambda kv: (kv[1], kv[0]))

    return {
        "plays": len(rows),
        "first": dict(tracks[rows[0]["id"]], played_at=rows[0]["played_at"]),
        "minutes": round(total_seconds / 60),
        "songs": len(song_plays),
        "artists": len(artist_plays),
        "top_songs": top_songs,
        "top_artists": top_artists,
        "all_top_songs": [tracks[t] for t, _ in ranked_plays.most_common(50)],
        "hours": hours,
        "peak": peak,
        "weekday": DAYS[max(range(7), key=lambda d: weekdays[d])],
        "big_day": big_day,
        "big_count": big_count,
        "streak": best_streak,
        "active_days": len(days),
        "new_songs": sum(1 for t in song_plays if first_plays.get(t, 0) >= since),
    }


# ---------------------------------------------------------------------- ui

def text(label, *classes, wrap=True, xalign=0.0):
    widget = Gtk.Label(label=label, xalign=xalign, wrap=wrap,
                       justify=Gtk.Justification.LEFT if xalign == 0 else Gtk.Justification.CENTER)
    if wrap:
        widget.set_wrap_mode(2)  # word-char
        widget.set_size_request(CARD_TEXT, -1)  # else it's measured one word per line
    widget.set_max_width_chars(1)  # never ask for more width than the card has
    if not wrap:
        widget.set_ellipsize(3)
    for name in classes:
        widget.add_css_class(name)
    return widget


def number(n):
    return f"{n:,}"


def count(n, word):
    return f"{number(n)} {word}" + ("" if n == 1 else "s")


class HourChart(Gtk.DrawingArea):
    """24 bars, one per hour of the day; the peak hour is drawn solid."""

    def __init__(self, hours, peak):
        super().__init__(content_height=120, hexpand=True)
        self.hours = hours
        self.peak = peak
        self.set_draw_func(self.draw)

    def draw(self, _area, cr, width, height):
        top = max(self.hours) or 1
        gap = 3
        bar = (width - gap * 23) / 24
        label_space = 18
        for h, count in enumerate(self.hours):
            tall = max(3, (height - label_space) * count / top)
            x = h * (bar + gap)
            y = height - label_space - tall
            cr.set_source_rgba(1, 1, 1, 1 if h == self.peak else 0.38)
            r = min(bar / 2, 4)
            cr.new_sub_path()
            cr.arc(x + bar - r, y + r, r, -math.pi / 2, 0)
            cr.line_to(x + bar, y + tall)
            cr.line_to(x, y + tall)
            cr.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
            cr.close_path()
            cr.fill()
        cr.set_source_rgba(1, 1, 1, 0.7)
        cr.set_font_size(11)
        for h, word in ((0, "12a"), (6, "6a"), (12, "12p"), (18, "6p")):
            cr.move_to(h * (bar + gap), height - 3)
            cr.show_text(word)


class WrappedPage(Gtk.Box):
    """The Wrapped page: a period picker, a swipeable stack of cards, and actions."""

    def __init__(self, window, art_class, page_title, sub_label, pill_button, icon_button):
        super().__init__(orientation=Gtk.Orientation.VERTICAL)
        self.window = window
        self.Art = art_class
        self.stats = None
        self.label = ""
        self.shown_key = None
        self.period = window.library.setting("wrapped_period", "year")

        top = Gtk.Box(spacing=10)
        top.set_margin_start(28)
        top.set_margin_end(28)
        top.set_margin_top(6)
        words = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4, hexpand=True)
        words.append(page_title("Wrapped"))
        self.summary = sub_label()
        words.append(self.summary)
        top.append(words)

        self.picker = Gtk.DropDown()
        self.keys = []
        self.picker.set_valign(Gtk.Align.CENTER)
        self.picker.set_tooltip_text("Which time to look back on")
        self.list_periods()
        self.picker.connect("notify::selected", self.on_period)
        top.append(self.picker)

        self.play_top = pill_button("hum-play-symbolic", "Play top songs", main=True)
        self.play_top.connect("clicked", lambda *_: self.play_top_songs())
        self.save_list = pill_button("hum-plus-symbolic", "Save as playlist")
        self.save_list.connect("clicked", lambda *_: self.save_playlist())
        self.save_image = pill_button("hum-image-symbolic", "Save card as picture")
        self.save_image.connect("clicked", lambda *_: self.save_card())
        self.append(top)

        self.empty = Adw.StatusPage(
            icon_name="hum-sparkle-symbolic", title="Nothing to wrap yet",
            description="Play some songs and your Wrapped will show up here.",
            vexpand=True,
        )
        self.append(self.empty)

        self.carousel = Adw.Carousel(
            vexpand=True, hexpand=True, allow_scroll_wheel=True, spacing=40,
            allow_long_swipes=False,
        )
        self.carousel.connect("page-changed", self.on_card_changed)
        prev = icon_button("go-previous-symbolic", "Previous card (←)", "wrap-arrow")
        prev.connect("clicked", lambda *_: self.step(-1))
        nxt = icon_button("go-next-symbolic", "Next card (→)", "wrap-arrow")
        nxt.connect("clicked", lambda *_: self.step(1))
        self.prev, self.next = prev, nxt
        row = Gtk.Box(spacing=12, vexpand=True)
        row.set_margin_start(20)
        row.set_margin_end(20)
        row.append(prev)
        row.append(self.carousel)
        row.append(nxt)
        self.deck = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, vexpand=True)
        self.deck.append(row)
        dots = Adw.CarouselIndicatorDots(carousel=self.carousel)
        dots.set_margin_top(4)
        self.deck.append(dots)
        actions = Gtk.FlowBox(selection_mode=Gtk.SelectionMode.NONE, halign=Gtk.Align.CENTER,
                              column_spacing=8, row_spacing=8, max_children_per_line=3)
        actions.set_margin_top(8)
        actions.set_margin_bottom(14)
        for button in (self.play_top, self.save_list, self.save_image):
            actions.append(button)
        self.deck.append(actions)
        self.append(self.deck)

        keys_ctl = Gtk.EventControllerKey()
        keys_ctl.connect("key-pressed", self.on_key)
        self.add_controller(keys_ctl)

    # ------------------------------------------------------------ data

    def list_periods(self):
        """The choices: this year, 30 days, all time, then earlier years with plays."""
        this_year = datetime.date.today().year
        keys = [key for key, _ in PERIODS]
        keys += [str(y) for y in years(self.window.library.db) if y < this_year]
        if keys == self.keys:
            return
        self.keys = []  # quiet while the choices change
        labels = dict(PERIODS)
        self.picker.set_model(Gtk.StringList.new(
            [labels.get(key) or period_range(key)[1] for key in keys]))
        self.keys = keys
        if self.period not in keys:
            self.period = "year"
        self.picker.set_selected(keys.index(self.period))

    def refresh(self):
        """Rebuilds the cards if anything changed since they were last made."""
        db = self.window.library.db
        count, last = db.execute("SELECT COUNT(*), MAX(id) FROM history").fetchone()
        self.list_periods()
        since, self.label = period_range(self.period)
        key = (self.period, count, last, datetime.date.today())
        if key == self.shown_key:
            return
        self.shown_key = key
        self.stats = compute(db, since, period_end(self.period))
        if self.stats and self.period == "all":
            self.stats["years"] = look_back(db)
        self.build_cards()

    def on_period(self, picker, _param):
        if not self.keys or picker.get_selected() >= len(self.keys):
            return
        self.period = self.keys[picker.get_selected()]
        self.window.library.set_setting("wrapped_period", self.period)
        self.refresh()

    def build_cards(self):
        while self.carousel.get_n_pages():
            self.carousel.remove(self.carousel.get_nth_page(0))
        s = self.stats
        self.empty.set_visible(s is None)
        self.deck.set_visible(s is not None)
        for button in (self.play_top, self.save_list, self.save_image):
            button.set_sensitive(s is not None)
        if s is None:
            self.summary.set_label(self.label)
            return
        self.summary.set_label(
            f"{self.label}  ·  {number(s['plays'])} plays"
        )
        makers = [self.card_intro]
        if self.period != "30":
            makers.append(self.card_first)
        makers += [self.card_minutes, self.card_top_artist, self.card_artists]
        makers += [functools.partial(self.card_artist, place=place)
                   for place in range(1, min(3, len(s["top_artists"])))]
        makers += [self.card_top_song, self.card_songs, self.card_clock, self.card_days]
        if len(s.get("years") or []) > 1:
            makers.append(self.card_years)
        makers.append(self.card_summary)
        for make in makers:
            frame = Gtk.Box(halign=Gtk.Align.CENTER, valign=Gtk.Align.CENTER)
            frame.append(make(s))
            self.carousel.append(frame)
        self.on_card_changed(self.carousel, 0)

    # ----------------------------------------------------------- cards

    def card(self, colour, light=False):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6,
                      halign=Gtk.Align.CENTER, valign=Gtk.Align.CENTER)
        box.set_size_request(CARD_WIDTH, CARD_HEIGHT)
        box.add_css_class("wrap-card")
        box.add_css_class(f"wrap-{colour}")
        if light:
            box.add_css_class("wrap-light")
        return box

    def brand(self, box):
        mark = text(f"hum wrapped · {self.label}", "wrap-brand")
        box.append(mark)

    def spacer(self, box):
        box.append(Gtk.Box(vexpand=True))

    def card_intro(self, s):
        box = self.card("intro")
        self.brand(box)
        self.spacer(box)
        first, second = {"30": ("Your last", "30 days")}.get(
            self.period, ("Your", "story" if self.period == "all" else self.label))
        for line in (first, second, "in music."):
            box.append(text(line, "wrap-huge"))
        self.spacer(box)
        box.append(text(f"{number(s['plays'])} plays. {number(s['songs'])} songs. "
                        f"{number(s['artists'])} artists. Let's look back.", "wrap-body"))
        box.append(text("Press → to start", "wrap-hint"))
        return box

    def card_minutes(self, s):
        box = self.card("minutes")
        self.brand(box)
        self.spacer(box)
        box.append(text("You listened for", "wrap-lead"))
        box.append(text(number(s["minutes"]), "wrap-giant"))
        box.append(text("minutes", "wrap-big"))
        self.spacer(box)
        hours = s["minutes"] / 60
        per_day = s["minutes"] / max(1, s["active_days"])
        box.append(text(
            f"That's {hours:,.0f} hours of music, about {per_day:,.0f} minutes "
            f"on each of the {s['active_days']} days you pressed play.", "wrap-body"))
        return box

    def card_top_artist(self, s):
        top = s["top_artists"][0]
        box = self.card("artist")
        self.brand(box)
        box.append(text("Your top artist was", "wrap-lead"))
        self.spacer(box)
        art = self.Art(220, round_shape=True)
        art.set_seed(top["name"])
        if top["track"]:
            art.set_track(top["track"])
        art.set_halign(Gtk.Align.CENTER)
        box.append(art)
        box.append(text(top["name"], "wrap-big", xalign=0.5))
        self.spacer(box)
        share = round(100 * top["plays"] / s["plays"])
        box.append(text(
            f"{number(top['plays'])} plays and {number(top['minutes'])} minutes. "
            f"That's {share}% of everything you played, spread over "
            f"{top['days']} different days.", "wrap-body"))
        box.append(self.artist_first(top))
        return box

    def artist_first(self, artist):
        day, _time = when_text(artist["first"][0])
        return text(f"First one: {artist['first'][1]}, {day}.", "wrap-body")

    def card_artist(self, s, place):
        """One of the next artists, with how you listened to them."""
        artist = s["top_artists"][place]
        box = self.card("song" if place == 1 else "days")
        self.brand(box)
        box.append(text(f"Your #{place + 1} artist", "wrap-lead"))
        self.spacer(box)
        art = self.Art(180, round_shape=True)
        art.set_seed(artist["name"])
        if artist["track"]:
            art.set_track(artist["track"])
        art.set_halign(Gtk.Align.CENTER)
        box.append(art)
        box.append(text(artist["name"], "wrap-big", xalign=0.5))
        self.spacer(box)
        title, plays = artist["best"]
        box.append(text(
            f"{count(artist['plays'], 'play')} of {count(artist['songs'], 'song')}, "
            f"{number(artist['minutes'])} minutes. You played {title} most, "
            f"{count(plays, 'time')}.", "wrap-body"))
        box.append(self.artist_first(artist))
        return box

    def card_first(self, s):
        first = s["first"]
        day, clock = when_text(first["played_at"])
        box = self.card("minutes")
        self.brand(box)
        box.append(text("The first song you played in hum" if self.period == "all"
                        else f"Your first song of {self.label}", "wrap-lead"))
        self.spacer(box)
        art = self.Art(200)
        art.set_track(first)
        art.set_halign(Gtk.Align.CENTER)
        box.append(art)
        box.append(text(first["title"], "wrap-big", xalign=0.5))
        box.append(text(shown_credit(first["artist"]), "wrap-body", xalign=0.5))
        self.spacer(box)
        if self.period == "all":
            day += f", {datetime.datetime.fromtimestamp(first['played_at']).year}"
        box.append(text(f"{day}, at {clock}", "wrap-lead"))
        return box

    def card_years(self, s):
        box = self.card("clock")
        self.brand(box)
        box.append(text("Year by year", "wrap-big"))
        self.spacer(box)
        for year in s["years"][:5]:
            line = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            line.add_css_class("wrap-row")
            line.append(text(f"{year['year']}  ·  {count(year['plays'], 'play')}",
                             "wrap-stat", wrap=False))
            line.append(text(f"{year['artist']['name']}  ·  {year['song']['title']}",
                             "wrap-row-sub", wrap=False))
            box.append(line)
        self.spacer(box)
        box.append(text("Your top artist and song of each year. Pick a year above "
                        "to see all of it.", "wrap-body"))
        return box

    def ranked(self, box, rows):
        for i, (track, title, sub, round_art) in enumerate(rows, 1):
            line = Gtk.Box(spacing=12)
            line.add_css_class("wrap-row")
            line.append(text(str(i), "wrap-rank", wrap=False))
            art = self.Art(52, round_shape=round_art)
            art.set_seed(title)
            if track:
                art.set_track(track)
            line.append(art)
            words = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, valign=Gtk.Align.CENTER,
                            hexpand=True)
            name = text(title, "wrap-row-title", wrap=False)
            name.set_ellipsize(3)
            words.append(name)
            detail = text(sub, "wrap-row-sub", wrap=False)
            detail.set_ellipsize(3)
            words.append(detail)
            line.append(words)
            box.append(line)

    def card_artists(self, s):
        box = self.card("artists", light=True)
        self.brand(box)
        box.append(text("Your top artists", "wrap-big"))
        self.spacer(box)
        self.ranked(box, [
            (a["track"], a["name"], f"{number(a['plays'])} plays · {number(a['minutes'])} min",
             True)
            for a in s["top_artists"]
        ])
        self.spacer(box)
        return box

    def card_top_song(self, s):
        top = s["top_songs"][0]
        box = self.card("song")
        self.brand(box)
        box.append(text("Your #1 song", "wrap-lead"))
        self.spacer(box)
        art = self.Art(220)
        art.set_track(top)
        art.set_halign(Gtk.Align.CENTER)
        box.append(art)
        title = text(top["title"], "wrap-big", xalign=0.5)
        box.append(title)
        box.append(text(shown_credit(top["artist"]), "wrap-body", xalign=0.5))
        self.spacer(box)
        box.append(text(
            f"You played it {number(top['plays'])} times. That's "
            f"{number(top['minutes'])} minutes on repeat.", "wrap-body"))
        return box

    def card_songs(self, s):
        box = self.card("songs", light=True)
        self.brand(box)
        box.append(text("Your top songs", "wrap-big"))
        self.spacer(box)
        self.ranked(box, [
            (t, t["title"], f"{shown_credit(t['artist'])} · {number(t['plays'])} plays", False)
            for t in s["top_songs"]
        ])
        self.spacer(box)
        return box

    def card_clock(self, s):
        name, about = personality(s["peak"])
        box = self.card("clock")
        self.brand(box)
        box.append(text("Your listening clock says you're a", "wrap-lead"))
        box.append(text(name, "wrap-huge"))
        self.spacer(box)
        box.append(HourChart(s["hours"], s["peak"]))
        self.spacer(box)
        box.append(text(
            f"{about} Your peak was around {hour_text(s['peak'])}, and "
            f"{s['weekday']} was your busiest day of the week.", "wrap-body"))
        return box

    def card_days(self, s):
        box = self.card("days")
        self.brand(box)
        self.spacer(box)
        when = s["big_day"].strftime("%B %-d")
        for lead, big, rest in (
            ("Your biggest day was", when, f"{number(s['big_count'])} plays in one day."),
            ("Longest streak", f"{s['streak']} day" + ("" if s["streak"] == 1 else "s"),
             "of listening in a row."),
            ("You discovered", number(s["new_songs"]),
             "songs you'd never played before."),
        ):
            box.append(text(lead, "wrap-lead"))
            box.append(text(big, "wrap-big"))
            box.append(text(rest, "wrap-body"))
            spacer = Gtk.Box()
            spacer.set_size_request(-1, 18)
            box.append(spacer)
        self.spacer(box)
        return box

    def card_summary(self, s):
        box = self.card("summary")
        self.brand(box)
        heading = {"all": "My hum so far", "30": "My last 30 days"}.get(
            self.period, f"My {self.label}")
        box.append(text(heading, "wrap-big"))
        cols = Gtk.Box(spacing=18, homogeneous=True)
        cols.set_margin_top(14)
        for heading, items in (
            ("Top artists", [a["name"] for a in s["top_artists"]]),
            ("Top songs", [t["title"] for t in s["top_songs"]]),
        ):
            col = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            col.append(text(heading, "wrap-label", wrap=False))
            for i, item in enumerate(items, 1):
                line = text(f"{i}  {item}", "wrap-list", wrap=False)
                line.set_ellipsize(3)
                col.append(line)
            cols.append(col)
        box.append(cols)
        self.spacer(box)
        facts = Gtk.Grid(column_spacing=18, row_spacing=10, column_homogeneous=True)
        for i, (label, value) in enumerate((
            ("Minutes listened", number(s["minutes"])),
            ("Listening type", personality(s["peak"])[0]),
            ("Songs", number(s["songs"])),
            ("New finds", number(s["new_songs"])),
        )):
            cell = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            cell.append(text(label, "wrap-label", wrap=False))
            cell.append(text(value, "wrap-stat", wrap=False))
            facts.attach(cell, i % 2, i // 2, 1, 1)
        box.append(facts)
        return box

    # --------------------------------------------------------- actions

    def on_card_changed(self, carousel, index):
        last = carousel.get_n_pages() - 1
        self.prev.set_sensitive(index > 0)
        self.next.set_sensitive(index < last)

    def step(self, direction):
        n = self.carousel.get_n_pages()
        if not n:
            return
        index = round(self.carousel.get_position()) + direction
        index = max(0, min(n - 1, index))
        self.carousel.scroll_to(self.carousel.get_nth_page(index), True)

    def on_key(self, _ctl, keyval, _code, state):
        if state & (Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.ALT_MASK):
            return False
        if keyval in (Gdk.KEY_Right, Gdk.KEY_Page_Down):
            self.step(1)
            return True
        if keyval in (Gdk.KEY_Left, Gdk.KEY_Page_Up):
            self.step(-1)
            return True
        return False

    def play_top_songs(self):
        if self.stats:
            self.window.play_list(self.stats["all_top_songs"], 0, "wrapped")

    def save_playlist(self):
        if not self.stats:
            return
        library = self.window.library
        name = f"Top songs · {self.label}"
        playlist_id = library.create_playlist(name)
        with library.batch():
            for track in self.stats["all_top_songs"]:
                library.add_to_playlist(playlist_id, track)
        self.window.toast(f"Saved “{name}” to your playlists")

    def save_card(self, index=None):
        n = self.carousel.get_n_pages()
        if not n:
            return None
        if index is None:
            index = round(self.carousel.get_position())
        card = self.carousel.get_nth_page(index)
        # The frame around the card: its size is the card's full size.
        width, height = card.get_width(), card.get_height()
        native = card.get_native()
        if not width or not height or native is None:
            return None
        snapshot = Gtk.Snapshot()
        Gtk.WidgetPaintable.new(card).snapshot(snapshot, width, height)
        node = snapshot.to_node()
        if node is None:
            return None
        rect = Graphene.Rect().init(0, 0, width, height)
        texture = native.get_renderer().render_texture(node, rect)
        folder = Path(GLib.get_user_special_dir(GLib.UserDirectory.DIRECTORY_PICTURES)
                      or Path.home() / "Pictures")
        folder.mkdir(parents=True, exist_ok=True)
        stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
        path = folder / f"hum-wrapped-{stamp}-{index + 1}.png"
        if texture.save_to_png(str(path)):
            self.window.toast(f"Saved to {path.parent.name}/{path.name}")
            return path
        self.window.toast("Couldn't save the picture")
        return None
