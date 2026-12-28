"""Phone calls through the phone, with the `calls` command.

Everything that knows how `calls` is spoken to is in this file. Dialing is only
for the window, after a click on a button that shows the number: the terminal
and the AI connections can't reach it. The engine behind `calls` keeps a call
going and holds what's said in a Claude call, so neither depends on Pigeon.
The format is described in ~/Projects/phone-calls.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
import threading
import time
from datetime import datetime
from pathlib import Path

from .account import CACHE, PigeonError, plain_env
from .connectors.store import program

LIVE = ("incoming", "waiting", "dialing", "ringing", "active", "held")


def bare(number):
    """A number as it's dialed: digits, and maybe a plus in front."""
    found = re.sub(r"[\s().\-\u2010-\u2015\u00a0]", "", str(number or ""))
    if not re.fullmatch(r"\+?[0-9]{3,15}", found):
        raise PigeonError("That isn't a phone number.")
    return found


def words(value, most=200):
    return re.sub(r"[\s\x00-\x1f\x7f]+", " ", str(value or "")).strip()[:most]


def moment(seconds):
    try:
        return datetime.fromtimestamp(float(seconds)).strftime("%Y-%m-%dT%H:%M")
    except (TypeError, ValueError, OverflowError, OSError):
        return ""


def dicts(value):
    return [x for x in value if isinstance(x, dict)] if isinstance(value, list) else []


def shape(raw):
    """The state from `calls watch`, with only what the window uses. Names and words come from strangers."""
    part = lambda name, inside=raw: inside[name] if isinstance(inside.get(name), dict) else {}
    phone, claude, last, asking = part("phone"), part("claude"), part("last"), part("asking")
    calls = [{"id": str(c.get("id") or ""), "state": c["state"], "incoming": c.get("direction") == "in", "name": words(c.get("name")), "number": words(c.get("number"), 40),
              "hidden": c.get("hidden") is True, "answered": c.get("answered") or 0} for c in dicts(raw.get("calls")) if c.get("state") in LIVE]
    # The one that has the line. A second caller only waits, unless they're the only one left.
    order = {"active": 0, "dialing": 1, "ringing": 1, "incoming": 2, "held": 3, "waiting": 4}
    calls.sort(key=lambda c: order[c["state"]])
    message = part("message", claude)
    return {"available": True, "following": True, "connected": phone.get("connected") is True, "connecting": phone.get("connecting") is True,
            "phone": words(phone.get("name")), "problem": words(phone.get("problem")), "call": calls[0] if calls else None, "waiting": calls[1] if len(calls) > 1 else None,
            "muted": raw.get("muted") is True, "onPhone": raw.get("audio") == "phone", "talking": str(raw.get("talking") or ""), "asking": bool(asking),
            "claude": {"call": str(claude.get("call") or ""), "over": claude.get("state") == "over", "state": str(claude.get("state") or ""), "about": str(claude.get("about") or "")[:2000],
                       "problem": words(claude.get("problem"), 400), "saved": claude.get("saved") is True,
                       "lines": [{"who": words(x.get("who"), 20), "text": words(x.get("text"), 4000)} for x in sorted(dicts(claude.get("lines")), key=lambda x: x.get("n") or 0)],
                       "message": {"who": words(message.get("who")), "text": str(message.get("text") or "")[:4000], "at": moment(message.get("when"))} if message else None} if claude else None,
            "last": {"id": str(last.get("id") or ""), "name": words(last.get("name")), "number": words(last.get("number"), 40), "incoming": last.get("direction") == "in", "result": words(last.get("result"), 20)} if last else None}


NOTHING = shape({}) | {"available": False, "following": False}


