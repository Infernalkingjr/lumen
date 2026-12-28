"""The to-do list: one file that Pigeon, the desktop widget and Relay share.

~/.config/lumen/todo.json is a list of tasks. The README describes the format.
Everything that changes it goes through here, under a lock, and fields that
Pigeon doesn't know are kept. If the file can't be read, nothing is written.
"""
import calendar
import fcntl
import hashlib
import json
import os
import re
from contextlib import contextmanager
from datetime import date, datetime, timedelta
from pathlib import Path

from .account import CACHE, PigeonError, write_private
from .quick import event, understand

LETTERS = "abcdefghjkmnpqrstuvwxyz"
SIGNS = LETTERS + "23456789"
REPEATS = ("daily", "weekdays", "weekly", "monthly", "yearly")
EVERY = re.compile(r"([1-9]\d{0,2}) (day|week|month|year)s")
UNDOS = 60


def places():
    if os.environ.get("PIGEON_DEMO"):
        return CACHE / "todo/todo.json", CACHE / "todo"
    return Path.home() / ".config/lumen/todo.json", Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "pigeon-data"


def short_id(seed, taken):
    """Four signs worked out from the text, so a task without an id gets the same one every time."""
    for n in range(10000):
        number = int.from_bytes(hashlib.sha256(f"{seed}\n{n}".encode()).digest()[:8], "big")
        found = LETTERS[number % len(LETTERS)]
        for _ in range(3):
            number //= len(SIGNS)
            found += SIGNS[number % len(SIGNS)]
        if found not in taken:
            return found
    raise PigeonError("The to-do list is too long.")


def good_due(text):
    """A date or a date with a time, the way it's written in the file, or ""."""
    text = str(text or "").strip().replace(" ", "T")
    try:
        if re.fullmatch(r"\d{4}-\d\d-\d\d", text):
            return date.fromisoformat(text).isoformat()
        if re.match(r"\d{4}-\d\d-\d\dT\d\d:\d\d", text):
            when = datetime.fromisoformat(text)
            return (when.astimezone() if when.tzinfo else when).strftime("%Y-%m-%dT%H:%M")
    except ValueError:
        pass
    return ""


def read_due(text, now=None):
    """What --due and the window accept: 2026-12-25, 2026-12-25T17:00, or words such as: friday 5pm."""
    text = str(text or "").strip()
    if not text or good_due(text):
        return good_due(text)
    found = understand("x " + text, now)
    if not found["due"] or found["repeat"] or found["text"] != "x":
        raise PigeonError(f"\"{text}\" isn't a date Pigeon knows. Try 2026-12-25, 2026-12-25T17:00 or: friday 5pm")
    return found["due"]


def read_repeat(text):
    text = re.sub(r"\s+", " ", str(text or "")).strip().lower()
    if text in ("", "never", "none"):
        return ""
    if text in REPEATS or EVERY.fullmatch(text):
        return text
    found = understand("x every " + text.removeprefix("every "))["repeat"]
    if not found:
        raise PigeonError(f"\"{text}\" isn't a repeat Pigeon knows. Use daily, weekdays, weekly, monthly, yearly or such as: 2 weeks")
    return found


def after(due, repeat, now, day=0):
    """The next time a repeating task is due: one step on, and never in the past."""
    timed, when = "T" in due, datetime.fromisoformat(due)
    m = EVERY.fullmatch(repeat)
    n, unit = (int(m[1]), m[2]) if m else (1, {"daily": "day", "weekdays": "day", "weekly": "week", "monthly": "month", "yearly": "year"}[repeat])
    day, start, step = day or when.day, when, 0
    late = lambda w: w <= now if timed else w.date() <= now.date()
    while True:
        step += n
        if unit in ("day", "week"):
            when = start + timedelta(days=step * (7 if unit == "week" else 1))
        else:
            months = start.month - 1 + step * (12 if unit == "year" else 1)
            year, month = start.year + months // 12, months % 12 + 1
            # The 31st becomes the 28th in February, and the 31st again in March.
            when = start.replace(year=year, month=month, day=min(day, calendar.monthrange(year, month)[1]))
        if late(when) or repeat == "weekdays" and when.weekday() > 4:
            continue
        return when.strftime("%Y-%m-%dT%H:%M" if timed else "%Y-%m-%d")


def group(task, now=None):
    now = now or datetime.now()
    due = task["due"]
    if not due:
        return "anytime"
    today = now.strftime("%Y-%m-%d")
    if due[:10] < today or "T" in due and due < now.strftime("%Y-%m-%dT%H:%M"):
        return "overdue"
    return "today" if due[:10] == today else "upcoming"


