"""Modrinth's public catalog of Minecraft mods."""
import json

from .base import Connector, action
from .net import api, quote

API = "https://api.modrinth.com/v2/"


class Modrinth(Connector):
    id, name, icon = "modrinth", "Modrinth", "deployed_code"
    about = "Find Minecraft mods and check their versions."

    @action("Search mods, packs and plugins", query="what to look for", loader="fabric, neoforge, paper...", version="Minecraft version, such as 26.3",
            kind="mod, modpack, resourcepack, shader, plugin or datapack", limit="how many")
    def search(self, query: str, loader: str = "", version: str = "", kind: str = "", limit: int = 10):
        facets = [[f"{k}:{v}"] for k, v in (("categories", loader), ("versions", version), ("project_type", kind)) if v]
        found = api(API + "search", self.name, {"query": query, "limit": max(1, min(limit, 50)), "facets": json.dumps(facets) if facets else ""})
        return [{"id": h["slug"], "name": h["title"], "by": h["author"], "about": h["description"], "downloads": h["downloads"], "updated": h["date_modified"],
                 "url": f"https://modrinth.com/{h['project_type']}/{h['slug']}"} for h in found["hits"]]

    @action("One project in detail", project="its id from search")
    def project(self, project: str):
        p = api(API + "project/" + quote(project), self.name)
        return {**{k: p.get(k) for k in ("slug", "title", "description", "downloads", "followers", "loaders", "client_side", "server_side", "updated", "source_url")},
                "game_versions": p.get("game_versions", [])[-15:], "license": (p.get("license") or {}).get("id"), "text": (p.get("body") or "")[:8000]}

    @action("Versions of a project that fit", project="its id from search", loader="such as fabric", version="Minecraft version", limit="how many")
    def versions(self, project: str, loader: str = "", version: str = "", limit: int = 10):
        found = api(API + f"project/{quote(project)}/version", self.name, {"loaders": json.dumps([loader]) if loader else "", "game_versions": json.dumps([version]) if version else ""})
        return [{"version": v["version_number"], "type": v["version_type"], "loaders": v["loaders"], "game_versions": v["game_versions"], "date": v["date_published"],
                 "file": next((f["url"] for f in v["files"] if f.get("primary")), v["files"][0]["url"] if v["files"] else "")} for v in found[:max(1, limit)]]
