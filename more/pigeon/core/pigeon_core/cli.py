"""pigeon: mail and calendar in one place.

  pigeon                        open the app
  pigeon open mail THREAD       open it on one email; mail|calendar|drive|life|connections|news|todo|calls opens a page.
                                Uses the window that's already open
  pigeon mail                   newest conversations in the inbox
  pigeon mail search WORDS      same search words as Gmail (from:mom is:unread)
  pigeon mail find DESCRIPTION  let AI find it from a description
  pigeon mail tags              the AI's tags; pigeon mail list tag:security
  pigeon mail show|hide TAG     choose which tags appear in the inbox
  pigeon mail read THREAD       show a conversation (doesn't mark it as read)
  pigeon mail draft ...         save a draft in Gmail
  pigeon mail send ...          preview an email; add --yes to really send it
  pigeon mail archive|trash|restore THREAD
  pigeon mail snooze THREAD WHEN    out of the inbox until then ("tomorrow 8am"); only on this computer
  pigeon mail snoozed           what's snoozed or waiting for a reply; pigeon mail unsnooze THREAD
  pigeon mail save MESSAGE N    save attachment number N to Downloads
  pigeon cal                    the next 14 days
  pigeon cal calendars          the calendars you have
  pigeon cal add TITLE --start 2027-01-05T15:00 [--end ...] [--all-day]
  pigeon cal edit EVENT ...     preview a change; add --yes to save it
  pigeon cal delete EVENT       preview; add --yes to delete it

  pigeon calls                  whether the phone is connected, and the last calls (--limit N).
                                Calling someone only works in the window

  pigeon todo                   what's left to do, late and today first (--list NAME, --all)
  pigeon todo add TEXT          reads the date itself: math homework friday 5pm (--plain: only text)
                                or give it: --due "friday 5pm" --list School --repeat weekly --notes N --step S
  pigeon todo done|undone|rm ID     pigeon todo undo takes back the last change
  pigeon todo edit ID ...       --text --due --list --repeat --notes --remind; "" empties one
  pigeon todo lists             pigeon todo rename OLD NEW; pigeon todo preview TEXT shows how a text would be read

  pigeon drive                  files uploaded from here
  pigeon drive send FILE        upload and copy a link anyone can open (--private: no link)
  pigeon drive link|unlink|trash|restore ID-OR-NAME

  pigeon find WORDS             search mail, calendar, Life notes and your own files at once
  pigeon life                   everyone and every topic in the Life notes
  pigeon life search WORDS      find a fact; pigeon life show NAME; pigeon life soon
  pigeon life add NAME FACT     pigeon life fix NAME OLD NEW corrects one

  pigeon news [--feed NAME] [--limit N]     the newest posts from the feeds you follow
  pigeon news feeds             what you follow
  pigeon news popular [WORDS]   well-known feeds to pick from (* = followed)
  pigeon news follow NAME-OR-URL    one from that list, or any site or feed; unfollow NAME stops it

  pigeon connect                what Pigeon is connected to
  pigeon connect status NAME    what it can do and how to set it up
  pigeon connect setup NAME     sign in; asks for the key and keeps it in the keyring
  pigeon connect add NAME VALUE [--name LABEL]     a feed, page, folder or calendar; drop removes it
  pigeon connect allow NAME on|off                 let AIs change things there, not only read
  pigeon connect run NAME ACTION [key=value ...]   use it; changes need --yes
  pigeon mcp                    the same for AIs, over MCP (see the README)

Add --json for output a program can read.
"""
import argparse
import getpass
import json
import os
import re
import socket
import subprocess
import sys
from datetime import date, datetime, timedelta

from .account import PigeonError
from .server import backends, helpers, make_drive, make_life, serve


