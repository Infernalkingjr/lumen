"""Mojang's public lists: game versions and player names."""
import re

from ..account import PigeonError
from .base import Connector, action
from .net import api


class Minecraft(Connector):
    id, name, icon = "minecraft", "Minecraft", "grid_view"
    about = "The newest game versions, and players' account ids."

    @action("The newest versions of the game", limit="how many", snapshots="include snapshots")
    def versions(self, limit: int = 10, snapshots: bool = False):
        found = api("https://piston-meta.mojang.com/mc/game/version_manifest_v2.json", "Mojang")
        rows = [{"version": v["id"], "type": v["type"], "date": v["releaseTime"][:10]} for v in found["versions"] if snapshots or v["type"] == "release"]
        return {"latest": found["latest"], "versions": rows[:max(1, limit)]}

    @action("A player's exact name and account id", name="their name in the game")
    def player(self, name: str):
        if not re.fullmatch(r"\w{1,16}", name, re.A):
            raise PigeonError("That can't be a Minecraft name.")
        found = api("https://api.minecraftservices.com/minecraft/profile/lookup/name/" + name, "Mojang")
        return {"name": found["name"], "id": found["id"]}
