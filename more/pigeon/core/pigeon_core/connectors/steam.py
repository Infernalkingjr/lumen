"""Steam's public store pages, news and player counts."""
from ..account import PigeonError
from .base import Connector, action
from .net import api, short, words


class Steam(Connector):
    id, name, icon = "steam", "Steam", "sports_esports"
    about = "Prices, news and how many people are playing."

    @action("Find games", query="the game's name", country="two letters, for the price")
    def search(self, query: str, country: str = "US"):
        found = api("https://store.steampowered.com/api/storesearch/", self.name, {"term": query, "l": "english", "cc": country})
        return [{"id": g["id"], "name": g["name"], "price": f"{g['price']['final'] / 100:.2f} {g['price']['currency']}" if g.get("price") else "free or not sold",
                 "url": f"https://store.steampowered.com/app/{g['id']}"} for g in found.get("items", [])]

    @action("One game in detail", game="its id from search", country="two letters, for the price")
    def game(self, game: int, country: str = "US"):
        found = (api("https://store.steampowered.com/api/appdetails", self.name, {"appids": game, "l": "english", "cc": country}) or {}).get(str(game), {})
        if not found.get("success"):
            raise PigeonError("Steam has no game with that id.")
        g = found["data"]
        price = g.get("price_overview") or {}
        return {"name": g["name"], "about": short(words(g.get("short_description", ""))[1]), "price": price.get("final_formatted") or ("Free" if g.get("is_free") else ""),
                "discount": price.get("discount_percent", 0), "released": (g.get("release_date") or {}).get("date", ""), "makers": g.get("developers", []),
                "genres": [x["description"] for x in g.get("genres", [])], "linux": bool((g.get("platforms") or {}).get("linux"))}

    @action("How many people are playing right now", game="its id from search")
    def players(self, game: int):
        found = api("https://api.steampowered.com/ISteamUserStats/GetNumberOfCurrentPlayers/v1/", self.name, {"appid": game})
        return {"players": found["response"].get("player_count", 0)}

    @action("The latest news about a game", game="its id from search", limit="how many")
    def news(self, game: int, limit: int = 5):
        found = api("https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/", self.name, {"appid": game, "count": max(1, min(limit, 20)), "maxlength": 600})
        return [{"title": n["title"], "from": n["feedlabel"], "text": short(words(n["contents"])[1], 600), "url": n["url"]} for n in found["appnews"]["newsitems"]]
