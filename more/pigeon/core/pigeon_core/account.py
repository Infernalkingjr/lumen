"""Where the sign-in and the caches live.

The app password stays in the desktop keyring, under the entry that the
gmail-send tool also uses. It is never written to disk or printed.
"""
import imaplib
import os
import re
import shutil
import subprocess
from pathlib import Path

CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / ("pigeon-demo" if os.environ.get("PIGEON_DEMO") else "pigeon")
ADDRESS = Path.home() / ".config/gmail-send/address"
KEY = ("service", "gmail-send")
REAL = ADDRESS


class PigeonError(Exception):
    """A problem that can be shown to the user as it is.

    kind says what's behind it when the window can do something about it:
    "offline" passes by itself, "signin" needs the user.
    """

    def __init__(self, text="", kind=""):
        super().__init__(text)
        self.kind = kind


def credentials():
    try:
        address = ADDRESS.read_text().strip()
    except OSError:
        address = ""
    if not address:
        raise PigeonError("Not signed in.", "signin")
    password = keyring("lookup", *KEY).stdout.strip()
    if not password:
        raise PigeonError("The app password isn't in the keyring. Sign in again.", "signin")
    return address, password


def keyring(*args, **more):
    try:
        return subprocess.run(["secret-tool", *args], capture_output=True, text=True, timeout=60, **more)
    except FileNotFoundError:
        raise PigeonError("Pigeon needs libsecret to keep your sign-in safe. Install Pigeon again.") from None
    except (OSError, subprocess.TimeoutExpired):
        raise PigeonError("The keyring isn't answering. Unlock it and try again.") from None


def log_in(address, password):
    """A signed-in line to Gmail. Says whether it was the password or the internet that failed."""
    try:
        line = imaplib.IMAP4_SSL("imap.gmail.com", timeout=12)
        line.login(address, password)
        line.sock.settimeout(20)
    except (imaplib.IMAP4.abort, OSError):  # The line broke, which says nothing about the password.
        raise PigeonError("Can't reach Gmail. Check the internet connection.", "offline") from None
    except imaplib.IMAP4.error as error:
        if re.search(r"UNAVAILABLE|LIMIT|OVERQUOTA|too many", str(error), re.I):
            raise PigeonError("Gmail is too busy to sign in right now.", "offline") from None
        raise PigeonError("Google didn't accept the sign-in. Sign in again.", "signin") from None
    return line


class Account:
    """Signing in and out, and which parts of Pigeon work on this computer."""

    @staticmethod
    def _pretending():
        """The demo never sees or touches the real sign-in."""
        return bool(os.environ.get("PIGEON_DEMO")) and ADDRESS == REAL

    def state(self):
        from . import ai
        if self._pretending():
            return {"address": "sam@example.com", "parts": self._parts(), "ai": ai.state()}
        try:
            address = ADDRESS.read_text().strip()
        except OSError:
            address = ""
        return {"address": address, "parts": self._parts(), "ai": ai.state()}

    @staticmethod
    def _parts():
        """Pages that need a program most people don't have. The rest is always there."""
        if os.environ.get("PIGEON_DEMO"):
            return {"life": True, "calls": True, "drive": True}
        from . import calls, drive, life
        return {"life": os.access(life.program(), os.X_OK), "calls": bool(calls.Calls._command()[0]), "drive": drive.there()}

    def sign_in(self, address, password):
        if self._pretending():
            raise PigeonError("This is the demo, so there's nothing to sign in to.")
        address, password = address.strip(), re.sub(r"\s", "", password)
        if not re.fullmatch(r"[^@\s<>\"]+@[^@\s<>\"]+\.[^@\s<>\"]+", address):
            raise PigeonError("That isn't an email address.")
        if not re.fullmatch(r"[A-Za-z]{16}", password):  # Never sent: it's likely their real password.
            raise PigeonError("An app password is 16 letters. Your normal Google password doesn't work here.")
        try:
            line = log_in(address, password)
        except PigeonError as error:
            if error.kind == "signin":
                raise PigeonError("Google didn't accept that. Check the address, and that the app password belongs to it.") from None
            raise PigeonError(str(error)) from None
        try:
            line.logout()
        except (imaplib.IMAP4.error, OSError):
            pass
        # Through stdin, so it never shows up in the list of running programs.
        if keyring("store", "--label=Pigeon: Gmail", *KEY, input=password).returncode:
            raise PigeonError("The keyring didn't save that. Unlock it and try again.")
        from . import sorter
        sorter.belongs_to(address)
        ADDRESS.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        write_private(ADDRESS, (address + "\n").encode())
        return self.state()

    def sign_out(self):
        """Forgets the sign-in and the saved emails. Nothing changes in Gmail."""
        if self._pretending():
            raise PigeonError("This is the demo, so there's nothing to sign out of.")
        keyring("clear", *KEY)
        ADDRESS.unlink(missing_ok=True)
        for name in ("messages", "threads", "lists", "view", "opencode"):
            shutil.rmtree(CACHE / name, ignore_errors=True)
        return self.state()

    def use_ai(self, on, which=""):
        from . import ai
        ai.choose(on, which)
        return self.state()


def plain_env():
    """For other Python commands: bin/pigeon's own Python settings would stop them finding their files."""
    return {k: v for k, v in os.environ.items() if not k.startswith("PYTHON")}


def cache_dir(name):
    path = CACHE / name
    path.mkdir(parents=True, exist_ok=True, mode=0o700)
    CACHE.chmod(0o700)
    return path


def write_private(path, data):
    """Write beside the target and rename, readable only by the user."""
    temporary = path.with_name(path.name + ".part")
    fd = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "wb") as out:
        out.write(data)
    temporary.replace(path)
