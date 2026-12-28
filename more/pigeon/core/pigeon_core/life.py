"""The Life notes: people, topics and facts, through the `life` command.

Pigeon never touches the note files. `life` checks what is saved and keeps the
history, so a mistake can be taken back.
"""
import json
import os
import re
import subprocess
from pathlib import Path

from .account import PigeonError, plain_env


def program():
    return os.environ.get("PIGEON_LIFE") or str(Path.home() / ".local/bin/life")


def lines(value):
    return value if isinstance(value, list) else []


class Life:
    def _run(self, *args):
        try:
            done = subprocess.run([program(), *args], capture_output=True, text=True, timeout=30, env=plain_env())
        except FileNotFoundError:
            raise PigeonError("The life command isn't installed.") from None
        except (OSError, subprocess.TimeoutExpired):
            raise PigeonError("The life command isn't answering.") from None
        if done.returncode:
            words = done.stderr.strip()
            if "usage:" in words:
                raise PigeonError("The life command is too old for this. Update it.")
            raise PigeonError(re.sub(r"^life: ", "", words.splitlines()[-1] if words else "The life command stopped."))
        return done.stdout

    def _read(self, *args):
        try:
            return json.loads(self._run(*args, "--json"))
        except ValueError:
            raise PigeonError("The life command sent something Pigeon can't read.") from None

    def list(self):
        rows = [{"name": r["name"], "kind": r.get("kind") or "topic", "count": r.get("count", 0), "relation": r.get("relation") or "",
                 "aliases": ", ".join(lines(r.get("aliases")))} for r in lines(self._read("list"))]
        return sorted(rows, key=lambda r: (r["kind"] != "person", r["name"].lower()))

    def show(self, name):
        found = self._read("show", self._name(name))
        facts = [{"text": f.get("text", ""), "date": f.get("date") or "", "source": f.get("source") or ""} for f in lines(found.get("facts"))]
        return {"name": found["name"], "kind": found.get("kind") or "topic", "fields": found.get("fields") or {}, "facts": facts,
                "mentions": [{"name": m.get("name", ""), "text": m.get("text", "")} for m in lines(found.get("mentions"))]}

    def soon(self, days=60):
        """Birthdays and dates coming up."""
        return [{"name": r["name"], "text": r["text"], "date": r["date"], "days": r["days"]} for r in lines(self._read("soon", str(int(days))))]

    def search(self, text):
        words = str(text).split()
        if not words:
            return []
        if any(w.startswith("-") for w in words):
            words = [w.lstrip("-") for w in words if w.lstrip("-")]
        return [{"name": r["name"], "kind": r.get("kind") or "topic", "text": r.get("text") or r.get("line") or "", "date": r.get("date") or "",
                 "source": r.get("source") or ""} for r in lines(self._read("search", *words))] if words else []

    @staticmethod
    def _name(name):
        name = re.sub(r"\s+", " ", str(name)).strip()
        if not name or name.startswith("-") or len(name) > 60:
            raise PigeonError("That isn't a name.")
        return name

    @staticmethod
    def _fact(text):
        text = re.sub(r"\s+", " ", str(text)).strip()
        if not text:
            raise PigeonError("Write the fact first.")
        return text

    def add(self, name, fact, source="pigeon"):
        said = self._run("add", "--from", source, "--", self._name(name), self._fact(fact)).strip()
        return {"said": said}

    def _only(self, name, text):
        """`life forget` drops every line with the words in it, so make sure that's one line."""
        page = self.show(name)
        every = [f["text"] for f in page["facts"]] + [f"{k}: {v}" for k, v in page["fields"].items()]
        if text not in every:
            raise PigeonError("That fact isn't there anymore.")
        if sum(text.lower() in e.lower() for e in every) > 1:
            raise PigeonError("Another fact has the same words in it, so this one can't be changed on its own. Edit the note file instead.")
        return page["name"]

    def fix(self, name, old, new):
        """Correct one fact. Its date stays."""
        self._run("fix", "--", self._name(name), old, self._fact(new))
        return self.show(name)

    def set(self, name, key, value):
        """A detail such as a birthday."""
        self._run("set", "--", self._name(name), key, self._fact(value))
        return self.show(name)

    def forget(self, name, text):
        name = self._only(self._name(name), text)
        self._run("forget", "--", name, text)
        return self.show(name)

    def undo(self):
        return {"said": self._run("undo").strip()}