def parser():
    top = argparse.ArgumentParser(prog="pigeon", description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    areas = top.add_subparsers(dest="area")
    shared = argparse.ArgumentParser(add_help=False)
    shared.add_argument("--json", action="store_true", help="output for programs")

    mail = areas.add_parser("mail").add_subparsers(dest="what")
    p = mail.add_parser("list", parents=[shared])
    p.add_argument("folder", nargs="?", default="inbox")
    p.add_argument("--limit", type=int, default=20)
    p = mail.add_parser("search", parents=[shared])
    p.add_argument("query", nargs="+")
    p.add_argument("--limit", type=int, default=20)
    p = mail.add_parser("find", parents=[shared])
    p.add_argument("query", nargs="+")
    p.add_argument("--limit", type=int, default=20)
    mail.add_parser("tags", parents=[shared])
    for name in ("show", "hide"):
        mail.add_parser(name, parents=[shared]).add_argument("tag")
    p = mail.add_parser("read", parents=[shared])
    p.add_argument("thread")
    for name in ("draft", "send"):
        p = mail.add_parser(name, parents=[shared])
        p.add_argument("--to", default="", required=name == "send")
        for option in ("--cc", "--bcc", "--subject"):
            p.add_argument(option, default="")
        p.add_argument("--reply", default="", metavar="MESSAGE", help="message number to answer, from: pigeon mail read")
        p.add_argument("--body", help="the text; left out, it is read from stdin")
        p.add_argument("--attach", action="append", default=[])
        if name == "send":
            p.add_argument("--yes", action="store_true", help="really send it")
            p.add_argument("--remind", type=int, default=0, metavar="DAYS", help="bring it back in Pigeon if nobody replies by then")
    p = mail.add_parser("snooze", parents=[shared])
    p.add_argument("thread")
    p.add_argument("when", nargs="+", help="2027-01-05T08:00, or words such as: tomorrow 8am")
    mail.add_parser("snoozed", parents=[shared])
    mail.add_parser("unsnooze", parents=[shared]).add_argument("thread")
    for name in ("archive", "trash", "restore"):
        p = mail.add_parser(name, parents=[shared])
        p.add_argument("thread")
        p.add_argument("--folder", default="trash" if name == "restore" else "inbox", help="where it is now")
    p = mail.add_parser("save", parents=[shared])
    p.add_argument("message")
    p.add_argument("number", type=int)
    p.add_argument("--dir", default="")

    cal = areas.add_parser("cal").add_subparsers(dest="what")
    p = cal.add_parser("list", parents=[shared])
    p.add_argument("--from", dest="start", default="")
    p.add_argument("--days", type=int, default=14)
    cal.add_parser("calendars", parents=[shared])
    p = cal.add_parser("add", parents=[shared])
    p.add_argument("title")
    p.add_argument("--start", required=True)
    p.add_argument("--repeat", default="", choices=["", "daily", "weekly", "monthly", "yearly"])
    p.add_argument("--calendar", default="")
    p.add_argument("--thread", default="", help="link the event to this conversation")
    e = cal.add_parser("edit", parents=[shared])
    e.add_argument("event", help="the id from: pigeon cal list --json")
    e.add_argument("--title")
    e.add_argument("--start")
    e.add_argument("--yes", action="store_true")
    for q in (p, e):
        q.add_argument("--end", default="")
        q.add_argument("--all-day", action="store_true")
        q.add_argument("--location", default=None)
        q.add_argument("--notes", default=None)
    p = cal.add_parser("delete", parents=[shared])
    p.add_argument("event")
    p.add_argument("--only-this", action="store_true", help="just this one of a repeating event")
    p.add_argument("--yes", action="store_true")
    drive = areas.add_parser("drive").add_subparsers(dest="what")
    drive.add_parser("list", parents=[shared])
    p = drive.add_parser("send", parents=[shared])
    p.add_argument("file")
    p.add_argument("--private", action="store_true", help="upload without making a link")
    for name in ("link", "unlink", "trash", "restore"):
        drive.add_parser(name, parents=[shared]).add_argument("id")
    p = areas.add_parser("find", parents=[shared])
    p.add_argument("query", nargs="+")
    p.add_argument("--limit", type=int, default=10, help="how many from each place")

    life = areas.add_parser("life").add_subparsers(dest="what")
    life.add_parser("list", parents=[shared])
    life.add_parser("show", parents=[shared]).add_argument("name", nargs="+")
    life.add_parser("search", parents=[shared]).add_argument("query", nargs="+")
    life.add_parser("soon", parents=[shared]).add_argument("--days", type=int, default=60)
    p = life.add_parser("add", parents=[shared])
    p.add_argument("name")
    p.add_argument("fact")
    p = life.add_parser("fix", parents=[shared])
    for word in ("name", "old", "new"):
        p.add_argument(word)

    areas.add_parser("calls", parents=[shared]).add_argument("--limit", type=int, default=20)

    todo = areas.add_parser("todo").add_subparsers(dest="what")
    p = todo.add_parser("list", parents=[shared])
    p.add_argument("--list", dest="name", default="", help="only this list")
    p.add_argument("--all", action="store_true", help="finished ones too, in the order of the list")
    for name in ("lists", "undo"):
        todo.add_parser(name, parents=[shared])
    todo.add_parser("preview", parents=[shared]).add_argument("text", nargs="+")
    for name in ("add", "edit"):
        p = todo.add_parser(name, parents=[shared])
        if name == "add":
            p.add_argument("text", nargs="+")
            p.add_argument("--plain", action="store_true", help="don't read a date from the text")
        else:
            p.add_argument("id")
            p.add_argument("--text")
        p.add_argument("--due", help="2026-12-25, 2026-12-25T17:00, or words such as: friday 5pm")
        p.add_argument("--repeat", help="daily, weekdays, weekly, monthly, yearly, or such as: 2 weeks")
        p.add_argument("--list")
        p.add_argument("--notes")
        p.add_argument("--step", action="append", help="a smaller step; can be given more than once" + ("" if name == "add" else ", and is added to the ones there"))
        p.add_argument("--remind", help="minutes before it's due, or off")
        p.add_argument("--mail", help="link it to this conversation")
    for name in ("done", "undone"):
        p = todo.add_parser(name, parents=[shared])
        p.add_argument("id")
        p.add_argument("--step", type=int, help="only this step, counted from 1")
    todo.add_parser("rm", parents=[shared]).add_argument("id", nargs="+")
    p = todo.add_parser("rename", parents=[shared])
    p.add_argument("old")
    p.add_argument("new", help="\"\" takes the tasks out of the list")
    p = todo.add_parser("move", parents=[shared])
    p.add_argument("id")
    p.add_argument("--before", default="", metavar="ID", help="left out, it goes to the end")
    todo.add_parser("clear", parents=[shared]).add_argument("--list", dest="name", default="", help="only this list")

    news = areas.add_parser("news").add_subparsers(dest="what")
    p = news.add_parser("list", parents=[shared])
    p.add_argument("--feed", default="", help="only this one")
    p.add_argument("--limit", type=int, default=20)
    news.add_parser("feeds", parents=[shared])
    news.add_parser("popular", parents=[shared]).add_argument("words", nargs="*")
    for name in ("follow", "unfollow"):
        news.add_parser(name, parents=[shared]).add_argument("name", nargs="+", help="a name, or an address" if name == "follow" else "")

    connect = areas.add_parser("connect").add_subparsers(dest="what")
    connect.add_parser("list", parents=[shared])
    connect.add_parser("status", parents=[shared]).add_argument("id", nargs="?", default="")
    for name in ("setup", "test", "disconnect", "on", "off"):
        connect.add_parser(name, parents=[shared]).add_argument("id")
    p = connect.add_parser("allow", parents=[shared])
    p.add_argument("id")
    p.add_argument("changes", choices=["on", "off"])
    p = connect.add_parser("add", parents=[shared])
    p.add_argument("id")
    p.add_argument("value", nargs="?", default="", help="left out, it is asked for, which keeps a private link out of the shell history")
    p.add_argument("--name", default="")
    p = connect.add_parser("drop", parents=[shared])
    p.add_argument("id")
    p.add_argument("name")
    p = connect.add_parser("run", parents=[shared])
    p.add_argument("id")
    p.add_argument("action")
    p.add_argument("given", nargs="*", metavar="key=value")
    p.add_argument("--yes", action="store_true", help="really make the change")
    areas.add_parser("mcp")
    areas.add_parser("codes")
    areas.add_parser("serve")
    return top


def show_threads(threads):
    for t in threads:
        mark = "*" if t["unread"] else " "
        count = f" ({t['count']})" if t["count"] > 1 else ""
        print(f"{mark} {t['date'].replace('T', ' ')}  {', '.join(t['people'])[:28]:28}  {t['subject'][:70]}{count}  [{t['thread']}]")


def show_event(e):
    when = e["start"][:10] if e["allDay"] else e["start"].replace("T", " ") + "-" + e["end"][11:]
    place = f" @ {e['location']}" if e["location"] else ""
    print(f"{when:23} {e['title']}{place}  ({e['calendar']}{', repeats' if e['repeats'] else ''})")


def run_mail(mail, a):
    if a.what == "list":
        found = mail.list(a.folder)["threads"][:a.limit]
        return found, lambda: show_threads(found)
    if a.what == "search":
        found = mail.list("inbox", " ".join(a.query))["threads"][:a.limit]
        return found, lambda: show_threads(found)
    if a.what == "find":
        found = helpers(lambda: mail)[1]().ask(" ".join(a.query))["threads"][:a.limit]
        return found, lambda: show_threads(found) or found or print("Nothing fits that.")
    if a.what in ("tags", "show", "hide"):
        tags = helpers(lambda: mail)[0]()
        tags = (tags.tags() if a.what == "tags" else tags.show(a.tag, a.what == "show"))["tags"]
        return tags, lambda: [print(f"{t['id']:12} {t['name']:14} {t['unread']:5} unread of {t['total']}{'' if t['shown'] else '  (not in inbox)'}") for t in tags]
    if a.what == "read":
        thread = mail.thread(a.thread)

        def show():
            print(thread["subject"])
            for m in thread["messages"]:
                print(f"\n--- {m['from']['name']} <{m['from']['email']}>  {m['date'].replace('T', ' ')}  [message {m['id']}]")
                print(m["text"])
                for f in m["attachments"]:
                    print(f"  attachment {f['index']}: {f['name']} ({f['size']} bytes)")
        return thread, show
    if a.what in ("draft", "send"):
        body = a.body if a.body is not None else sys.stdin.read()
        if a.reply:
            fetch_for_reply(mail, a.reply)
        letter = dict(to=a.to, cc=a.cc, bcc=a.bcc, subject=a.subject, body=body, reply=a.reply, attachments=a.attach)
        if a.what == "draft":
            return mail.save_draft(**letter), lambda: print("Draft saved in Gmail.")
        preview = mail._build(**letter) if hasattr(mail, "_build") else {}

        def show_letter():
            for key in ("From", "To", "Cc", "Bcc", "Subject"):
                if preview.get(key):
                    print(f"{key}: {preview[key]}")
            for f in a.attach:
                print("Attached:", f)
            print("\n" + body)
        if not a.yes:
            return {"sent": False, "preview": True}, lambda: (show_letter(), print("PREVIEW ONLY, not sent. Add --yes to send."))
        result = mail.send(**letter, **({"remind": a.remind} if a.remind else {}))
        note = f" It comes back in Pigeon on {result['remind'][:10]} if nobody replies." if result.get("remind") else ""
        return result, lambda: (show_letter(), print("SENT." + note))
    if a.what in ("snooze", "snoozed", "unsnooze"):
        return run_later(mail, a)
    if a.what == "save":
        fetch_for_reply(mail, a.message)
        saved = mail.save_attachment(a.message, a.number, a.dir)
        return saved, lambda: print("Saved", saved["path"])
    to = {"archive": "archive", "trash": "trash", "restore": "inbox"}[a.what]
    moved = mail.move(a.thread, a.folder, to)
    return moved, lambda: print("Done." if moved["moved"] else "Nothing to move; is the conversation in that folder?")


def run_later(mail, a):
    from . import dates, later
    if a.what == "snooze":
        words = " ".join(a.when)
        if not words[:4].isdigit():
            found = dates.find_when(words, datetime.now())
            if not found or found["allDay"]:
                raise PigeonError("Say a day and a time, such as: tomorrow 8am")
            words = found["start"]
        done = mail.snooze(a.thread, words)
        return done, lambda: print(f"Back on {done['until'].replace('T', ' ')}. Only Pigeon on this computer knows.")
    waiting = later.Later().list()
    if a.what == "snoozed":
        return waiting, lambda: [print(f"{t['until'].replace('T', ' ')}  {'no reply' if t['kind'] == 'reply' else 'snoozed '}  {', '.join(t['people'])[:28]:28}  {t['subject'][:60]}  [{t['thread']}]") for t in waiting] or print("Nothing is snoozed.")
    ids = [p["id"] for p in later.plans() if p["thread"] == a.thread]
    if not ids:
        raise PigeonError("That conversation isn't snoozed.")
    return later.Later().clear(ids), lambda: print("Done.")


def fetch_for_reply(mail, message):
    """Make sure the message being answered has been downloaded."""
    if hasattr(mail, "fetch_message"):
        mail.fetch_message(message)


def run_cal(cal, a):
    if a.what == "calendars":
        found = cal.calendars()
        return found, lambda: [print(("* " if c["primary"] else "  ") + c["name"] + ("" if c["editable"] else " (read only)")) for c in found]
    if a.what == "list":
        start = date.fromisoformat(a.start) if a.start else date.today()
        found = cal.events(start.isoformat(), (start + timedelta(days=a.days)).isoformat())
        return found, lambda: ([show_event(e) for e in found] or print("Nothing planned."))
    if a.what == "add":
        made = cal.add(a.title, a.start, a.end, a.all_day, a.location or "", a.notes or "", a.repeat, a.calendar, a.thread)
        return made, lambda: print(f"Added \"{made['title']}\" to {made['calendar']}.")
    href, _, start = a.event.partition("|")
    if not start:
        raise PigeonError("Use the event's id from: pigeon cal list --json")
    day = datetime.fromisoformat(start).date()
    event = next((e for e in cal.events(day.isoformat(), (day + timedelta(days=1)).isoformat()) if e["id"] == a.event), None)
    if event is None:
        raise PigeonError("That event isn't there anymore.")
    if a.what == "delete":
        if not a.yes:
            which = "just this one" if a.only_this else "every one of them" if event["repeats"] else "it"
            return {"deleted": False, "preview": True, "event": event}, lambda: (show_event(event), print(f"PREVIEW ONLY. Add --yes to delete {which}."))
        done = cal.delete(event["href"], event["start"] if a.only_this else "", event["etag"])
        return done, lambda: print("Deleted.")
    new = dict(event)
    if a.start:
        length = datetime.fromisoformat(event["end"]) - datetime.fromisoformat(event["start"])
        new["start"] = a.start
        new["end"] = (datetime.fromisoformat(a.start) + length).strftime("%Y-%m-%dT%H:%M")
    new["allDay"] = a.all_day or (event["allDay"] and "T" not in (a.start or ""))
    new.update({k: v for k, v in (("title", a.title), ("end", a.end or None), ("location", a.location), ("notes", a.notes)) if v is not None})
    if not a.yes:
        return {"saved": False, "preview": True, "event": new}, lambda: (show_event(event), print("becomes"), show_event(new), print("PREVIEW ONLY. Add --yes to save."))
    done = cal.update(event["href"], event["start"], new["title"], new["start"], new["end"], new["allDay"], new["location"], new["notes"], event["etag"])
    return done, lambda: print("Saved.")


def run_drive(drive, a):
    if a.what == "list":
        files = drive.list()["files"]
        return files, lambda: [print(f"{f['date'].replace('T', ' ')}  {f['size'] / 1e6:8.1f} MB  {'link on ' if f['shared'] else 'private '}  {f['name']}  [{f['id']}]") for f in files] or print("Nothing uploaded yet.")
    if a.what != "send":  # A file's name works as well as its number.
        a.id = next((f["id"] for f in drive.list()["files"] if a.id == f["name"]), a.id)
    if a.what in ("send", "link"):
        row = drive.upload(a.file, not a.private) if a.what == "send" else drive.share(a.id)
        if row["shared"]:
            subprocess.run(["wl-copy", "--", row["link"]], check=False)
        return row, lambda: print(f"{row['name']}: {row['link']}\n" + ("Link copied. Anyone who has it can open the file." if row["shared"] else "Private: only you can open it."))
    done = getattr(drive, {"unlink": "unshare"}.get(a.what, a.what))(a.id)
    return done, lambda: print({"unlink": "The link is off.", "trash": "Moved to Drive's trash.", "restore": "Restored."}[a.what])


def run_life(life, a):
    def facts(found):
        for f in found:
            print(f"{f['name']}: {f['text']}" + (f"  ({f['date']})" if f["date"] else ""))
        return found or print("Nothing matches that.")
    if a.what == "list":
        found = life.list()
        return found, lambda: [print(f"{r['name']}{' (' + r['relation'] + ')' if r['relation'] else ''}: {r['count']}") for r in found]
    if a.what == "show":
        page = life.show(" ".join(a.name))
        return page, lambda: (print(page["name"]), [print(f"  {k}: {v}") for k, v in page["fields"].items()], [print(f"- {f['text']}") for f in page["facts"]],
                              [print(f"  {m['name']}: {m['text']}") for m in page["mentions"]])
    if a.what in ("search", "soon"):
        found = life.search(" ".join(a.query)) if a.what == "search" else life.soon(a.days)
        return found, lambda: facts(found)
    done = life.add(a.name, a.fact, "chat") if a.what == "add" else life.fix(a.name, a.old, a.new)
    return done, lambda: print(done.get("said") or "Fixed.")


def due_words(due, repeat=""):
    if not due:
        return ""
    when = datetime.fromisoformat(due)
    day = {0: "today", 1: "tomorrow", -1: "yesterday"}.get((when.date() - date.today()).days) or when.strftime("%a %-d %b" + (" %Y" if when.year != date.today().year else ""))
    return day + (when.strftime(" %H:%M") if "T" in due else "") + (f", {'every ' if repeat[0].isdigit() else ''}{repeat}" if repeat else "")


def run_todo(todo, a):
    """list, lists and preview only read. The desktop widget and Relay count on that."""
    from .news import plain

    def show(t):
        extra = "  ".join(filter(None, [("late, " if t["group"] == "overdue" else "") + due_words(t["due"], t["repeat"]), "#" + plain(t["list"]) if t["list"] else ""]))
        print(f"{t['id']}  [{'x' if t['done'] else ' '}] {plain(t['text'])}" + (f"  ({extra})" if extra else ""))
        for n, s in enumerate(t["steps"], 1):
            print(f"        {n}. [{'x' if s['done'] else ' '}] {plain(s['text'])}")
    if a.what == "list":
        found = todo.list(True, a.name) if a.all else todo.open(a.name)
        return found, lambda: [show(t) for t in found] or print("Nothing to do.")
    if a.what == "lists":
        found = todo.lists()
        return found, lambda: [print(f"{plain(x['name'])}: {x['open']} open, {x['done']} done") for x in found] or print("No lists yet. Make one with: pigeon todo add TEXT --list NAME")
    if a.what == "preview":
        found = todo.understand(" ".join(a.text))
        return found, lambda: print(plain(found["text"]) + (f"  ({due_words(found['due'], found['repeat'])})" if found["due"] else "  (no date)") + (f"  #{plain(found['list'])}" if found["list"] else ""))
    if a.what == "undo":
        done = todo.undo()
        return done, lambda: print("Undone.")
    if a.what == "rename":
        done = todo.rename(a.old, a.new)
        return done, lambda: print("Renamed." if a.new.strip() else "Taken out of the list.")
    if a.what in ("rm", "clear"):
        done = todo.remove(a.id) if a.what == "rm" else todo.clear(a.name)
        return done, lambda: [print(f"Removed: {plain(t['text'])}") for t in done["removed"]] and print("To get it back: pigeon todo undo") or done["removed"] or print("Nothing was finished.")
    if a.what in ("done", "undone"):
        done = todo.tick(a.id, a.what == "done", a.step)
    elif a.what == "move":
        done = todo.move(a.id, a.before)
    else:
        given = {k: getattr(a, k) for k in ("due", "repeat", "list", "notes", "remind", "mail")}
        steps = [{"text": s} for s in a.step or []]
        if a.what == "add":
            done = todo.add(" ".join(a.text), **given, steps=steps or None, quick=not a.plain)
        else:
            old = next((t["steps"] for t in todo.list() if t["id"] == a.id), [])
            done = todo.edit(a.id, text=a.text, **given, steps=old + steps if steps else None)
    return done, lambda: show(done["task"])


def run_calls(calls, a):
    """Only reads. There's no way to call someone from here, and there shouldn't be."""
    from .news import plain
    status = calls.status()
    history = calls.history()[:max(0, a.limit)] if status["available"] else []
    call = status["call"]
    status.pop("last"), status.pop("following")
    status["claude"] = bool(status["claude"] and not status["claude"]["over"])  # What's being said stays in the window.

    def show():
        if not status["available"]:
            return print("Phone calls aren't set up on this computer.")
        print(f"{plain(status['phone']) or 'The phone'}: {'connected' if status['connected'] else 'not connected'}" + (f". {plain(status['problem'])}" if status["problem"] else ""))
        if call:
            print(f"On a call with {plain(call['name'] or call['number'] or 'a hidden number')} ({call['state']})")
        for h in history:
            how = h["result"] if h["result"] in ("missed", "declined", "no answer") else "in" if h["incoming"] else "out"
            print(f"{h['at'].replace('T', ' ')}  {how:9}  {plain(h['name'] or ('Hidden number' if h['hidden'] else 'Unknown'))}  {plain(h['number'])}" + (f"  {h['seconds'] // 60}:{h['seconds'] % 60:02}" if h["seconds"] else "") + ("  (Claude)" if h["claude"] else ""))
    return {"status": status, "history": history}, show


def run_connect(links, a):
    def show_one(c):
        print(f"{c['name']}: {'connected' if c['connected'] else 'not connected'}{', ' + c['detail'] if c['detail'] else ''}")
        print(c["about"])
        if c["fields"] and not c["connected"]:
            print("\nTo set it up:")
            for n, step in enumerate(c["steps"], 1):
                print(f"  {n}. {step}")
            print(f"  Then run: pigeon connect setup {c['id']}")
        for i in c["items"]:
            print(f"  {i['name']}  {i['value']}")
        print("\nIt can:")
        for x in c["actions"]:
            needs = " ".join(p["name"] + "=" if p["required"] else f"[{p['name']}=]" for p in x["params"])
            print(f"  {x['name']} {needs}".rstrip() + f"\n      {x['about']}{'  (makes a change' + ('' if c['writes'] else ', turned off') + ')' if x['write'] else ''}")

    if a.what == "list" or a.what == "status" and not a.id:
        found = links.list()
        return found, lambda: [print(f"{'*' if c['connected'] else ' '} {c['id']:11} {c['detail'] or 'Ready.'}") for c in found]
    if a.what == "setup":
        c = links.status(a.id)
        if not c["fields"]:
            return c, lambda: show_one(c)
        if sys.stdin.isatty():
            for n, step in enumerate(c["steps"], 1):
                print(f"{n}. {step}", file=sys.stderr)
        values = {f["key"]: (getpass.getpass if f["secret"] else ask)(f["label"] + (" (Enter to skip)" if f["optional"] else "") + ": ") for f in c["fields"]}
        c = links.setup(a.id, values)
        return c, lambda: print(f"Connected to {c['name']}{': ' + c['detail'] if c['detail'] else ''}.")
    if a.what == "add":
        c = links.status(a.id)
        if not c["item"]:
            raise PigeonError(f"{c['name']} doesn't keep a list.")
        c = links.add(a.id, a.name, a.value or ask(c["item"]["label"] + ": "))
        return c, lambda: print(f"Added {c['items'][-1]['name']}.")
    if a.what == "drop":
        return links.drop(a.id, a.name), lambda: print("Removed.")
    if a.what == "test":
        found = links.test(a.id)
        return found, lambda: print("Works." + (f" {found['detail']}" if found["detail"] else ""))
    if a.what == "run":
        given = {}
        for pair in a.given:
            key, sign, value = pair.partition("=")
            if not sign:
                raise PigeonError(f"Write it as name=value, not {pair}.")
            given[key] = value
        c = links.get(a.id)
        wanted = c.find(a.action)
        if wanted["write"] and not a.yes:
            given = c.arguments(wanted, given)
            return {"done": False, "preview": True, "with": given}, lambda: (print(wanted["about"] + "."), [print(f"  {k}: {v}") for k, v in given.items()], print("PREVIEW ONLY. Add --yes to do it."))
        found = links.run(a.id, a.action, given)
        return found, lambda: print(json.dumps(found, ensure_ascii=False, indent=1))
    c = {"status": lambda: links.status(a.id), "disconnect": lambda: links.disconnect(a.id), "on": lambda: links.switch(a.id, True),
         "off": lambda: links.switch(a.id, False), "allow": lambda: links.allow(a.id, a.changes == "on")}[a.what]()
    if a.what == "allow":
        return c, lambda: print(f"{c['name']}: changes are {'allowed' if c['writes'] else 'off'}.")
    return c, lambda: show_one(c)


def ask(label):
    """The question goes to stderr, so --json output stays clean."""
    print(label, end="", file=sys.stderr, flush=True)
    return sys.stdin.readline().strip()


def run_find(a):
    from .everywhere import search
    found = search(" ".join(a.query), a.limit)

    def show():
        for place in found["places"]:
            if place["found"]:
                print(place["name"])
                for r in place["found"]:
                    print(f"  {r['title']}" + (f"  ({r['detail']})" if r["detail"] else ""))
        for p in found["problems"]:
            print(f"{p['name']}: {p['problem']}", file=sys.stderr)
        if not any(p["found"] for p in found["places"]):
            print("Nothing matches that.")
    return found, show


PAGES = ("mail", "calendar", "drive", "life", "connections", "news", "todo", "calls")


def hand_over(words):
    """Ask the open window to show something, and bring it forward. False if there's none."""
    runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    try:
        with socket.socket(socket.AF_UNIX) as door:
            door.settimeout(3)
            door.connect(os.path.join(runtime, "pigeon-demo.sock" if os.environ.get("PIGEON_DEMO") else "pigeon.sock"))
            door.sendall(json.dumps(words).encode() + b"\n")
            number = int(door.makefile().readline())
    except (OSError, ValueError):
        return False
    try:  # A Wayland window can't take the focus by itself.
        found = subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True, timeout=3)
        address = next((c["address"] for c in json.loads(found.stdout) if c["pid"] == number), "")
        if re.fullmatch(r"0x[0-9a-f]+", address):
            subprocess.run(["hyprctl", "dispatch", f'hl.dsp.focus({{ window = "address:{address}" }})'], capture_output=True, timeout=3)
    except (OSError, ValueError, subprocess.TimeoutExpired):
        pass
    return True


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    if not argv or argv[0] == "open" or argv[0].startswith("mailto:"):
        here = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
        words = argv[1:] if argv[:1] == ["open"] else argv
        if words and not words[0].startswith("mailto:"):
            if words[0] not in PAGES or len(words) > (2 if words[0] in ("mail", "todo") else 1) or not all(re.fullmatch(r"[\w-]{1,80}", w) for w in words):
                sys.exit(f"pigeon: open takes a page, one of: {', '.join(PAGES)}. An email: pigeon open mail THREAD")
            if hand_over(words):
                return None
        for app in (os.path.join(here, "pigeon-app"), os.path.join(here, "build", "pigeon-app")):
            if os.access(app, os.X_OK):
                os.execv(app, [app, *words])
        sys.exit("The app isn't built. Run bin/install in ~/Work/pigeon.")
    if argv[0] in ("mail", "cal", "drive", "life", "news", "todo", "connect") and (len(argv) == 1 or argv[1].startswith("--")) and "-h" not in argv and "--help" not in argv:
        argv.insert(1, "list")
    a = parser().parse_args(argv)
    if a.area == "codes":
        from .codes import Watcher
        return Watcher().watch()
    if a.area == "serve":
        return serve()
    if a.area == "mcp":
        from .mcp import serve as serve_ai
        return serve_ai()
    make_mail, make_calendar = backends()
    try:
        if a.area == "connect":
            from .connectors import make_connections
            result, show = run_connect(make_connections(), a)
        elif a.area == "calls":
            from .calls import Calls
            result, show = run_calls(Calls(), a)
        elif a.area == "todo":
            from .todo import Todo
            result, show = run_todo(Todo(), a)
        elif a.area == "news":
            from .connectors import make_connections
            from .news import run_news
            result, show = run_news(make_connections(), a)
        elif a.area == "find":
            result, show = run_find(a)
        elif a.area == "life":
            result, show = run_life(make_life(), a)
        elif a.area == "drive":
            result, show = run_drive(make_drive(), a)
        else:
            result, show = run_mail(make_mail(), a) if a.area == "mail" else run_cal(make_calendar(), a)
    except PigeonError as error:
        sys.exit(f"pigeon: {error}")
    except ValueError as error:
        sys.exit(f"pigeon: that doesn't look right: {error}")
    if a.json:
        print(json.dumps(result, ensure_ascii=False, indent=1))
    else:
        show()
