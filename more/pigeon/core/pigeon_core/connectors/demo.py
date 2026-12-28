"""Pretend connections: no network, no keyring, nothing of the user's."""
import io
import json
import shutil
import urllib.error

from ..account import CACHE
from . import net
from .store import Memory, Store

FEED = b"""<rss version="2.0"><channel><title>Harbor News</title><item><title>New ferry times</title><link>https://example.org/ferry</link>
<pubDate>Tue, 22 Dec 2026 08:00:00 GMT</pubDate><description>Boats leave every hour.</description></item></channel></rss>"""
PAGE = b"<html><head><title>Swim club</title></head><body><h1>Lessons</h1><p>Two places left.</p></body></html>"


def pretend(request, follow=False, timeout=0):
    url = request.full_url
    if "api.todoist.com" in url:
        if request.get_header("Authorization") != "Bearer good-key":
            raise urllib.error.HTTPError(url, 401, "no", {}, io.BytesIO())
        return json.dumps({"full_name": "Sam's tasks"}).encode(), "utf-8"
    return (FEED if "news" in url else PAGE), "utf-8"


def demo():
    from . import Connections, everything
    # Only ever set in a demo process, which has its own caches too.
    net.send, net.public_only = pretend, lambda url: None
    home = CACHE / "connections"
    shutil.rmtree(home, ignore_errors=True)
    store = Store(home / "config", home / "data", Memory())
    here = {"mail": "", "calendar": "", "drive": "", "life": "", "hum": "", "lumen": "", "github": "sam-demo"}
    kinds = [type(k.__name__, (k,), {"connected": lambda self, detail=here[k.id]: (True, detail)}) if k.id in here else k for k in everything()]
    links = Connections(store, kinds)
    with store.change("feeds") as mine:
        mine["items"] = [{"name": "Harbor News", "value": "https://example.org/news.xml"}]
    return links
