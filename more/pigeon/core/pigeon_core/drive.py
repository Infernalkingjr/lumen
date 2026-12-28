"""Google Drive, for files too big to email.

rclone holds the sign-in and does the uploading. Everything else asks Google
directly, because rclone can't turn a link off again. Pigeon may only see
files that were uploaded from here, not the rest of the Drive.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path

from .account import PigeonError

REMOTE = "gdrive"
FOLDER = "From my computer"
API = "https://www.googleapis.com/drive/v3/"
FIELDS = "id,name,size,createdTime,mimeType,webViewLink,permissions(id,type)"
MAIL_LIMIT = 24 * 1024 * 1024

# Shared between the lane that uploads and the lane that answers "how far?".
now = {"name": "", "done": 0, "total": 0, "process": None, "stopped": False}


def rclone(*args, timeout=60):
    program = shutil.which("rclone")
    if not program:
        raise PigeonError("Drive needs rclone. Run in a terminal: sudo pacman -S rclone")
    try:
        done = subprocess.run([program, *args], capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        raise PigeonError("Google Drive took too long. Try again.") from None
    if done.returncode:
        raise PigeonError("Google Drive didn't answer. If it keeps happening, run gdrive setup in a terminal.")
    return done.stdout


def there():
    """Whether this computer has rclone with a Drive set up. Asks nobody."""
    if not shutil.which("rclone"):
        return False
    config = Path(os.environ.get("RCLONE_CONFIG") or Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "rclone/rclone.conf")
    try:
        text = config.read_text()
    except OSError:
        return False
    return f"[{REMOTE}]" in text or "RCLONE_ENCRYPT" in text


class Drive:
    _free, _asked = -1, 0.0  # Free space, and when Google last told us.

    def _token(self, renew=False):
        for attempt in (0, 1):
            if renew or attempt:
                rclone("about", REMOTE + ":")  # Makes rclone renew its sign-in.
            entry = json.loads(rclone("config", "dump")).get(REMOTE)
            if not entry or "token" not in entry:
                raise PigeonError("Drive isn't connected. Run gdrive setup in a terminal.")
            token = json.loads(entry["token"])
            expiry = re.sub(r"\.\d+", "", token.get("expiry", "2000-01-01T00:00:00Z"))
            if datetime.fromisoformat(expiry) > datetime.now(timezone.utc) + timedelta(minutes=1):
                break
        return token["access_token"]

    def _ask(self, method, path, body=None, **query):
        renew = False
        for attempt in range(7):
            request = urllib.request.Request(API + path + "?" + urllib.parse.urlencode(query), method=method,
                                             data=None if body is None else json.dumps(body).encode(),
                                             headers={"Authorization": "Bearer " + self._token(renew), "Content-Type": "application/json"})
            renew = False
            try:
                with urllib.request.urlopen(request, timeout=30) as reply:
                    return json.loads(reply.read() or b"{}")
            except urllib.error.HTTPError as error:
                text = error.read().decode("utf-8", "replace")
                # rclone's shared key is busy, so "slow down" is common and passes quickly.
                busy = error.code in (429, 500, 502, 503) or "ateLimitExceeded" in text
                if attempt < 6 and (busy or error.code == 401 and not attempt):
                    renew = error.code == 401
                    if busy:
                        time.sleep(min(8, 2 ** attempt * .6))
                    continue
                if error.code == 404:
                    raise PigeonError("That file isn't in Drive anymore.") from None
                if busy:
                    raise PigeonError("Google Drive is busy. Your own key fixes this: run gdrive key in a terminal.") from None
                print(text[:500], file=sys.stderr)
                raise PigeonError(f"Google Drive said no ({error.code}). Try again in a moment.") from None
            except OSError:
                raise PigeonError("Can't reach Google Drive. Check the internet connection.") from None

    @staticmethod
    def _id(value):
        if not re.fullmatch(r"[\w-]{10,}", str(value)):
            raise PigeonError("That file isn't in Drive anymore.")
        return value

    @staticmethod
    def _row(f):
        made = datetime.fromisoformat(f["createdTime"]).astimezone()
        return {"id": f["id"], "name": f["name"], "size": int(f.get("size", 0)), "date": made.strftime("%Y-%m-%dT%H:%M"),
                "type": f.get("mimeType", ""), "link": f.get("webViewLink", ""),
                "shared": any(p.get("type") == "anyone" for p in f.get("permissions", []))}

    def list(self):
        files, page = [], ""
        while True:
            query = {"q": "trashed=false and mimeType!='application/vnd.google-apps.folder'", "orderBy": "createdTime desc",
                     "pageSize": 200, "fields": f"nextPageToken,files({FIELDS})"}
            reply = self._ask("GET", "files", **query, **({"pageToken": page} if page else {}))
            files += [self._row(f) for f in reply.get("files", [])]
            page = reply.get("nextPageToken", "")
            if not page:
                break
        return {"files": files, "free": self.free()}

    def free(self):
        """Bytes left, or -1 when unknown. Nice to have, so it never gets in the way."""
        if time.time() - Drive._asked > 600:
            Drive._asked = time.time()
            try:
                Drive._free = int(json.loads(rclone("about", REMOTE + ":", "--json", "--low-level-retries", "3", timeout=15)).get("free", -1))
            except (PigeonError, ValueError):
                pass
        return Drive._free

    def share(self, id):
        """Let anyone who has the link open the file."""
        self._ask("POST", f"files/{self._id(id)}/permissions", {"type": "anyone", "role": "reader", "allowFileDiscovery": False})
        return self._row(self._ask("GET", f"files/{id}", fields=FIELDS))

    def unshare(self, id):
        for entry in self._ask("GET", f"files/{self._id(id)}", fields=FIELDS).get("permissions", []):
            if entry["type"] == "anyone":
                self._ask("DELETE", f"files/{id}/permissions/{entry['id']}")
        return {"id": id, "shared": False}

    def trash(self, id):
        self._ask("PATCH", f"files/{self._id(id)}", {"trashed": True})
        return True

    def restore(self, id):
        self._ask("PATCH", f"files/{self._id(id)}", {"trashed": False})
        return True

    # Uploading ----------------------------------------------------------

    def measure(self, paths, already=()):
        """Which of these fit in an email next to what's attached, and which are for Drive."""
        used = sum(os.path.getsize(p) for p in already if os.path.isfile(p))
        fits, big = [], []
        for path in paths:
            if not os.path.isfile(path):
                raise PigeonError(f"{Path(path).name} is a folder or can't be read. Zip a folder first.")
            size = os.path.getsize(path)
            if used + size <= MAIL_LIMIT:
                used += size
                fits.append(path)
            else:
                big.append(path)
        return {"fits": fits, "big": big}

    def progress(self):
        return {k: now[k] for k in ("name", "done", "total")}

    def cancel(self):
        now["stopped"] = True
        if now["process"]:
            now["process"].terminate()
        return True

    def upload(self, path, share=False):
        source = Path(path).expanduser().resolve()
        if not source.is_file():
            raise PigeonError(f"{source.name} is a folder or can't be read. Zip a folder first.")
        listing = self.list()
        size = source.stat().st_size
        if 0 <= listing["free"] < size:
            raise PigeonError(f"{source.name} doesn't fit. Drive has {listing['free'] / 1e9:.1f} GB left.")
        # A second file with the same name must not replace the first one.
        names, name, n = {f["name"] for f in listing["files"]}, source.name, 2
        while name in names:
            name, n = f"{source.stem} ({n}){source.suffix}", n + 1
        target = f"{REMOTE}:{FOLDER}/{name}"
        now.update(name=name, done=0, total=size, stopped=False)
        Drive._asked = 0.0
        errors = []
        try:
            now["process"] = p = subprocess.Popen(
                ["rclone", "copyto", str(source), target, "--use-json-log", "--stats", "500ms", "--stats-log-level", "NOTICE", "--drive-chunk-size", "32M"],
                stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
            for line in p.stderr:
                try:
                    entry = json.loads(line)
                except ValueError:
                    continue
                if "stats" in entry:
                    now["done"] = min(size, int(entry["stats"].get("bytes", 0)))
                elif entry.get("level") == "error":
                    errors.append(str(entry.get("msg", "")))
            if p.wait() or now["stopped"]:
                if now["stopped"]:
                    raise PigeonError("Upload stopped.")
                raise PigeonError(f"The upload of {name} didn't finish." + (f" {errors[-1][:150]}" if errors else ""))
        except OSError:
            raise PigeonError("Drive needs rclone. Run in a terminal: sudo pacman -S rclone") from None
        finally:
            now.update(name="", process=None)
        id = json.loads(rclone("lsjson", "--stat", target))["ID"]
        return self.share(id) if share else self._row(self._ask("GET", f"files/{id}", fields=FIELDS))
