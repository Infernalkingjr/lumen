"""RSS and Atom feeds: news sites, blogs, podcasts and YouTube channels."""
import re
import time
import urllib.parse
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime

from ..account import PigeonError
from . import net, popular
from .base import Connector, action


def bare(tag):
    return tag.rsplit("}", 1)[-1].lower() if isinstance(tag, str) else ""


def child(node, *names):
    for name in names:
        for c in node:
            if bare(c.tag) == name:
                return "".join(c.itertext()).strip()
    return ""


def described(node):
    """YouTube tucks the description away one level down."""
    return next((child(c, "description") for c in node if bare(c.tag) == "group"), "")


def when(text):
    """A sortable time from either feed's way of writing dates."""
    for read in (parsedate_to_datetime, lambda t: datetime.fromisoformat(t.replace("Z", "+00:00"))):
        try:
            found = read(text.strip())
            return found if found.tzinfo else found.replace(tzinfo=timezone.utc)
        except (ValueError, TypeError, IndexError):
            pass
    return None


def parse(body):
    """(title, entries) of a feed."""
    if b"<!ENTITY" in body:
        raise PigeonError("That feed isn't safe to read.")
    try:
        root = ET.fromstring(body.lstrip())
    except (ET.ParseError, ValueError, LookupError):
        raise PigeonError("That isn't a feed Pigeon can read.") from None
    if bare(root.tag) not in ("rss", "feed", "rdf"):
        raise PigeonError("That isn't a feed Pigeon can read.")
    top = next((c for c in root if bare(c.tag) == "channel"), root)
    entries = []
    for node in root.iter():
        if bare(node.tag) not in ("item", "entry"):
            continue
        link = child(node, "link")
        for c in node:
            if bare(c.tag) == "link" and c.get("href") and c.get("rel", "alternate") == "alternate":
                link = c.get("href")
        date = when(child(node, "pubdate", "published", "updated", "date"))
        entries.append({"title": net.words(child(node, "title"))[1] or "Untitled", "url": link if link.startswith(("http://", "https://")) else "",
                        "date": date.astimezone().strftime("%Y-%m-%dT%H:%M") if date else "",
                        "text": net.short(net.words(child(node, "description", "summary", "content", "encoded"))[1]),
                        "body": net.words(next(filter(None, (child(node, n) for n in ("encoded", "content", "description", "summary"))), "") or described(node))[1][:8000]})
    return net.short(child(top, "title"), 60), entries


class Feeds(Connector):
    id, name, icon = "feeds", "News feeds", "rss_feed"
    about = "New posts from sites, blogs and YouTube channels you follow."
    item = {"one": "feed", "many": "feeds", "label": "Address of the site or feed", "secret": False}
    names = {}
    looked = {}  # Headlines shown before following, for a few minutes.

    def prepare(self, value):
        """Takes a feed, or a page that points to its feed."""
        value = value if re.match(r"\w+://", value) else "https://" + value
        body, charset = net.web(value)
        try:
            self.names[value] = parse(body)[0]
            return value
        except PigeonError:
            page = net.text_of(body, charset)
        for tag in re.findall(r"<link\b[^>]*>", page, re.I):
            found = {k.lower(): v for k, _, v in re.findall(r"([\w-]+)\s*=\s*([\"'])(.*?)\2", tag)}
            if re.search(r"(rss|atom)\+xml", found.get("type", ""), re.I) and found.get("href"):
                address = urllib.parse.urljoin(value, found["href"].replace("&amp;", "&"))
                self.names[address] = parse(net.web(address)[0])[0]
                return address
        raise PigeonError("That page has no feed.")

    def title(self, value):
        return self.names.get(value) or urllib.parse.urlsplit(value).hostname

    @action("The feeds the user follows")
    def feeds(self):
        return [{"name": i["name"], "address": i["value"]} for i in self.items()]

    def _read(self, chosen):
        def read(i):
            try:
                return [{"feed": i["name"], **e} for e in parse(net.web(i["value"], i["name"])[0])[1]], None
            except PigeonError as error:
                return [], {"feed": i["name"], "problem": str(error)}
        with ThreadPoolExecutor(6) as pool:
            done = list(pool.map(read, chosen))
        return sorted((p for found, _ in done for p in found), key=lambda p: p["date"], reverse=True), [p for _, p in done if p]

    # Picking feeds ------------------------------------------------------

    def popular(self):
        """The hand-picked list, and everything that's followed now. Doesn't go online."""
        return {"feeds": [dict(zip(("topic", "name", "language", "url", "about", "aboutKo"), f)) for f in popular.FEEDS],
                "following": [{"name": i["name"], "url": i.get("value", "")} for i in self.items()]}

    def peek(self, url):
        """A few headlines of a feed from the list, before following it."""
        name = next((f[1] for f in popular.FEEDS if f[3] == url), None)
        if name is None:
            raise PigeonError("That feed isn't in the list.")
        at, found = self.looked.get(url, (0, []))
        if time.time() - at > 600:
            posts = sorted(parse(net.web(url, name)[0])[1], key=lambda p: p["date"], reverse=True)
            found = [{k: p[k] for k in ("title", "date")} for p in posts[:3]]
            self.looked[url] = time.time(), found
        return found

    # The page in the window ---------------------------------------------

    @staticmethod
    def _key(post):
        return post["url"] or f"{post['feed']}: {post['title']}"

    def saved_posts(self):
        """The posts from last time, with what was read, from the feeds still followed."""
        kept = self.store.load("feeds.json", {})
        names, seen = {i["name"] for i in self.items()}, set(kept.get("seen", []))
        posts = [{**p, "id": self._key(p), "new": self._key(p) not in seen} for p in kept.get("posts", []) if p["feed"] in names]
        return {"posts": posts, "feeds": [i["name"] for i in self.items()], "problems": []}

    def posts(self):
        """Look for new posts. A feed that doesn't answer keeps the ones it had."""
        kept = self.store.load("feeds.json", {})
        chosen = self.items()
        found, problems = self._read(chosen)
        # A busy news site must not push out a blog that posts once a month.
        count = {}
        for p in found:
            count[p["feed"]] = p["nth"] = count.get(p["feed"], 0) + 1
        found = [{k: v for k, v in p.items() if k != "nth"} for p in found if p["nth"] <= 40]
        silent, names = {p["feed"] for p in problems}, {i["name"] for i in chosen}
        found += [p for p in kept.get("posts", []) if p["feed"] in silent & names]
        posts = sorted({self._key(p): p for p in reversed(found)}.values(), key=lambda p: p["date"], reverse=True)[:400]
        known, seen = set(kept.get("feeds", [])), kept.get("seen", [])
        # What a newly followed feed already had isn't news.
        seen = list(dict.fromkeys(seen + [self._key(p) for p in posts if p["feed"] not in known]))
        there = {self._key(p) for p in posts}
        self.store.save("feeds.json", {"posts": posts, "feeds": sorted((known | {p["feed"] for p in posts}) & names), "seen": [s for s in seen if s in there]})
        return {**self.saved_posts(), "problems": problems}

    def seen_posts(self, ids):
        kept = self.store.load("feeds.json", {})
        self.store.save("feeds.json", {**kept, "seen": list(dict.fromkeys(kept.get("seen", []) + [str(i) for i in ids]))})
        return {}

    @action("The newest posts", feed="only this feed; all of them if left out", limit="how many")
    def latest(self, feed: str = "", limit: int = 20):
        posts, problems = self._read([self.picked(feed)] if feed else self.items())
        return {"posts": [{k: v for k, v in p.items() if k != "body"} for p in posts[:max(1, limit)]], "problems": problems}
