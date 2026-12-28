"""Pigeon's own mail, calendar and Drive, so an AI finds everything in one place."""
from datetime import date, timedelta

from ..account import ADDRESS, PigeonError
from .base import Connector, action


class Mail(Connector):
    id, name, icon = "mail", "Gmail", "mail"
    about = "Read and search your email. Sending stays in Pigeon."

    def connected(self):
        return ADDRESS.exists(), "" if ADDRESS.exists() else "Sign in on the Mail page."

    def _mail(self):
        from ..server import backends
        return backends()[0]()

    @staticmethod
    def _rows(found, limit):
        return [{k: t[k] for k in ("thread", "subject", "people", "date", "unread", "count")} for t in found["threads"][:max(1, min(limit, 50))]]

    @action("Newest emails in the inbox", limit="how many")
    def inbox(self, limit: int = 20):
        return self._rows(self._mail().list("inbox"), limit)

    @action("Search all mail with Gmail's search words", query="such as from:mom is:unread", limit="how many")
    def search(self, query: str, limit: int = 20):
        return self._rows(self._mail().list("inbox", query), limit)

    @action("Read one conversation. It stays unread", thread="the thread from inbox or search")
    def read(self, thread: str):
        found = self._mail().thread(thread)
        return {"subject": found["subject"], "messages": [{"from": m["from"], "to": m["to"], "date": m["date"], "text": m["text"][:20000],
                                                          "attachments": [a["name"] for a in m["attachments"]]} for m in found["messages"]]}


class Calendar(Connector):
    id, name, icon = "calendar", "Google Calendar", "calendar_month"
    about = "See what's planned, and add events if you allow it."

    def connected(self):
        return ADDRESS.exists(), "" if ADDRESS.exists() else "Sign in on the Mail page."

    def _cal(self):
        from ..server import backends
        return backends()[1]()

    @action("What's planned", start="first day, YYYY-MM-DD; today if left out", days="how many days")
    def events(self, start: str = "", days: int = 14):
        try:
            first = date.fromisoformat(start) if start else date.today()
        except ValueError:
            raise PigeonError("Write the day as YYYY-MM-DD.") from None
        found = self._cal().events(first.isoformat(), (first + timedelta(days=max(1, min(days, 366)))).isoformat())
        return [{k: e[k] for k in ("title", "start", "end", "allDay", "location", "notes", "calendar", "repeats")} for e in found]

    @action("Names of the calendars")
    def calendars(self):
        return [{k: c[k] for k in ("name", "editable", "primary")} for c in self._cal().calendars()]

    @action("Add an event. Others see it if the calendar is shared", write=True, title="what it is", start="2027-01-05T15:00, or just the day for all day",
            end="when it ends", location="where", notes="anything else", calendar="which calendar; the main one if left out")
    def add(self, title: str, start: str, end: str = "", location: str = "", notes: str = "", calendar: str = ""):
        made = self._cal().add(title, start, end, "T" not in start, location, notes, "", calendar)
        return {k: made[k] for k in ("title", "start", "end", "calendar")}


class Drive(Connector):
    id, name, icon = "drive", "Google Drive", "cloud"
    about = "See the files you uploaded from this computer."

    def connected(self):
        from .store import program
        return bool(program("rclone")), "" if program("rclone") else "Drive needs rclone."

    @action("Files uploaded from this computer")
    def files(self):
        from ..server import make_drive
        return [{k: f[k] for k in ("name", "size", "date", "type", "shared")} for f in make_drive().list()["files"]]
