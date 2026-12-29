"""Google's own sign-in page, through GNOME Online Accounts.

That program shows the page, keeps the sign-in in the keyring and hands out keys that
work for an hour. Pigeon never sees a password, and nobody needs an app password for it.
"""
import json
import shutil
import subprocess
import threading
import time

from .account import PigeonError, plain_env

BUS, ROOT = "org.gnome.OnlineAccounts", "/org/gnome/OnlineAccounts"
WINDOWS = (("gnome-online-accounts-gtk",), ("gnome-control-center", "online-accounts"))
_keys, _lock = {}, threading.Lock()


class Token(str):
    """A key for an hour, instead of a password."""


def ask(*args):
    """The answer of the accounts program, or None and why there isn't one."""
    try:
        done = subprocess.run(["busctl", "--user", "--json=short", "--timeout=30", "call", BUS, *args],
                              capture_output=True, text=True, timeout=40, env=plain_env())
        return (json.loads(done.stdout)["data"], "") if done.returncode == 0 else (None, done.stderr)
    except (OSError, ValueError, KeyError, subprocess.TimeoutExpired) as error:
        return None, type(error).__name__


def window():
    return next((w for w in WINDOWS if shutil.which(w[0])), None)


def accounts():
    """Google accounts with mail: [{"id", "address"}]"""
    data, _ = ask(ROOT, "org.freedesktop.DBus.ObjectManager", "GetManagedObjects")
    found = []
    for path, sides in (data[0] if data else {}).items():
        about, mail = sides.get(BUS + ".Account"), sides.get(BUS + ".Mail")
        if about and mail and BUS + ".OAuth2Based" in sides and about["ProviderType"]["data"] == "google":
            found.append({"id": path, "address": mail["EmailAddress"]["data"]})
    return sorted(found, key=lambda a: a["address"])


def token(path, fresh=False):
    with _lock:
        key, until = _keys.get(path, ("", 0))
        if key and time.time() < until and not fresh:
            return Token(key)
        data, why = ask(path, BUS + ".OAuth2Based", "GetAccessToken")
        if data is None:
            _keys.pop(path, None)
            if "NotAuthorized" in why or "UnknownMethod" in why or "UnknownObject" in why or "UnknownInterface" in why:
                raise PigeonError("Google wants you to sign in again.", "signin")
            raise PigeonError("Can't reach Google to sign in. Check the internet connection.", "offline")
        _keys[path] = data[0], time.time() + max(0, min(data[1] or 600, 3600) - 120)
        return Token(data[0])


def proof(address, key):
    """What Gmail wants to see, for both reading and sending."""
    return f"user={address}\1auth=Bearer {key}\1\1"
