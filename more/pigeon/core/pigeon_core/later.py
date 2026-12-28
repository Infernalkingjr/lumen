"""Snoozed emails, and reminders for when nobody answered.

Both live only in a file on this computer. Gmail is never told, so nothing
moves there and other devices don't know. Every check compares the clock with
the time that was picked, so what came due while Pigeon was closed is simply
there the next time it opens.

A plan is one of two kinds: "snooze" keeps a conversation out of the inbox
until its time, "reply" brings an email back if no answer has come by then.
Once back, it stays on top of the inbox until it's dealt with.
"""
import json
import re
import sqlite3
import time
from datetime import datetime

from . import ics, sorter
from .account import PigeonError

ROW = ("subject", "people", "date", "stamp", "count", "unread", "starred", "attachment", "newest", "address", "tag")
FIELDS = ("id", "thread", "kind", "until", "since", "message", "checked", "back", "told", "row")
YEARS = 2 * 366 * 86400


def now():
    return time.time()


def moment(text):
    """A time as the window or a terminal writes it, such as 2027-01-05T08:00."""
    try:
        when = datetime.fromisoformat(str(text))
        return (when if when.tzinfo else when.replace(tzinfo=ics.LOCAL)).timestamp()
    except ValueError:
        raise PigeonError("That date or time doesn't look right.") from None


def local(stamp):
    return datetime.fromtimestamp(stamp, ics.LOCAL).strftime("%Y-%m-%dT%H:%M")


class Book:
    """The file itself, open for as long as a with block."""

    def __enter__(self):
        sorter.DATA.mkdir(parents=True, exist_ok=True, mode=0o700)
        path = sorter.DATA / "later.sqlite"
        self.db = sqlite3.connect(path, timeout=20)
        path.chmod(0o600)
        self.db.execute("CREATE TABLE IF NOT EXISTS plans(id INTEGER PRIMARY KEY AUTOINCREMENT, thread TEXT, kind TEXT, until REAL, since REAL,"
                        " message TEXT, checked REAL DEFAULT 0, back INTEGER DEFAULT 0, told INTEGER DEFAULT 0, row TEXT)")
        return self

    def __exit__(self, kind, *_):
        if kind is None:
            self.db.commit()
        self.db.close()

    def all(self):
        rows = self.db.execute(f"SELECT {', '.join(FIELDS)} FROM plans ORDER BY until").fetchall()
        return [{**dict(zip(FIELDS, r)), "row": json.loads(r[-1])} for r in rows]

    def put(self, plan):
        plan = {"checked": 0, "back": 0, "told": 0, "message": "", "id": None, **plan}
        done = self.db.execute(f"INSERT OR REPLACE INTO plans({', '.join(FIELDS)}) VALUES({', '.join('?' * len(FIELDS))})",
                               [json.dumps(plan[f]) if f == "row" else plan[f] for f in FIELDS])
        return done.lastrowid

    def drop(self, ids):
        self.db.executemany("DELETE FROM plans WHERE id=?", [(int(i),) for i in ids])


def plans():
    with Book() as book:
        return book.all()


def change(plan, **new):
    """Update a plan, unless it was taken away meanwhile."""
    plan.update(new)
    with Book() as book:
        book.db.executemany(f"UPDATE plans SET {', '.join(k + '=?' for k in new)} WHERE id=?",
                            [[json.dumps(v) if k == "row" else v for k, v in new.items()] + [plan["id"]]])


def drop(*ids):
    with Book() as book:
        book.drop(ids)


def kept(row):
    row = {k: row[k] for k in ROW if k in row}
    if not isinstance(row.get("people"), list) or not isinstance(row.get("stamp"), (int, float)):
        raise PigeonError("That isn't a conversation.")
    return {"count": 1, "unread": False, "starred": False, "attachment": False, "newest": "", "address": "", "tag": "", "subject": "", "date": local(row["stamp"]), **row}


def snooze(thread, row, until):
    """Keep a conversation out of the inbox until then."""
    until = moment(until)
    if not re.fullmatch(r"\d+", str(thread)):
        raise PigeonError("That isn't a conversation.")
    if not now() < until < now() + YEARS:
        raise PigeonError("Pick a time that's still to come.")
    row = kept(row)
    with Book() as book:
        old = [p for p in book.all() if p["thread"] == str(thread) and (p["kind"] == "snooze" or p["back"])]
        book.drop(p["id"] for p in old)
        made = book.put({"thread": str(thread), "kind": "snooze", "until": until, "since": row["stamp"], "row": row})
    return {"id": made, "until": local(until), "was": old}


