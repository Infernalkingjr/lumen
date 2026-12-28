"""Made-up mail and events, so the app can be tried and tested without an account."""
import os
import json
import time
from datetime import date, datetime, timedelta
from email.message import EmailMessage

from . import ics
from .account import PigeonError, write_private
from .cal import Calendar
from .drive import Drive, now
from .mail import Mail
from .sorter import TAGS

ME = "sam@example.com"


def soon(days, hour, minute=0):
    return datetime.combine(date.today() + timedelta(days=days), datetime.min.time()).replace(hour=hour, minute=minute)


def letters():
    dinner = soon(2, 19)
    return [
        ("101", "Mina Park", "mina@example.com", "Dinner this week?", 1, True, False,
         f"Hey Sam,\n\nAre you free on {dinner:%B} {dinner.day} at 7pm? I found a noodle place near the station.\n\nMina\n", ""),
        ("102", "Harbor Library", "desk@example.org", "Your book is ready", 3, True, False,
         "The Lighthouse Keeper is waiting for you at the front desk.\nhttps://example.org/holds?id=12\n",
         "<div style='font-family:Georgia'><h2 style='color:#23614e'>Your book is ready</h2><p><b>The Lighthouse Keeper</b> is waiting "
         "for you at the front desk.</p><img src='https://example.org/cover.png' width=80><p><a href='https://example.org/holds'>See your holds</a></p></div>"),
        ("103", "Jae Lin", "jae@example.com", "Photos from the hike", 26, False, True, "Here they are. The last one is my favorite.\n", ""),
        ("104", "Theo Marsh", "theo@example.com", "Band practice moved", 30, False, False, "We're on the late slot now, same room.\n", ""),
        ("105", "Bluebird Cycles", "hello@example.net", "Your bike is fixed", 52, False, False, "New brake pads are in. Pick it up any day before six.\n", ""),
        ("106", "Mina Park", "mina@example.com", "Recipe you asked for", 75, False, False, "Two eggs, not three. Trust me.\n", ""),
    ]


class DemoMail(Mail):
    def __init__(self):
        super().__init__()
        self.address = ME
        self.boxes, self.rows = {}, {}
        for number, name, address, subject, hours, unread, starred, text, html in letters():
            m = EmailMessage()
            m["From"], m["To"], m["Subject"] = f"{name} <{address}>", f"Sam Reed <{ME}>", subject
            when = datetime.now(ics.LOCAL) - timedelta(hours=hours)
            m["Date"], m["Message-ID"] = when, f"<{number}@example.com>"
            m.set_content(text)
            if html:
                m.add_alternative(html, subtype="html")
            if number == "103":
                m.add_attachment(b"demo", maintype="image", subtype="jpeg", filename="ridge.jpg")
            write_private(self._raw_path(number), m.as_bytes())
            self.boxes[number] = "inbox"
            self.rows[number] = {"thread": number, "subject": subject, "people": [name], "date": when.strftime("%Y-%m-%dT%H:%M"),
                                 "stamp": when.timestamp(), "count": 1, "unread": unread, "starred": starred,
                                 "attachment": number == "103", "newest": number, "address": address, "tag": ""}

        DemoMail.reader = self if DemoMail.reader is None else DemoMail.reader

    reader = None

    @classmethod
    def same(cls):
        """One mailbox, however many ask for it."""
        return cls.reader or cls()

    @staticmethod
    def saved_folders():
        return None

    def saved_thread(self, thread):
        return None

    def ahead(self, thread, newest):
        return {}

    def folders(self):
        roles = {r: r for r in ("inbox", "starred", "sent", "drafts", "archive", "spam", "trash")}
        return {"address": ME, "roles": roles, "labels": [{"id": "Trips", "name": "Trips"}]}

    def cached_list(self, folder="inbox"):
        return None

    def list(self, folder="inbox", query="", page=0):
        rows = [r for n, r in self.rows.items() if (query.lower() in json.dumps(r).lower() if query else
                r["starred"] if folder == "starred" else self.boxes[n] == "inbox" and r["tag"] == folder[4:] if folder.startswith("tag:") else self.boxes[n] == "inbox" and r["tag"] not in DemoSorter.hidden if folder == "inbox" else self.boxes[n] == folder)]
        return {"threads": sorted(rows, key=lambda r: -r["stamp"]), "more": False, "folder": folder, "query": query, "unread": sum(r["unread"] for r in rows),
                "tucked": sum(self.boxes[n] == "inbox" and r["tag"] in DemoSorter.hidden for n, r in self.rows.items())}

    def thread(self, thread, folder="inbox"):
        row = self.rows[thread]
        message = {**self._details(thread), **{k: row[k] for k in ("date", "unread", "starred")}, "id": thread, "uid": thread, "draft": False}
        return {"thread": thread, "folder": self.boxes[thread], "subject": row["subject"], "messages": [message], "me": ME}

    def mark(self, thread, folder="inbox", read=None, starred=None):
        if read is not None:
            self.rows[thread]["unread"] = not read
        if starred is not None:
            self.rows[thread]["starred"] = starred
        return {}

    def move(self, thread, folder, to):
        self.boxes[thread] = to
        return {"moved": 1}

    def send(self, **letter):
        letter.pop("draft", None)
        letter.pop("remind", None)
        self._build(**letter)
        return {"sent": True, "refused": []}

    def save_draft(self, **letter):
        return {}

    def discard_draft(self, msgid):
        return {}

    def contacts(self):
        return [{"name": n, "email": e} for n, e in dict((l[1], l[2]) for l in letters()).items()]


