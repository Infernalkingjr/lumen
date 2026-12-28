"""pigeon news: the followed feeds, from a terminal.

Only follow and unfollow change anything. Titles, names and links come from
the internet, so they lose their control characters before they are shown.
"""
import re
import sys
import unicodedata

from .account import PigeonError

# Marks that turn the direction of text around, so a link could look like another one.
TURNS = set("\u061c\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069")


def plain(text):
    text = re.sub(r"\s+", " ", str(text or ""))
    return "".join(c for c in text if c not in TURNS and unicodedata.category(c) not in ("Cc", "Cs")).strip()


def followed(links):
    return [{"name": plain(i["name"]), "address": plain(i.get("value"))} for i in links.get("feeds").items()]


def real_name(links, name):
    """The name as it was saved, from the one that's shown."""
    items = links.get("feeds").items()
    for i in items:
        if plain(i["name"]).lower() == plain(name).lower():
            return i["name"]
    there = f"You follow: {', '.join(i['name'] for i in items)}." if items else "You don't follow any yet."
    raise PigeonError(f"You don't follow a feed called {name}. {there}")


def latest(links, feed, limit):
    if not followed(links):
        return []
    found = links.run("feeds", "latest", {"feed": real_name(links, feed) if feed else "", "limit": limit})
    problems = [plain(f"{p['feed']}: {p['problem']}") for p in found["problems"]]
    if problems and not found["posts"]:  # No answer isn't the same as no news.
        raise PigeonError(" ".join(problems))
    for p in problems:
        print(p, file=sys.stderr)
    return [{"title": plain(p["title"]), "feed": plain(p["feed"]), "date": p["date"],
             "url": plain(p["url"]).replace(" ", "%20"), "text": plain(p["text"])} for p in found["posts"]]


def popular(links, words):
    found = links.popular()
    mine = {i["url"] for i in found["following"]}
    words = [w.lower() for w in words]
    matches = lambda f: all(w == f["language"] or w in " ".join((f["topic"], f["name"], f["about"], f["aboutKo"])).lower() for w in words)
    return [{**f, "following": f["url"] in mine} for f in found["feeds"] if matches(f)]


def follow(links, wanted):
    """Takes a name from the popular list, or the address of a site or feed."""
    feeds = links.popular()["feeds"]
    same = [f for f in feeds if wanted.lower() in (f["name"].lower(), f["url"].lower())]
    if len(same) > 1:
        raise PigeonError(f"There's more than one {wanted}. Use the address: {', '.join(f['url'] for f in same)}")
    if not same and (" " in wanted or "." not in wanted):
        near = [f["name"] for f in feeds if wanted.lower() in f["name"].lower()]
        raise PigeonError(f"There's no popular feed called {wanted}. " + (f"Did you mean: {', '.join(near)}?" if near else "Use its address, or look in: pigeon news popular"))
    name, address = (same[0]["name"], same[0]["url"]) if same else ("", wanted)
    before = len(followed(links))
    links.follow(address, name)
    after = followed(links)
    if len(after) == before:
        raise PigeonError(f"You already follow {name or address}.")
    return after


def run(links, a):
    """(what to print as JSON, how to print it for a person)"""
    if a.what == "feeds":
        found = followed(links)
        return found, lambda: [print(f"{f['name']}  {f['address']}") for f in found] or print(NOTHING)
    if a.what == "popular":
        found = popular(links, a.words)
        return found, lambda: [print(f"{'*' if f['following'] else ' '} {f['name']}  ({f['topic']}, {f['language']})  {f['about']}") for f in found] or print("Nothing in the list matches that.")
    if a.what == "follow":
        found = follow(links, " ".join(a.name).strip())
        return found, lambda: print(f"Following {found[-1]['name']}.")
    if a.what == "unfollow":
        name = real_name(links, " ".join(a.name))
        links.drop("feeds", name)
        return followed(links), lambda: print(f"Stopped following {plain(name)}.")
    found = latest(links, a.feed, a.limit)

    def show():
        for p in found:
            print(f"{p['title']}\n  {p['feed']}" + (f", {p['date'].replace('T', ' ')}" if p["date"] else "") + (f"\n  {p['url']}" if p["url"] else ""))
        if not found:
            print("No posts." if followed(links) else NOTHING)
    return found, show


def run_news(links, a):
    try:
        return run(links, a)
    except PigeonError as error:  # A feed's own name can be in there.
        raise PigeonError(plain(error)) from None


NOTHING = "You don't follow any feeds yet. Follow one with: pigeon news follow NAME-OR-ADDRESS"
