"""One search over everything of the user's: mail, calendar, to-do list, Life notes and picked folders.

Searching only reads. Nothing is marked as read, saved or changed.
"""
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import date, timedelta

from .account import PigeonError
from .server import backends, make_life

KEEP_EVENTS = 300  # Seconds the calendar is kept between searches.
REFUSED = 60       # Seconds without another try after Google refused the sign-in.


class Everywhere:
    """Keeps its connections between searches, so typing doesn't sign in again for every letter."""

    def __init__(self, make_mail, make_calendar, links=None):
        self._make = {"mail": make_mail, "calendar": make_calendar, "life": make_life, "links": self._links}
        self._made = {"links": links} if links else {}
        self._events, self._read_at = None, 0
        self._refused, self._refused_at = None, 0

    @staticmethod
    def _links():
        from .connectors import make_connections
        return make_connections()

    def _get(self, name):
        if name not in self._made:
            self._made[name] = self._make[name]()
        return self._made[name]

    # Each place gets the text, its words in small letters, and how many to give.

    def _life(self, text, words, limit):
        return [{"title": f"{r['name']}: {r['text']}", "detail": r["date"], "id": r["name"]} for r in self._get("life").search(text)[:limit]]

    def _todo(self, text, words, limit):
        from .cli import due_words
        from .todo import Todo
        found = [t for t in Todo().list() if all(w in f"{t['text']} {t['notes']} {t['list']} {' '.join(s['text'] for s in t['steps'])}".lower() for w in words)]
        found.sort(key=lambda t: t["done"])
        return [{"title": t["text"], "detail": "done" if t["done"] else due_words(t["due"], t["repeat"]), "id": t["id"]} for t in found[:limit]]

    def _files(self, text, words, limit):
        c = self._get("links").get("files")
        if not c.connected()[0] or c.setting("off", False):
            return []

        def path(name):
            try:
                return str(c.place(name))
            except PigeonError:
                return ""
        return [{"title": r["file"], "detail": r["line"], "id": r["file"], "path": path(r["file"])} for r in c.run("search", {"words": text, "limit": limit})]

    def _mail(self, text, words, limit):
        if self._refused and time.monotonic() - self._refused_at < REFUSED:
            raise self._refused  # Trying again with every few letters could lock the account.
        self._refused = None
        try:
            return [{"title": t["subject"], "detail": ", ".join(t["people"]) + ", " + t["date"][:10], "id": t["thread"]} for t in self._get("mail").list("inbox", text)["threads"][:limit]]
        except PigeonError as error:
            if error.kind == "signin":
                self._refused, self._refused_at = error, time.monotonic()
            raise

    def _calendar(self, text, words, limit):
        today = date.today()
        if self._events is None or time.monotonic() - self._read_at > KEEP_EVENTS:
            self._events = self._get("calendar").events((today - timedelta(days=60)).isoformat(), (today + timedelta(days=365)).isoformat())
            self._read_at = time.monotonic()
        rows = [e for e in self._events if all(w in f"{e['title']} {e['location']} {e['notes']}".lower() for w in words)]
        # What's coming first, then what's past.
        rows.sort(key=lambda e: (e["start"] < today.isoformat(), e["start"]))
        seen, out = set(), []
        for e in rows:
            if (e["href"], e["title"]) not in seen:  # One line for something that repeats.
                seen.add((e["href"], e["title"]))
                out.append({"title": e["title"], "detail": e["start"].replace("T", " "), "id": e["id"], "allDay": e["allDay"]})
        return out[:limit]

    def look(self, text, limit, names):
        text = str(text)
        words = text.lower().split()
        if not words:
            raise PigeonError("Say what to look for.")
        limit = max(1, min(limit, 50))
        jobs = {"Life notes": self._life, "Mail": self._mail, "Calendar": self._calendar, "To-do": self._todo, "Files": self._files}
        places, problems = [], []
        with ThreadPoolExecutor(len(names)) as pool:
            for name, job in [(n, pool.submit(jobs[n], text, words, limit)) for n in names]:
                try:
                    places.append({"name": name, "found": job.result()})
                except PigeonError as error:  # One place being down must not hide the rest.
                    places.append({"name": name, "found": []})
                    problems.append({"name": name, "problem": str(error)})
        return {"places": places, "problems": problems}

    def near(self, text):
        """What's on this computer, so it answers at once."""
        return self.look(text, 6, ("Life notes", "To-do", "Files"))

    def far(self, text):
        """What has to be asked of Google."""
        return self.look(text, 6, ("Mail", "Calendar"))


def search(text, limit=10):
    return Everywhere(*backends()).look(text, limit, ("Life notes", "Mail", "Calendar", "To-do", "Files"))