def line(text, most=500):
    return re.sub(r"[\s\x00-\x1f\x7f]+", " ", str(text or "")).strip()[:most]


def is_task(entry):
    return isinstance(entry, dict) and isinstance(entry.get("text"), str) and bool(entry["text"].strip())


def view(entry, now=None):
    """A task with every field there and usable, whatever is in the file. Unknown fields come along."""
    steps = entry.get("steps") if isinstance(entry.get("steps"), list) else []
    words = {k: entry[k] if isinstance(entry.get(k), str) else "" for k in ("list", "notes", "repeat", "made", "doneAt", "mail")}
    remind = entry.get("remind")
    task = {**entry, **words, "done": entry.get("done") is True, "due": good_due(entry.get("due")),
            "steps": [{**s, "text": s["text"], "done": s.get("done") is True} for s in steps if isinstance(s, dict) and isinstance(s.get("text"), str)],
            "remind": remind if remind is False or isinstance(remind, int) and remind is not True and remind >= 0 else None}
    task["group"] = "done" if task["done"] else group(task, now)
    return task


class Todo:
    def __init__(self, now=datetime.now):
        self.path, self.data = places()
        self.now = now

    # The file ------------------------------------------------------------

    def _copy(self):
        try:
            found = json.loads((self.data / "todo-last.json").read_text())
            return found if isinstance(found, list) else []
        except (OSError, ValueError):
            return []

    def _load(self):
        try:
            raw = json.loads(self.path.read_text(encoding="utf-8-sig"))
        except FileNotFoundError:
            return []
        except (OSError, ValueError) as error:
            kept = f" Pigeon's last copy is {self.data / 'todo-last.json'}." if (self.data / "todo-last.json").exists() else ""
            reason = f"line {error.lineno}: {error.msg}" if isinstance(error, json.JSONDecodeError) else getattr(error, "strerror", None) or "it isn't text"
            raise PigeonError(f"The to-do list can't be read, so nothing was changed. Look at {self.path} ({reason}).{kept}") from None
        if not isinstance(raw, list):
            raise PigeonError(f"The to-do list can't be read, so nothing was changed. {self.path} isn't a list.")
        taken = {}
        for i, entry in enumerate(raw):
            if is_task(entry) and isinstance(entry.get("id"), str) and re.fullmatch(r"[\w-]{1,40}", entry["id"]):
                taken.setdefault(entry["id"], i)
        # A program that only knows text and done may have written the list. What it dropped comes back from the last copy.
        lost = {}
        if any(is_task(e) and "id" not in e for e in raw):
            for old in self._copy():
                if is_task(old) and old.get("id") not in taken:
                    lost.setdefault(old["text"][:200], []).append(old)
        for i, entry in enumerate(raw):
            if not is_task(entry) or taken.get(entry.get("id") if isinstance(entry.get("id"), str) else None) == i:
                continue
            old = lost.get(entry["text"][:200]) if "id" not in entry else None
            entry = {**old.pop(0), **entry} if old else {"id": "", **entry}
            if not entry["id"] or entry["id"] in taken:
                entry["id"] = short_id(entry["text"], taken)
            taken[entry["id"]] = i
            raw[i] = entry
        return raw

    @contextmanager
    def _change(self, what):
        """Read, change and write under the lock. What was there before goes in the undo list."""
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self.data.mkdir(parents=True, exist_ok=True, mode=0o700)
        with open(self.path.parent / ".todo.lock", "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            raw = self._load()
            before = json.loads(json.dumps(raw))
            done = {}
            yield raw, done
            self._write(raw)
            if what:
                done["undo"] = self._remember(what, before, raw)

    def _write(self, raw):
        text = (json.dumps(raw, ensure_ascii=False, indent=2) + "\n").encode()
        write_private(self.path.resolve(), text)  # A link to a dotfiles folder stays a link.
        write_private(self.data / "todo-last.json", text)

    def _undos(self):
        try:
            return json.loads((self.data / "todo-undo.json").read_text())
        except (OSError, ValueError):
            return []

    def _remember(self, what, before, now):
        old = {e["id"]: (i, e) for i, e in enumerate(before) if is_task(e)}
        new = {e["id"]: (i, e) for i, e in enumerate(now) if is_task(e)}
        changes = []
        for id in [*old, *[n for n in new if n not in old]]:
            was, now_is = old.get(id), new.get(id)
            if not was or not now_is or was[1] != now_is[1] or what == "move" and was[0] != now_is[0]:
                changes.append({"id": id, "at": was[0] if was else None, "was": was and was[1], "now": now_is and now_is[1]})
        order = [e["id"] for e in before if is_task(e)] if what == "move" else None
        undos = self._undos()
        number = max((u["n"] for u in undos), default=0) + 1
        write_private(self.data / "todo-undo.json", json.dumps([*undos, {"n": number, "what": what, "changes": changes, "order": order}][-UNDOS:], ensure_ascii=False).encode())
        return number

    @staticmethod
    def _find(raw, id):
        for i, entry in enumerate(raw):
            if is_task(entry) and entry["id"] == str(id).strip():
                return i
        raise PigeonError(f"There's no task {id}. See: pigeon todo --all")

    def _view(self, entry):
        return view(entry, self.now())

    # Reading. Never writes ----------------------------------------------

    def list(self, everything=True, name=""):
        """Every task in the order of the file."""
        found = [self._view(e) for e in self._load() if is_task(e)]
        return [t for t in found if (everything or not t["done"]) and (not name or t["list"].lower() == name.strip().lower())]

    def open(self, name=""):
        """What's left to do: late and today first, then what's coming, then the rest."""
        rank = {"overdue": 0, "today": 1, "upcoming": 2, "anytime": 3}
        return sorted(self.list(False, name), key=lambda t: (rank[t["group"]], t["due"][:10], t["due"][10:] or "~"))

    def lists(self):
        found = {}
        for t in self.list():
            if t["list"]:
                row = found.setdefault(t["list"].lower(), {"name": t["list"], "open": 0, "done": 0})
                row["done" if t["done"] else "open"] += 1
        return list(found.values())

    def understand(self, text):
        return understand(text, self.now(), [x["name"] for x in self.lists()])

    def read_event(self, text, day):
        """The same words as an event for the calendar. day is the one chosen there."""
        try:
            return event(text, datetime.strptime(str(day), "%Y-%m-%d").strftime("%Y-%m-%d"), self.now())
        except ValueError:
            raise PigeonError("That date or time doesn't look right.") from None

    def everything(self):
        """For the window."""
        return {"tasks": self.list(), "lists": self.lists(), "path": str(self.path)}

    # Changing -----------------------------------------------------------

    def _set(self, entry, given):
        """Puts checked values in a task. An empty one takes the field away."""
        new = {}
        for name, value in given.items():
            if value is None:
                continue
            if name == "text":
                new["text"] = line(value)
                if not new["text"]:
                    raise PigeonError("Say what to do.")
            elif name == "due":
                new["due"] = read_due(value, self.now())
            elif name == "repeat":
                new["repeat"] = read_repeat(value)
            elif name == "list":
                new["list"] = line(value, 60)
            elif name == "mail":
                new["mail"] = line(value, 200)
            elif name == "notes":
                new["notes"] = str(value).strip()[:20000]
            elif name == "steps":
                old = {s.get("text"): s for s in entry.get("steps") or [] if isinstance(s, dict)}
                new["steps"] = [{**old.get(line(s["text"]), {}), "text": line(s["text"]), "done": s.get("done") is True} for s in value if line(s.get("text"))]
            elif name == "remind":
                if value in ("", "default"):
                    new["remind"] = None
                elif value is False or value == "off":
                    new["remind"] = False
                elif str(value).isdigit() and int(value) <= 60 * 24 * 60:
                    new["remind"] = int(value)
                else:
                    raise PigeonError("A reminder is a number of minutes before, or off.")
        if "due" in new and new["due"] != entry.get("due"):
            entry.pop("day", None)
            entry.pop("was", None)
        for name, value in new.items():
            if value in ("", None, []) and value is not False and value != 0 or value is None:
                entry.pop(name, None)
            else:
                entry[name] = value
        if entry.get("repeat") and not good_due(entry.get("due")):
            entry["due"] = self.now().strftime("%Y-%m-%d")

    def add(self, text, due=None, list=None, repeat=None, notes=None, steps=None, remind=None, mail=None, quick=True):
        """A new task. With quick, a date, repeat or #list is read from the text unless it's given."""
        text = line(text)
        if quick and text and not due and not repeat:
            found = self.understand(text)
            text, due, repeat, list = found["text"], found["due"], found["repeat"], list or found["list"]
        with self._change("add") as (raw, done):
            entry = {"id": "", "text": "", "done": False}
            self._set(entry, dict(text=text, due=due, list=list, repeat=repeat, notes=notes, steps=steps, remind=remind, mail=mail))
            entry["made"] = self.now().strftime("%Y-%m-%dT%H:%M")
            used = {e["id"] for e in raw if is_task(e)} | {c["id"] for u in self._undos() for c in u["changes"]}
            entry["id"] = short_id(f"{entry['text']} {self.now().isoformat()}", used)
            raw.append(entry)
            done["task"] = self._view(entry)
        return done

    def edit(self, id, **given):
        with self._change("edit") as (raw, done):
            entry = raw[self._find(raw, id)]
            self._set(entry, given)
            done["task"] = self._view(entry)
        return done

    def tick(self, id, on=True, step=None):
        """Done, or not after all. A repeating task moves on to its next day instead. step is one of its steps, from 1."""
        now = self.now()
        with self._change("done" if on else "undone") as (raw, done):
            entry = raw[self._find(raw, id)]
            repeat, due = entry.get("repeat"), good_due(entry.get("due"))
            if step is not None:
                steps = [s for s in entry.get("steps") or [] if isinstance(s, dict) and isinstance(s.get("text"), str)]
                if not 1 <= int(step) <= len(steps):
                    raise PigeonError(f"That task has no step {step}.")
                steps[int(step) - 1]["done"] = bool(on)
            elif on and due and isinstance(repeat, str) and (repeat in REPEATS or EVERY.fullmatch(repeat)):
                if not isinstance(entry.get("day"), int) or not 1 <= entry["day"] <= 31:
                    entry["day"] = int(due[8:10])
                entry.update(was=due, due=after(due, repeat, now, entry["day"]), done=False, doneAt=now.strftime("%Y-%m-%dT%H:%M"))
                for s in entry.get("steps") or []:
                    if isinstance(s, dict):
                        s["done"] = False
            elif on:
                if entry.get("done") is not True:
                    entry.update(done=True, doneAt=now.strftime("%Y-%m-%dT%H:%M"))
            else:
                if entry.get("done") is not True and good_due(entry.get("was")):
                    entry["due"] = entry.pop("was")
                entry["done"] = False
                entry.pop("doneAt", None)
            done["task"] = self._view(entry)
        return done

    def remove(self, ids):
        with self._change("rm") as (raw, done):
            gone = [self._find(raw, id) for id in ([ids] if isinstance(ids, str) else ids)]
            done["removed"] = [self._view(raw[i]) for i in sorted(set(gone))]
            raw[:] = [e for i, e in enumerate(raw) if i not in gone]
        return done

    def clear(self, name=""):
        """Takes away everything that's done, in one list or in all."""
        ids = [t["id"] for t in self.list(True, name) if t["done"]]
        return self.remove(ids) if ids else {"removed": []}

    def move(self, id, before=""):
        """In front of another task, or to the end."""
        with self._change("move") as (raw, done):
            entry = raw[self._find(raw, id)]
            if before and before != id:
                self._find(raw, before)
            if before != id:
                raw.remove(entry)
                raw.insert(self._find(raw, before) if before else len(raw), entry)
            done["task"] = self._view(entry)
        return done

    def rename(self, old, new):
        """A list's name. Empty takes its tasks out of the list."""
        if old.strip().lower() not in [x["name"].lower() for x in self.lists()]:
            raise PigeonError(f"There's no list called {old}.")
        with self._change("edit") as (raw, done):
            for entry in raw:
                if is_task(entry) and str(entry.get("list") or "").lower() == old.strip().lower():
                    self._set(entry, {"list": new})
        return done

    def undo(self, number=None):
        """Takes back one change, the last one if no number is given. Later changes to other tasks or fields stay."""
        with self._change("") as (raw, done):
            undos = self._undos()
            last = next((u for u in reversed(undos) if number is None or u["n"] == number), None)
            if not last:
                raise PigeonError("There's nothing to undo.")
            for c in sorted(last["changes"], key=lambda c: c["at"] if c["at"] is not None else -1):
                at = next((i for i, e in enumerate(raw) if is_task(e) and e["id"] == c["id"]), None)
                if c["was"] is None:
                    if at is not None:
                        raw.pop(at)
                elif c["now"] is None:
                    if at is None:
                        raw.insert(min(c["at"], len(raw)), c["was"])
                elif at is not None:
                    for name in {*c["was"], *c["now"]}:
                        if c["was"].get(name) != c["now"].get(name):
                            if name in c["was"]:
                                raw[at][name] = c["was"][name]
                            else:
                                raw[at].pop(name, None)
            if last["order"]:
                rank = {id: i for i, id in enumerate(last["order"])}
                spots = [i for i, e in enumerate(raw) if is_task(e) and e["id"] in rank]
                for i, entry in zip(spots, sorted((raw[i] for i in spots), key=lambda e: rank[e["id"]])):
                    raw[i] = entry
            done["undone"] = last["what"]
            self._write(raw)
            write_private(self.data / "todo-undo.json", json.dumps([u for u in undos if u is not last], ensure_ascii=False).encode())
        return done