def remind(message, row, days, thread=""):
    """Bring a sent email back if nobody has answered it after that many days."""
    if not re.fullmatch(r"<[^<>\s]+>", str(message)) or thread and not re.fullmatch(r"\d+", str(thread)):
        raise PigeonError("That isn't a message.")
    if isinstance(days, bool) or not isinstance(days, (int, float)) or not 0 < days <= 365:
        raise PigeonError("Pick a time that's still to come.")
    until = now() + days * 86400
    with Book() as book:
        old = [p for p in book.all() if p["message"] == message]
        book.drop(p["id"] for p in old)
        made = book.put({"thread": str(thread), "kind": "reply", "until": until, "since": row["stamp"], "message": message, "row": kept(row)})
    return {"id": made, "until": local(until), "was": old}


def finish(thread, to):
    """The conversation was archived or thrown away here, so it needn't come back. Returns what to keep for undo."""
    if to not in ("archive", "trash", "spam"):
        return []
    with Book() as book:
        gone = [p for p in book.all() if p["thread"] == str(thread) and (to != "archive" or p["back"] or p["kind"] == "snooze")]
        book.drop(p["id"] for p in gone)
    return gone


def patch(thread, **new):
    """Keep the saved line in step with what was changed here."""
    with Book() as book:
        for p in book.all():
            if p["thread"] == str(thread):
                book.db.execute("UPDATE plans SET row=? WHERE id=?", (json.dumps({**p["row"], **new}), p["id"]))


def asleep(found):
    return {p["thread"] for p in found if p["kind"] == "snooze" and not p["back"]}


def exempt(found):
    """Conversations the user asked to see again, whatever their tag."""
    return {p["thread"] for p in found if p["thread"] and (p["kind"] == "snooze" or p["back"])}


def shown(plan, row=None):
    return {**plan["row"], **(row or {}), "thread": plan["thread"], "back": plan["kind"] if plan["back"] else "", "until": local(plan["until"]), "plan": plan["id"], "kind": plan["kind"]}


def arrange(rows, found, front=True):
    """Take out what's asleep, and put what's back on top."""
    sleeping = asleep(found)
    here = {r["thread"]: r for r in rows}
    top = {}
    for p in sorted((p for p in found if p["back"] and p["thread"] and p["thread"] not in sleeping), key=lambda p: -p["until"]):
        top.setdefault(p["thread"], shown(p, here.get(p["thread"])))
    rest = [r for r in rows if r["thread"] not in sleeping and (not front or r["thread"] not in top)]
    return (sorted(top.values(), key=lambda r: r["back"]) if front else []) + rest


def due():
    """Plans as they stand without asking Gmail. An unanswered email needs a look at Gmail first, so it waits."""
    return [{**p, "back": 1} if p["kind"] == "snooze" and p["until"] <= now() else p for p in plans()]


class Later:
    """What the window can ask for without waiting for Gmail."""

    snooze = staticmethod(snooze)
    remind = staticmethod(remind)

    def list(self):
        """Everything still waiting, the next one first: snoozed emails, then the ones without a reply."""
        return sorted((shown(p) for p in due() if not p["back"]), key=lambda r: r["kind"] != "snooze")

    def back(self):
        """What has come back by now, for when Gmail can't be reached."""
        return arrange([], due())

    def clear(self, ids, was=()):
        """Forget plans, and put back the ones they replaced."""
        with Book() as book:
            book.drop(ids)
            for p in was:
                self._restore(book, p)
        return {}

    def keep(self, plans):
        with Book() as book:
            for p in plans:
                self._restore(book, p)
        return {}

    @staticmethod
    def _restore(book, plan):
        if set(plan) != set(FIELDS) or plan["kind"] not in ("snooze", "reply"):
            raise PigeonError("That isn't a conversation.")
        book.put({**plan, "row": kept(plan["row"])})

    def told(self, ids):
        """The user has been told these are back."""
        with Book() as book:
            book.db.executemany("UPDATE plans SET told=1 WHERE id=?", [(int(i),) for i in ids])
        return {}