class Calls:
    def __init__(self, tell=None):
        self.tell = tell or (lambda state: None)
        self.now = dict(NOTHING)
        self.lock = threading.Lock()
        self.starting = False
        self.watcher = self.follower = None
        self.closed = threading.Event()

    # Talking to the command ----------------------------------------------

    @staticmethod
    def _command():
        """[program], its settings. The demo and the tests only ever get the made-up phone."""
        env = plain_env()
        if os.environ.get("PIGEON_DEMO") or os.environ.get("PIGEON_FAKE_CALLS"):
            env["PIGEON_FAKE_CALLS"] = os.environ.get("PIGEON_FAKE_CALLS") or str(CACHE / "calls")
            return [sys.executable, str(Path(__file__).with_name("demo_calls.py"))], env
        found = program("calls", Path.home() / ".local/bin/calls")
        return [found] if found else None, env

    def _run(self, *args, given=None, wait=20):
        command, env = self._command()
        if not command:
            raise PigeonError("Phone calls aren't set up on this computer.")
        # Started straight from this process: `calls` checks that, before it takes a click in Pigeon as the yes.
        with tempfile.TemporaryFile() as out:
            try:
                job = subprocess.Popen([*command, *args, "--json"], stdin=subprocess.PIPE if given is not None else subprocess.DEVNULL, stdout=out, stderr=subprocess.DEVNULL, env=env)
            except OSError:
                raise PigeonError("The calls command didn't start.") from None
            try:
                if given is not None:
                    with job.stdin:
                        job.stdin.write(given.encode())
            except OSError:
                pass  # It stopped early, and says why below.
            until = time.monotonic() + wait
            while job.poll() is None:
                # Closing Pigeon ends a question that's still open, never a Hang up that's on its way.
                if self.closed.is_set() and wait > 20 or time.monotonic() > until:
                    job.terminate()  # Only the question. The engine has the call, if there is one.
                    job.wait()
                    raise PigeonError("The phone took too long to answer. Look at the call before you try again.")
                time.sleep(.02)
            out.seek(0)
            try:
                answer = json.loads(out.read() or b"null")
            except ValueError:
                answer = None
            if job.returncode or isinstance(answer, dict) and answer.get("error"):
                raise PigeonError(words(answer.get("error"), 300) if isinstance(answer, dict) and answer.get("error") else "The calls command couldn't do that.")
            return answer

    # Following what happens ----------------------------------------------

    def start(self):
        """Follow the phone from now on. Safe to ask again."""
        if not self._command()[0]:
            self._set(dict(NOTHING))
        elif not self.follower:
            self.follower = threading.Thread(target=self._follow, daemon=True)
            self.follower.start()
        return self.now

    def _set(self, state):
        self.now = state
        self.tell(state)

    def _follow(self):
        pause = 1
        while not self.closed.is_set():
            command, env = self._command()
            try:
                self.watcher = subprocess.Popen([*command, "watch", "--json"], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=env, text=True)
                for line in self.watcher.stdout:
                    try:
                        raw = json.loads(line)
                    except ValueError:
                        continue
                    if isinstance(raw, dict):
                        pause = 1
                        self._set(shape(raw))
                self.watcher.wait()
            except (OSError, TypeError):
                pass
            if self.closed.is_set():
                return
            # The call may well be going on, so it stays on screen with its Hang up button.
            self._set({**self.now, "available": True, "following": False})
            self.closed.wait(pause)
            pause = min(pause * 2, 30)

    def close(self):
        """Pigeon is closing. Only the following stops; the engine keeps a call going."""
        self.closed.set()
        if self.watcher and self.watcher.poll() is None:
            self.watcher.terminate()

    # Calling ---------------------------------------------------------------

    def _begin(self, *command, given=None, second=False):
        with self.lock:
            if self.starting or self.now["call"] and not second:
                raise PigeonError("There's already a call.")
            self.starting = True
        try:
            # If `calls` can't tell that the click was Pigeon's own, it asks once more and waits a minute for it.
            answer = self._run(*command, given=given, wait=75)
            wanted = answer.get("call") if isinstance(answer, dict) else None
            until = time.monotonic() + 3  # Until it shows, so a second click finds it.
            while self.now["following"] and not self.now["call"] and (self.now["last"] or {}).get("id") != wanted and time.monotonic() < until:
                time.sleep(.02)
        finally:
            self.starting = False
        return {}

    @staticmethod
    def _same(number, shown):
        """Never a number other than the one on the button."""
        if bare(number) != bare(shown):
            raise PigeonError("The number changed. Look at it again.")
        return bare(number)

    def dial(self, number, shown):
        return self._begin("dial", self._same(number, shown))

    def claude(self, number, shown, about):
        about = str(about or "").strip()
        if not about:
            raise PigeonError("Write what the call is about.")
        if len(about) > 600:
            raise PigeonError("That's too long. 600 characters at most.")
        return self._begin("claude", self._same(number, shown), "--about", "-", given=about)

    def claude_answer(self, id):
        return self._begin("claude-answer", "--call", self._id(id), second=True)

    @staticmethod
    def _id(id):
        if not re.fullmatch(r"[A-Za-z0-9_]{1,64}", str(id)):
            raise PigeonError("That call is over.")
        return str(id)

    def _do(self, *command):
        self._run(*command)
        return {}

    # With the id of the call that was on screen, so a click never lands on another one.
    def answer(self, id):
        return self._do("answer", self._id(id))

    def decline(self, id):
        return self._do("decline", self._id(id))

    def hangup(self, id):
        return self._do("hangup", self._id(id))

    def mute(self, on):
        return self._do("mute", "on" if on else "off")

    def move(self, to):
        return self._do("to-phone" if to == "phone" else "to-laptop")

    def turn(self, claude):
        return self._do("give-back" if claude else "take-over")

    def keys(self, tones):
        if not re.fullmatch(r"[0-9*#]{1,20}", str(tones)):
            raise PigeonError("Only digits, * and # can be sent.")
        return self._do("keys", str(tones))

    def connect(self):
        return self._do("connect")

    def save(self):
        """Keeps what was said in Claude's call, and closes it."""
        path = (self._run("save") or {}).get("saved", "")
        self._run("close")
        return {"path": str(path)}

    def drop(self):
        return self._do("close")

    # People and past calls -------------------------------------------------

    def contacts(self):
        found = [{"id": str(c.get("id") or ""), "name": words(c.get("name")), "number": words(c.get("number"), 40), "fixed": c.get("source") == "life"} for c in dicts(self._run("contacts"))]
        return sorted(found, key=lambda c: (c["name"].lower(), c["number"]))

    def save_contact(self, name, number, id="", back=""):
        """`id` changes that contact. `back` puts a deleted one back as it was."""
        name = words(name, 80)
        if not name:
            raise PigeonError("Write a name.")
        if name.startswith("-"):
            raise PigeonError("Start the name with a letter.")
        wanted, number = bare(number), words(number, 40).lstrip("-. ")
        for c in self.contacts():
            if c["id"] != id and c["name"].lower() == name.lower() and re.sub(r"[^\d+]", "", c["number"]) == wanted:
                raise PigeonError("That contact is already there.")
        if id:
            self._run("contact", "edit", self._id(id), f"--name={name}", f"--number={number}")
        else:
            self._run("contact", "add", name, number, *(["--id", self._id(back)] if back else []))
        return self.contacts()

    def remove_contact(self, id):
        self._run("contact", "remove", self._id(id))
        return self.contacts()

    def history(self):
        return [{"name": words(h.get("name")), "number": words(h.get("number"), 40), "hidden": h.get("hidden") is True, "incoming": h.get("direction") == "in", "at": moment(h.get("when")),
                 "seconds": int(h.get("seconds") or 0), "result": words(h.get("result"), 20), "claude": h.get("who") == "claude"} for h in dicts(self._run("history"))]

    def clear_history(self):
        self._run("history", "--clear")
        return self.history()

    def status(self):
        """Asked once, for a terminal."""
        if not self._command()[0]:
            return dict(NOTHING)
        return shape(self._run("status") or {})
