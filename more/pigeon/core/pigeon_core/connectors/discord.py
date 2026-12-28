"""Discord through a bot or a webhook. Never through a personal account: Discord bans those."""
import re

from ..account import PigeonError
from .base import Connector, action, field
from .net import api

API = "https://discord.com/api/v10/"
HOOK = re.compile(r"https://(?:\w+\.)?discord(?:app)?\.com/api/(?:v\d+/)?webhooks/(\d+)/([\w-]+)")
AGENT = {"User-Agent": "DiscordBot (https://localhost, 0.2)"}


class Discord(Connector):
    id, name, icon = "discord", "Discord", "forum"
    about = "Read channels with your own bot, and post with a webhook."
    fields = (field("bot", "Bot token, for reading", optional=True), field("webhook", "Webhook link, for posting", optional=True))
    steps = ("For reading: open discord.com/developers/applications, make an application, then open Bot and copy its token.",
             "On the same Bot page, turn on Message Content Intent.",
             "Under OAuth2, make an invite link with the bot scope and the View Channels and Read Message History permissions, and add it to your server.",
             "For posting: in Discord, open a channel's settings, then Integrations, Webhooks, and copy the link.",
             "Paste either one or both. Never use your own account's token.")

    def _bot(self, path, **params):
        token = self.secret("bot")
        if not token:
            raise PigeonError("Reading Discord needs a bot token.")
        # "Bot" in front means a personal token can't work here, even by mistake.
        return api(API + path, self.name, params, {**AGENT, "Authorization": "Bot " + token})

    def _hook(self):
        found = HOOK.fullmatch(self.secret("webhook"))
        if not found:
            raise PigeonError("Posting to Discord needs a webhook link that looks like https://discord.com/api/webhooks/...")
        return f"{API}webhooks/{found[1]}/{found[2]}"

    @staticmethod
    def _number(value):
        if not re.fullmatch(r"\d{5,25}", value):
            raise PigeonError("Use the id number, from servers or channels.")
        return value

    def check(self):
        who = []
        if self.secret("bot"):
            who.append(self._bot("users/@me")["username"])
        if self.secret("webhook"):
            who.append("webhook " + (api(self._hook(), self.name, headers=AGENT).get("name") or ""))
        return ", ".join(who).strip()

    @action("Servers the bot is in")
    def servers(self):
        return [{"id": g["id"], "name": g["name"]} for g in self._bot("users/@me/guilds")]

    @action("Text channels in a server", server="its id from servers")
    def channels(self, server: str):
        return [{"id": c["id"], "name": c["name"], "topic": c.get("topic") or ""} for c in self._bot(f"guilds/{self._number(server)}/channels") if c["type"] in (0, 5)]

    @action("The newest messages in a channel", channel="its id from channels", limit="up to 100")
    def messages(self, channel: str, limit: int = 30):
        found = self._bot(f"channels/{self._number(channel)}/messages", limit=max(1, min(limit, 100)))
        return [{"by": m["author"].get("global_name") or m["author"]["username"], "date": m["timestamp"][:16], "text": m["content"],
                 "files": [a["filename"] for a in m.get("attachments", [])]} for m in reversed(found)]

    @action("Post a message in the webhook's channel. Everyone there sees it", write=True, text="the message")
    def post(self, text: str):
        if len(text) > 2000:
            raise PigeonError("Discord allows 2000 characters in a message.")
        # Nobody gets pinged, whatever the text says.
        api(self._hook(), self.name, {"wait": "true"}, AGENT, {"content": text, "allowed_mentions": {"parse": []}})
        return {"posted": True}
