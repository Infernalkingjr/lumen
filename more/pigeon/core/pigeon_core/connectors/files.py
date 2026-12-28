"""Notes and files in the folders the user picked. Nothing else on the disk is reachable."""
import os
import re
import time
from datetime import datetime
from pathlib import Path

from ..account import PigeonError
from .base import Connector, action
from .net import short

SKIP = {"node_modules", "__pycache__", "venv", "build", "target"}
PRIVATE = re.compile(r"(^\.)|(^id_(rsa|ed25519|ecdsa))|(\.(key|pem|p12|pfx|kdbx|keystore|jks|gpg|asc)$)|(password|secret|credential|token)", re.I)
BIG = 2 * 1024 * 1024


class Files(Connector):
    id, name, icon = "files", "Files and notes", "folder"
    about = "Search and read the folders you pick, such as Obsidian notes."
    item = {"one": "folder", "many": "folders", "label": "The folder, such as ~/Documents/Notes", "secret": False}

    def prepare(self, value):
        path = Path(value.removeprefix("file://")).expanduser().resolve()
        if not path.is_dir():
            raise PigeonError("That folder isn't there.")
        if path == Path("/") or path == Path.home() or Path.home().is_relative_to(path):
            raise PigeonError("Pick a folder inside your home folder, not all of it.")
        if any(p.startswith(".") for p in path.parts):
            raise PigeonError("Hidden folders hold settings and keys, so they can't be added.")
        return str(path)

    def title(self, value):
        return Path(value).name

    def _walk(self, folder=""):
        end, seen = time.monotonic() + 10, 0
        for i in [self.picked(folder)] if folder else self.items():
            top = Path(i["value"])
            for here, folders, names in os.walk(top):
                folders[:] = sorted(f for f in folders if f not in SKIP and not PRIVATE.search(f))
                for name in sorted(names):
                    if PRIVATE.search(name):
                        continue
                    seen += 1
                    if seen > 40000 or time.monotonic() > end:
                        return
                    path = Path(here, name)
                    if not path.is_symlink():
                        yield i["name"] + "/" + str(path.relative_to(top)), path

    @staticmethod
    def _text(path):
        """The words in a file, or None for pictures, programs and anything huge."""
        try:
            if path.stat().st_size > BIG:
                return None
            raw = path.read_bytes()
        except OSError:
            return None
        return None if b"\0" in raw[:4096] else raw.decode("utf-8", "replace")

    @action("The folders the user picked")
    def folders(self):
        return [{"name": i["name"], "path": i["value"]} for i in self.items()]

    @action("Find files by name or by the words inside", words="all of these have to be there", folder="only this folder", limit="how many")
    def search(self, words: str, folder: str = "", limit: int = 30):
        wanted, out = words.lower().split(), []
        for name, path in self._walk(folder):
            hit = all(w in name.lower() for w in wanted)
            line = ""
            if not hit:
                text = self._text(path)
                if not text or not all(w in (name + text).lower() for w in wanted):
                    continue
                line = next((x for x in text.splitlines() if any(w in x.lower() for w in wanted)), "")
            out.append({"file": name, "line": short(line, 200)})
            if len(out) >= limit:
                break
        return out

    @action("The files that changed last", folder="only this folder", limit="how many")
    def recent(self, folder: str = "", limit: int = 20):
        rows = []
        for name, path in self._walk(folder):
            try:
                rows.append((path.stat().st_mtime, name))
            except OSError:
                pass
        return [{"file": name, "changed": datetime.fromtimestamp(t).strftime("%Y-%m-%dT%H:%M")} for t, name in sorted(rows, reverse=True)[:limit]]

    def place(self, file):
        """Where a file that search shows really is."""
        folder, _, rest = file.partition("/")
        top = Path(self.picked(folder)["value"]).resolve()
        path = (top / rest).resolve()
        # Links and .. must not lead out of the folder.
        if not path.is_relative_to(top) or any(PRIVATE.search(p) for p in path.relative_to(top).parts):
            raise PigeonError("That file isn't in the folders you picked.")
        return path

    @action("Read one text file", file="the file as search shows it, such as Notes/ideas.md")
    def read(self, file: str):
        path = self.place(file)
        if not path.is_file():
            raise PigeonError("That file isn't there.")
        text = self._text(path)
        if text is None:
            raise PigeonError("That isn't a text file, or it's too big to read.")
        return {"file": file, "text": text[:200000]}
