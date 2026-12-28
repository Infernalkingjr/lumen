"""Watches web pages and says what changed."""
import difflib
import re
import time
import urllib.parse
from datetime import datetime

from ..account import PigeonError
from . import net
from .base import Connector, action

NOTES = "watched-pages.json"


class Pages(Connector):
    id, name, icon = "pages", "Page watch", "visibility"
    about = "Tells you when a web page changes."
    item = {"one": "page", "many": "pages", "label": "Address of the page", "secret": False}
    names = {}

    def _read(self, address, who="The page"):
        title, text = net.words(net.text_of(*net.web(address, who)))
        if not text:
            raise PigeonError(f"{who} has no text to read without a browser.")
        return title, text[:200000]

    def prepare(self, value):
        value = value if re.match(r"\w+://", value) else "https://" + value
        self.names[value] = self._read(value)[0]
        return value

    def title(self, value):
        return net.short(self.names.get(value), 60) or urllib.parse.urlsplit(value).hostname

    def _look(self):
        """Compare every page with last time. What changed stays until it changes again."""
        kept, out = self.store.load(NOTES, {}), []
        current = {}
        for i in self.items():
            old = kept.get(i["value"], {})
            row = {"page": i["name"], "address": i["value"], "changed": old.get("changed", ""), "added": old.get("added", []), "removed": old.get("removed", [])}
            fresh = False
            try:
                text = self._read(i["value"], i["name"])[1]
            except PigeonError as error:
                row["problem"] = str(error)
                current[i["value"]] = old
            else:
                if old.get("text") and old["text"] != text:
                    lines = list(difflib.unified_diff(old["text"].split("\n"), text.split("\n"), lineterm="", n=0))[2:]
                    row.update(changed=datetime.now().strftime("%Y-%m-%dT%H:%M"),
                               added=[net.short(x[1:]) for x in lines if x.startswith("+")][:20], removed=[net.short(x[1:]) for x in lines if x.startswith("-")][:20])
                    fresh = True
                current[i["value"]] = {"text": text, "seen": time.time(), **{k: row[k] for k in ("changed", "added", "removed")}}
            out.append((row, fresh))
        self.store.save(NOTES, current)
        return out

    def fresh(self):
        return [row for row, fresh in self._look() if fresh]

    @action("Look at every watched page and say what changed last, and when")
    def check_all(self):
        return [row for row, _ in self._look()]

    @action("The words on a watched page right now", page="its name")
    def read(self, page: str):
        i = self.picked(page)
        title, text = self._read(i["value"], i["name"])
        return {"page": i["name"], "title": title, "text": text[:40000]}
