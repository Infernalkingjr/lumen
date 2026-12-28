"""Wikipedia, in any of its languages."""
import re

from ..account import PigeonError
from .base import Connector, action
from .net import api, quote, words


class Wikipedia(Connector):
    id, name, icon = "wikipedia", "Wikipedia", "menu_book"
    about = "Look things up, in English, Korean or any other language."

    def _ask(self, language, **params):
        if not re.fullmatch(r"[a-z]{2,3}(-[a-z]+)?", language):
            raise PigeonError("Write the language as two letters, such as en or ko.")
        return api(f"https://{language}.wikipedia.org/w/api.php", self.name, {"action": "query", "format": "json", "formatversion": 2, **params})

    @action("Find articles", query="what to look for", language="en, ko...", limit="how many")
    def search(self, query: str, language: str = "en", limit: int = 8):
        found = self._ask(language, list="search", srsearch=query, srlimit=max(1, min(limit, 30)))
        return [{"title": r["title"], "text": words(r["snippet"])[1]} for r in found.get("query", {}).get("search", [])]

    @action("Read an article", title="its title from search", language="en, ko...", full="the whole article instead of the introduction")
    def read(self, title: str, language: str = "en", full: bool = False):
        found = self._ask(language, prop="extracts", explaintext=1, redirects=1, titles=title, exintro="" if full else 1)
        page = (found.get("query", {}).get("pages") or [{"missing": True}])[0]
        if page.get("missing"):
            raise PigeonError(f"Wikipedia has no article called {title}.")
        return {"title": page["title"], "text": page.get("extract", "")[:60000], "url": f"https://{language}.wikipedia.org/wiki/{quote(page['title'].replace(' ', '_'))}"}