class DemoSorter:
    chosen = {"mina@example.com": "people", "jae@example.com": "people", "theo@example.com": "people",
              "desk@example.org": "news", "hello@example.net": "shopping"}

    hidden = set()

    def __init__(self):
        self.names = [[t[0], t[1], t[2]] for t in TAGS]

    def tags(self):
        rows = [r for n, r in DemoMail.reader.rows.items() if DemoMail.reader.boxes[n] == "inbox"]
        for r in rows:
            r["tag"] = self.chosen.get(r["address"], "other")
        return {"again": 0, "repeats": 5, "tags": [{"id": i, "name": n, "color": c, "unread": sum(r["unread"] for r in rows if r["tag"] == i),
                          "total": sum(r["tag"] == i for r in rows), "shown": i not in self.hidden} for i, n, c in self.names]}

    def step(self):
        return {**self.tags(), "left": 0, "problem": ""}

    def again(self, on=True):
        return {**self.tags(), "left": 0}

    def choose(self, address, tag):
        self.chosen = {**self.chosen, address: tag}
        return self.tags()

    def show(self, tag, shown):
        some = {tag} if isinstance(tag, str) else set(tag)
        DemoSorter.hidden = self.hidden - some if shown else self.hidden | some
        return self.tags()

    def new_tag(self, name):
        self.names.insert(-1, [name.lower(), name, "pink"])
        return {"id": name.lower()}


class DemoFinder:
    def ask(self, text):
        words = text.lower().split()
        rows = [r for r in DemoMail.reader.rows.values() if any(w in (r["subject"] + r["people"][0]).lower() for w in words)]
        return {"threads": rows, "more": False, "folder": "inbox", "query": text, "unread": 0}


class DemoDrive(Drive):
    files = [{"id": "demo-file-one", "name": "Pillar tutorial.mp4", "size": 734003200, "date": soon(-1, 16).isoformat()[:16], "type": "video/mp4", "link": "https://example.org/1", "shared": True},
             {"id": "demo-file-two", "name": "Hike photos.zip", "size": 88080384, "date": soon(-3, 9).isoformat()[:16], "type": "application/zip", "link": "https://example.org/2", "shared": False}]
    gone = {}

    def list(self):
        return {"files": DemoDrive.files, "free": 11453246464}

    def share(self, id, on=True):
        DemoDrive.files = [{**f, "shared": on} if f["id"] == id else f for f in DemoDrive.files]
        return next(f for f in DemoDrive.files if f["id"] == id)

    def unshare(self, id):
        return self.share(id, False)

    def trash(self, id):
        DemoDrive.gone[id] = next(f for f in DemoDrive.files if f["id"] == id)
        DemoDrive.files = [f for f in DemoDrive.files if f["id"] != id]

    def restore(self, id):
        DemoDrive.files = [DemoDrive.gone[id], *DemoDrive.files]

    def upload(self, path, share=False):
        now.update(name=os.path.basename(path), done=40, total=100)
        time.sleep(1.2)
        now["name"] = ""
        row = {"id": "demo-" + str(time.time_ns()), "name": os.path.basename(path), "size": os.path.getsize(path), "date": soon(0, 12).isoformat()[:16],
               "type": "", "link": "https://example.org/new", "shared": share}
        DemoDrive.files = [row, *DemoDrive.files]
        return row


