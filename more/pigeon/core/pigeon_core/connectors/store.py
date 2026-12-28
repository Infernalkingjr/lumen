"""What the connectors remember.

Choices such as which feeds to follow are in ~/.config/pigeon/connections.json.
Keys, tokens and private addresses are only in the desktop keyring.
"""
import fcntl
import json
import os
import shutil
import subprocess
from contextlib import contextmanager
from pathlib import Path

from ..account import PigeonError, write_private


class Keyring:
    """The desktop keyring, through the same secret-tool that holds the mail sign-in."""

    def _tool(self, *args, **more):
        try:
            return subprocess.run(["secret-tool", *args], capture_output=True, text=True, timeout=60, **more)
        except (OSError, subprocess.TimeoutExpired):
            raise PigeonError("The keyring isn't answering. Unlock it and try again.") from None

    def get(self, connector, key):
        return self._tool("lookup", "service", "pigeon", "connector", connector, "key", key).stdout.strip("\n")

    def set(self, connector, key, value):
        # Goes in through stdin, so it never shows up in the list of running programs.
        done = self._tool("store", f"--label=Pigeon: {connector}", "service", "pigeon", "connector", connector, "key", key, input=value)
        if done.returncode:
            raise PigeonError("The keyring didn't save that. Unlock it and try again.")

    def clear(self, connector, key):
        self._tool("clear", "service", "pigeon", "connector", connector, "key", key)


class Memory:
    """A pretend keyring for the demo and the tests."""

    def __init__(self):
        self.kept = {}

    def get(self, connector, key):
        return self.kept.get((connector, key), "")

    def set(self, connector, key, value):
        self.kept[connector, key] = value

    def clear(self, connector, key):
        self.kept.pop((connector, key), None)


class Store:
    def __init__(self, folder=None, data=None, keyring=None):
        config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
        local = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
        self.folder = Path(folder or config / "pigeon")
        self.data = Path(data or local / "pigeon-data")
        self.keyring = keyring or Keyring()

    @property
    def path(self):
        return self.folder / "connections.json"

    def read(self):
        try:
            found = json.loads(self.path.read_text())
        except FileNotFoundError:
            return {}
        except (OSError, ValueError):
            raise PigeonError("~/.config/pigeon/connections.json can't be read. Fix it or move it away.") from None
        return found if isinstance(found, dict) else {}

    def settings(self, connector):
        found = self.read().get(connector)
        return found if isinstance(found, dict) else {}

    @contextmanager
    def change(self, connector):
        """The window and a terminal may both be changing things."""
        self.folder.mkdir(parents=True, exist_ok=True, mode=0o700)
        with open(self.folder / ".connections.lock", "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            everything = self.read()
            mine = everything.setdefault(connector, {})
            yield mine
            write_private(self.path, json.dumps(everything, ensure_ascii=False, indent=1).encode())

    def load(self, name, default):
        try:
            return json.loads((self.data / name).read_text())
        except (OSError, ValueError):
            return default

    def save(self, name, value):
        self.data.mkdir(parents=True, exist_ok=True, mode=0o700)
        write_private(self.data / name, json.dumps(value, ensure_ascii=False).encode())


def program(name, *places):
    """A command, even when the app was opened from the launcher with a short PATH."""
    for path in (shutil.which(name), *places):
        if path and os.access(path, os.X_OK):
            return str(path)
    return ""
