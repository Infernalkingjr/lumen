"""Keeps the email being written on this computer, so a crash can't lose it.

Each window has its own file and holds a lock on it. The lock goes away with
the window however it ended, so a file nobody holds was left behind.
"""
import fcntl
import json
import os

from .account import write_private
from .sorter import DATA

KEYS = ("to", "cc", "bcc", "subject", "body", "reply", "attachments", "draft", "remind")


class Writing:
    def __init__(self, folder=None):
        self.folder = folder or DATA / "writing"
        self.lock = None

    def _hold(self, name):
        """The lock on one window's file, or None when that window is still open."""
        lock = open(self.folder / (name + ".lock"), "a")
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            lock.close()
            return None
        return lock

    @property
    def mine(self):
        return self.folder / f"{os.getpid()}.json"

    def keep(self, letter, sending=False):
        self.folder.mkdir(parents=True, exist_ok=True, mode=0o700)
        if self.lock is None:
            self.lock = self._hold(self.mine.stem)
        write_private(self.mine, json.dumps({"letter": {k: letter[k] for k in KEYS if k in letter}, "sending": bool(sending)}).encode())
        return {}

    def forget(self):
        self.mine.unlink(missing_ok=True)
        return {}

    def left(self):
        """The newest email a window left behind, or None. It's this window's from now on."""
        if not self.folder.is_dir():
            return None
        for path in sorted(self.folder.glob("*.json"), key=lambda p: p.stat().st_mtime, reverse=True):
            if path == self.mine and self.lock is not None:
                continue
            lock = self._hold(path.stem)
            if lock is None:
                continue
            with lock:
                try:
                    found = json.loads(path.read_text())
                    letter = found["letter"]
                except (OSError, ValueError, KeyError, TypeError):
                    path.unlink(missing_ok=True)
                    continue
                self.keep(letter, found.get("sending"))  # Safe here before it leaves there.
                if path != self.mine:
                    path.unlink(missing_ok=True)
                    path.with_suffix(".lock").unlink(missing_ok=True)
                gone = [f for f in letter.get("attachments", []) if not os.path.isfile(f)]
                letter["attachments"] = [f for f in letter.get("attachments", []) if f not in gone]
                return {"letter": letter, "sending": bool(found.get("sending")), "missing": [os.path.basename(f) for f in gone]}
        return None