class DemoCalendar(Calendar):
    def __init__(self):
        super().__init__()
        self.address = ME
        home = {"href": "/calendar/dav/sam/events/", "name": "Sam", "color": "#5c80bc", "editable": True, "primary": True}
        self._calendars = [home, {**home, "href": "/calendar/dav/band/events/", "name": "Band", "color": "#7fb685", "primary": False}]
        self.store = {}
        monday = -date.today().weekday()
        for title, begin, length, repeat, place, band in (
                ("Dentist", soon(1, 10, 30), 45, "", "Harbor St 12", 0), ("Band practice", soon(monday + 1, 18), 120, "weekly", "Room B", 1),
                ("Swim", soon(monday, 7), 60, "weekly", "", 0), ("Call with Jae", soon(2, 16), 30, "", "", 0),
                ("Train to the coast", soon(6, 8, 15), 150, "", "Platform 4", 0)):
            self.add(title, begin.isoformat(), (begin + timedelta(minutes=length)).isoformat(), location=place, repeat=repeat,
                     calendar="Band" if band else "")
        self.add("Mina's birthday", soon(4, 0).isoformat(), allDay=True)

    def calendars(self, refresh=False):
        return self._calendars

    def _request(self, method, path, body=None, **headers):
        if method == "PUT":
            self.store[path] = (body, f'"{time.time_ns()}"')
        elif path not in self.store:
            raise PigeonError("That event isn't there anymore.")
        elif method == "DELETE":
            del self.store[path]
        else:
            return self.store[path][0], {"ETag": self.store[path][1]}
        return "", {}

    def events(self, start, end):
        window = [datetime.fromisoformat(s).replace(tzinfo=ics.LOCAL) for s in (start, end)]
        out = []
        for href, (text, etag) in self.store.items():
            entry = next(c for c in self._calendars if href.startswith(c["href"]))
            out += [self._describe(entry, href, etag, i) for i in ics.instances(text, *window)]
        return sorted(out, key=lambda e: (e["start"][:10], not e["allDay"], e["start"], e["title"]))


class DemoLife:
    """Made-up notes, kept in memory."""
    pages = {
        "Me": ("topic", {}, [("Learning to juggle", "2026-11-02"), ("Wants to visit Iceland", "2026-12-01")]),
        "Mina Park": ("person", {"relation": "friend", "birthday": "2011-05-14", "aliases": "Min"},
                      [("Plays the cello", "2026-10-20"), ("Likes noodles, not spicy", "2026-11-18"), ("Lent me The Lighthouse Keeper", "2026-12-12")]),
        "Jae Lin": ("person", {"relation": "friend"}, [("Goes hiking with [[places]] in mind", "2026-12-03")]),
        "Theo Marsh": ("person", {"relation": "bandmate"}, [("Plays bass in the band with Mina", "2026-09-30")]),
        "Places": ("topic", {}, [("The noodle place near the station is the best one", "2026-12-20")]),
        "Events": ("topic", {}, [("Band show at the harbor on January 16", "2026-12-15")]),
    }
    before = None

    def _find(self, name):
        for title, page in self.pages.items():
            if name.lower() in (title.lower(), title.split()[0].lower(), page[1].get("aliases", "").lower()):
                return title
        raise PigeonError(f"nobody called {name} yet")

    def _change(self, title, page):
        DemoLife.before = dict(self.pages)
        DemoLife.pages = {**self.pages, title: page}

    def list(self):
        rows = [{"name": n, "kind": k, "count": len(facts), "relation": f.get("relation", ""), "aliases": f.get("aliases", "")} for n, (k, f, facts) in self.pages.items()]
        return sorted(rows, key=lambda r: (r["kind"] != "person", r["name"]))

    def show(self, name):
        title = self._find(name)
        kind, fields, facts = self.pages[title]
        first = title.split()[0]
        return {"name": title, "kind": kind, "fields": fields, "facts": [{"text": t, "date": d, "source": "chat"} for t, d in facts],
                "mentions": [{"name": n, "text": t} for n, page in self.pages.items() if n != title for t, _ in page[2] if first in t or f"[[{title.lower()}]]" in t]}

    def search(self, text):
        words = text.lower().split()
        return [{"name": n, "kind": k, "text": t, "date": d, "source": "chat"} for n, (k, _, facts) in self.pages.items() for t, d in facts if all(w in (n + t).lower() for w in words)]

    def soon(self, days=60):
        return [{"name": "Events", "text": "Band show at the harbor", "date": (date.today() + timedelta(days=25)).isoformat(), "days": 25}]

    def add(self, name, fact, source=""):
        try:
            title = self._find(name)
        except PigeonError:
            title = name
        kind, fields, facts = self.pages.get(title, ("person", {}, []))
        self._change(title, (kind, fields, [*facts, (fact, date.today().isoformat())]))
        return {"said": f"Saved to {title}."}

    def fix(self, name, old, new):
        title = self._find(name)
        kind, fields, facts = self.pages[title]
        self._change(title, (kind, fields, [(new if t == old else t, d) for t, d in facts]))
        return self.show(title)

    def set(self, name, key, value):
        title = self._find(name)
        kind, fields, facts = self.pages[title]
        self._change(title, (kind, {**fields, key: value}, facts))
        return self.show(title)

    def forget(self, name, text):
        title = self._find(name)
        kind, fields, facts = self.pages[title]
        self._change(title, (kind, {k: v for k, v in fields.items() if f"{k}: {v}" != text}, [f for f in facts if f[0] != text]))
        return self.show(title)

    def undo(self):
        if self.before is None:
            raise PigeonError("nothing to undo")
        DemoLife.pages, DemoLife.before = self.before, None
        return {"said": "Undid the last change."}
