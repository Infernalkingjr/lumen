"""Everything Pigeon can connect to, for the window, the terminal and AIs."""
import os
import re

from ..account import PigeonError
from .base import Connector
from .store import Memory, Store


def everything():
    from . import (calendars, discord, feeds, files, github, google, hum, life, lumen, minecraft, modrinth, pages, steam,
                   todo, todoist, weather, wikipedia)
    return [google.Mail, google.Calendar, google.Drive, life.Life, todo.Todo, hum.Hum, lumen.Lumen, files.Files, github.GitHub, feeds.Feeds, pages.Pages,
            calendars.Calendars, modrinth.Modrinth, minecraft.Minecraft, steam.Steam, weather.Weather, wikipedia.Wikipedia,
            discord.Discord, todoist.Todoist]


class Connections:
    def __init__(self, store=None, kinds=None):
        self.store = store or Store()
        self.all = {kind.id: kind(self.store) for kind in kinds or everything()}

    def get(self, id):
        found = self.all.get(str(id).lower()) or next((c for c in self.all.values() if c.name.lower() == str(id).lower()), None)
        if not found:
            raise PigeonError(f"There's no connection called {id}. See: pigeon connect list")
        return found

    def list(self):
        return [c.describe() for c in self.all.values()]

    def status(self, id):
        return self.get(id).describe()

    def test(self, id):
        """Goes online to see if it still works."""
        c = self.get(id)
        connected, detail = c.connected()
        if not connected:
            raise PigeonError(f"{c.name} isn't connected. {detail}")
        return {"works": True, "detail": c.check()}

    def setup(self, id, values):
        """Try new keys, and keep them only if they work."""
        c = self.get(id)
        if not c.fields:
            raise PigeonError(f"{c.name} has nothing to sign in to.")
        values = {f["key"]: str(values.get(f["key"], "")).strip() for f in c.fields}
        for f in c.fields:
            if not values[f["key"]] and not f["optional"]:
                raise PigeonError(f"{f['label']} is missing.")
            if re.search(r"[\s\x00-\x1f]", values[f["key"]]):
                raise PigeonError(f"{f['label']} has a space or a line break in it. Copy it again.")
        if not any(values.values()):
            raise PigeonError("Paste at least one of them.")
        c.trial = values
        try:
            who = c.check()
        finally:
            c.trial = None
        for key, value in values.items():
            if value:
                self.store.keyring.set(c.id, key, value)
            else:
                self.store.keyring.clear(c.id, key)
        with self.store.change(c.id) as mine:
            mine["as"] = who
            mine.pop("off", None)
        return c.describe()

    def disconnect(self, id):
        """Forget the keys, or just switch off something that has none."""
        c = self.get(id)
        for f in c.fields:
            self.store.keyring.clear(c.id, f["key"])
        with self.store.change(c.id) as mine:
            mine.pop("as", None)
            mine.pop("writes", None)
            if not c.fields:
                mine["off"] = True
        return c.describe()

    def switch(self, id, on):
        with self.store.change(self.get(id).id) as mine:
            mine["off"] = not on
        return self.status(id)

    def allow(self, id, writes):
        c = self.get(id)
        if writes and not any(a["write"] for a in c.actions()):
            raise PigeonError(f"{c.name} can only read.")
        with self.store.change(c.id) as mine:
            mine["writes"] = bool(writes)
        return c.describe()

    def add(self, id, name, value):
        c = self.get(id)
        if not c.item:
            raise PigeonError(f"{c.name} doesn't keep a list.")
        name, value = re.sub(r"\s+", " ", str(name)).strip()[:60], str(value).strip()
        if not value:
            raise PigeonError(f"{c.item['label']} is missing.")
        taken = {i["name"].lower() for i in c.items()}
        if name.lower() in taken:
            raise PigeonError(f"There's already a {c.item['one']} called {name}.")
        value = c.prepare(value)
        name = name or c.title(value)
        if name.lower() in taken:
            raise PigeonError(f"There's already a {c.item['one']} called {name}. Give this one another name.")
        self._keep(c, name, value)
        return c.describe()

    def _keep(self, c, name, value):
        # A web address for a private calendar opens it for anyone, so it's kept like a password.
        hidden = c.item.get("secret") and re.match(r"https?:", value)
        if hidden:
            self.store.keyring.set(c.id, "item:" + name, value)
        with self.store.change(c.id) as mine:
            mine["items"] = [*mine.get("items", []), {"name": name, **({} if hidden else {"value": value})}]
            mine.pop("off", None)

    def drop(self, id, name):
        c = self.get(id)
        if not c.item:
            raise PigeonError(f"{c.name} doesn't keep a list.")
        gone = c.picked(name)
        with self.store.change(c.id) as mine:
            mine["items"] = [i for i in mine.get("items", []) if i.get("name") != gone["name"]]
        if "value" not in gone:
            self.store.keyring.clear(c.id, "item:" + gone["name"])
        return c.describe()

    def run(self, id, action, given=None):
        return self.get(id).run(action, given)

    def news(self):
        """Pages that changed since the last look, for the window to announce."""
        c = self.all.get("pages")
        if not c or not c.connected()[0] or c.setting("off", False):
            return []
        return c.fresh()

    def posts(self):
        return self.get("feeds").posts()

    def popular(self):
        return self.get("feeds").popular()

    def peek(self, url):
        return self.get("feeds").peek(url)

    def follow(self, url, name=""):
        """Follow a feed, or the feed of a site. Fetches it once, so only one that works is kept."""
        c = self.get("feeds")
        has = lambda address: any(i.get("value") == address for i in c.items())
        url = str(url).strip()
        if not has(url):
            url = c.prepare(url)
        if not has(url):
            name = re.sub(r"\s+", " ", str(name) or c.title(url)).strip()[:60]
            taken, first, n = {i["name"].lower() for i in c.items()}, name, 2
            while name.lower() in taken:  # A channel and a site can share a name.
                name, n = f"{first} {n}", n + 1
            self._keep(c, name, url)
        return c.popular()["following"]

    def unfollow(self, url):
        c = self.get("feeds")
        for i in c.items():
            if i.get("value") == url:
                self.drop("feeds", i["name"])
        return c.popular()["following"]

    def saved_posts(self):
        return self.get("feeds").saved_posts()

    def seen_posts(self, ids):
        return self.get("feeds").seen_posts(ids)


def make_connections():
    if os.environ.get("PIGEON_DEMO"):
        from .demo import demo
        return demo()
    return Connections()


__all__ = ["Connections", "Connector", "Memory", "Store", "make_connections"]
