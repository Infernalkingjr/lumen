"""Gmail over IMAP and SMTP, with the app password.

Reading never marks anything as read; only mark() does.
"""
import base64
import email
import email.policy
import email.utils
import imaplib
import json
import mimetypes
import os
import re
import smtplib
import sqlite3
import ssl
import time
from datetime import datetime
from email.header import decode_header, make_header
from email.message import EmailMessage
from pathlib import Path

from . import dates, finder, ics, later, preview, render, sorter
from .account import PigeonError, cache_dir, credentials, log_in, write_private
from .online import Token, proof

imaplib._MAXLINE = 10_000_000
imaplib.Commands.setdefault("MOVE", ("SELECTED",))

ROLES = {"\\All": "archive", "\\Drafts": "drafts", "\\Sent": "sent", "\\Junk": "spam",
         "\\Flagged": "starred", "\\Trash": "trash"}
PAGE = 120
MAX_ATTACHMENTS = 24 * 1024 * 1024
SAVED = 1  # Goes up when saved conversations change shape.


def decode(value):
    try:
        text = str(make_header(decode_header(value or "")))
    except Exception:  # Broken encodings are common in spam.
        text = value or ""
    return re.sub(r"\s+", " ", text).strip()


def people(*values):
    out = []
    for name, address in email.utils.getaddresses([str(v) for v in values if v]):
        if address:
            out.append({"name": decode(name) or address.split("@")[0], "email": address})
    return out


def is_automatic(header):
    """Whether an email's headers say a program or a mailing list sent it."""
    h = email.message_from_bytes(header)
    return bool(h.get("List-Unsubscribe") or h.get("List-Id") or re.search(r"bulk|list|junk|auto", str(h.get("Precedence", "")), re.I)
                or str(h.get("Auto-Submitted", "no")).strip().lower() != "no")


def decode_folder(raw):
    """IMAP folder names use their own odd flavour of UTF-7."""
    def part(m):
        if not m[1]:
            return "&"
        data = m[1].replace(",", "/")
        return base64.b64decode(data + "=" * (-len(data) % 4)).decode("utf-16-be")
    return re.sub(r"&([^-]*)-", part, raw)


def local_time(stamp):
    return stamp.astimezone(ics.LOCAL).strftime("%Y-%m-%dT%H:%M")


class Mail:
    def __init__(self):
        self._imap = None
        self._folders = None
        self._selected = None
        self._used = 0
        self.address = None
        self._looked = {}  # When each email that came back was last looked up.

    # Connection ---------------------------------------------------------

    def _connect(self):
        self.address, password = credentials()
        self._imap = self._selected = None
        self._imap = log_in(self.address, password)

    def _hang_up(self):
        line, self._imap, self._selected = self._imap, None, None
        if line is not None:
            try:
                line.shutdown()
            except OSError:
                pass

    def _run(self, work):
        """Run something that's safe to repeat, reconnecting once if Gmail hung up."""
        if time.time() - self._used > 150:
            self._hang_up()  # Most likely dead after sleep, and finding out the hard way takes 20 seconds.
        for attempt in (0, 1):
            if self._imap is None:
                self._connect()
            try:
                done = work()
                self._used = time.time()
                return done
            except (imaplib.IMAP4.abort, OSError):
                self._hang_up()
                if attempt:
                    raise PigeonError("Lost the connection to Gmail. Try again.", "offline") from None
            except imaplib.IMAP4.error as error:
                raise PigeonError(f"Gmail said no: {error}") from None

    def _select(self, name, write=False):
        # Selecting again also picks up mail that arrived since last time.
        self._selected = None
        status, data = self._imap.select(self._quote(name), readonly=not write)
        if status != "OK":
            raise PigeonError("That folder isn't there.")
        self._selected = name
        return int(data[0])

    @staticmethod
    def _quote(name):
        return '"' + name.replace("\\", "\\\\").replace('"', '\\"') + '"'

    def _uid(self, *args):
        status, data = self._imap.uid(*args)
        if status != "OK":
            raise PigeonError("Gmail couldn't do that.")
        return data

    # Folders ------------------------------------------------------------

    def folders(self):
        if self._folders is None:
            def work():
                found, labels = {"inbox": "INBOX"}, []
                for line in self._imap.list()[1]:
                    if isinstance(line, tuple):
                        line = line[0] + line[1]
                    m = re.match(rb'\(([^)]*)\) (?:"[^"]*"|NIL) (.+)$', line)
                    if not m:
                        continue
                    flags = m[1].decode().split()
                    raw = m[2].decode("ascii", "replace")
                    if raw.startswith('"'):
                        raw = re.sub(r"\\(.)", r"\1", raw[1:-1])
                    role = next((ROLES[f] for f in flags if f in ROLES), None)
                    if role:
                        found[role] = raw
                    elif raw != "INBOX" and "\\Noselect" not in flags and "\\Important" not in flags and raw not in ("Drafts",):
                        labels.append({"id": raw, "name": decode_folder(raw)})
                # Labels that hold nothing are clutter, often left by other apps.
                used = []
                for label in labels:
                    status, data = self._imap.status(self._quote(label["id"]), "(MESSAGES)")
                    if status != "OK" or not re.search(rb"MESSAGES 0\)", data[0] or b""):
                        used.append(label)
                return found, used
            self._folders = self._run(work)
            write_private(cache_dir("lists") / "folders.saved", json.dumps(self._shown_folders()).encode())
        return self._shown_folders()

    def _shown_folders(self):
        roles, labels = self._folders
        return {"address": self.address or credentials()[0], "roles": roles, "labels": labels}

    @staticmethod
    def saved_folders():
        try:
            return json.loads((cache_dir("lists") / "folders.saved").read_text())
        except (OSError, ValueError):
            return None

    def _folder(self, name):
        info = self.folders()
        if name in info["roles"]:
            return info["roles"][name]
        if any(name == label["id"] for label in info["labels"]):
            return name
        raise PigeonError("Gmail isn't showing that folder to mail apps. In Gmail's settings, open Labels and tick \"Show in IMAP\".")

    def _home(self, folder):
        """Where the whole conversation can be found: spam and trash are separate."""
        return self._folder(folder if folder in ("spam", "trash") else "archive")

    # Reading ------------------------------------------------------------

    @staticmethod
    def _records(data):
        """Group imaplib's flat fetch reply into (meta, literal) per message."""
        records = []
        for item in data:
            meta, literal = item if isinstance(item, tuple) else (item, None)
            if meta is None:
                continue
            if re.match(rb"\d+ \(", meta) or not records:
                records.append([b"", b""])
            records[-1][0] += b" " + meta
            if literal is not None and re.search(rb"BODY\[[^\]]*\](?:<\d+>)? \{\d+\}$", meta):
                records[-1][1] = literal
        return records

    def list(self, folder="inbox", query="", page=0):
        if folder == "snoozed" and not query:
            return {"threads": later.Later().list(), "more": False, "folder": folder, "query": "", "unread": 0, "tucked": 0}
        unread = tucked = 0
        inbox = folder == "inbox" and not query
        plans = later.plans() if inbox or folder.startswith("tag:") else []

        def work():
            nonlocal unread, tucked
            if query.strip():
                self._select(self._folder("archive"))
                self._imap.literal = query.strip().encode()
                ids = self._uid("SEARCH", "CHARSET", "UTF-8", "X-GM-RAW")[0].split()
                ids = ids[::-1][page * PAGE:(page + 1) * PAGE]
                more = len(ids) == PAGE
                if not ids:
                    return [], False
                data = self._uid("FETCH", b",".join(ids).decode(), FIELDS)
            elif folder.startswith("tag:"):
                self._select("INBOX")
                every = sorter.inbox_uids(folder[4:])
                ids = every[page * PAGE:(page + 1) * PAGE]
                more = len(every) > (page + 1) * PAGE
                if not ids:
                    return [], False
                data = self._uid("FETCH", ",".join(ids), FIELDS)
            elif folder == "inbox":
                self._select("INBOX")
                hidden, sleeping = sorter.hidden_uids(later.exempt(plans)), sorter.uids_of(later.asleep(plans))
                there = self._uid("SEARCH", None, "ALL")[0].split()
                every = [u for u in there if int(u) not in hidden][::-1]
                tucked = len(there) - len(every)
                if page == 0:
                    unread = sum(int(u) not in hidden and int(u) not in sleeping for u in self._uid("SEARCH", None, "UNSEEN")[0].split())
                ids = every[page * PAGE:(page + 1) * PAGE]
                more = len(every) > (page + 1) * PAGE
                if not ids:
                    return [], False
                data = self._uid("FETCH", b",".join(ids).decode(), FIELDS)
            else:
                total = self._select(self._folder(folder))
                last = total - page * PAGE
                if last < 1:
                    return [], False
                first = max(1, last - PAGE + 1)
                more = first > 1
                status, data = self._imap.fetch(f"{first}:{last}", FIELDS)
            return self._records(data), more
        records, more = self._run(work)
        tagger = sorter.Tagger()
        threads = {}
        for meta, header in records:
            row = self._row(meta, header)
            if row:
                threads.setdefault(row["thread"], []).append(row)
        out = [self._gather(rows, tagger, folder in ("sent", "drafts") and not query) for rows in threads.values()]
        if inbox:
            # New mail isn't in the local list yet, so check it here.
            free = later.exempt(plans)
            out = [t for t in out if t["tag"] not in tagger.hidden or t["thread"] in free]
        tagger.close()
        out.sort(key=lambda t: -t["stamp"])
        returned = []
        if inbox and page == 0 and plans:
            self._wake(plans, {t["thread"]: t for t in out})
            plans = later.plans()
            returned = [later.shown(p) for p in plans if p["back"] and not p["told"]]
        if plans:
            out = later.arrange(out, plans, inbox and page == 0)
        result = {"threads": out, "more": more, "folder": folder, "query": query, "unread": unread, "tucked": tucked, "returned": returned}
        if page == 0 and not query:
            write_private(cache_dir("lists") / (re.sub(r"\W", "_", folder) + ".json"), json.dumps(result).encode())
        return result

    def _gather(self, rows, tagger, to_whom=False):
        """One line of the list, from the messages of a conversation."""
        me = (self.address or "").lower()
        rows = sorted(rows, key=lambda r: r["stamp"])
        newest = rows[-1]
        names = []
        for row in rows:
            sender = row["from"]
            mine = sender["email"].lower() == me
            # In Sent and Drafts, who it's going to matters more.
            shown = [p["name"] for p in row["to"]] if to_whom else ["me" if mine else sender["name"]]
            names += [n for n in shown if n not in names]
        return {"thread": newest["thread"], "subject": rows[0]["subject"] or "(no subject)", "people": names,
                "date": newest["date"], "stamp": newest["stamp"], "count": len(rows),
                "unread": any(r["unread"] for r in rows), "starred": any(r["starred"] for r in rows),
                "attachment": any(r["attachment"] for r in rows), "newest": newest["id"],
                "address": newest["from"]["email"],
                "tag": "" if newest["from"]["email"].lower() == me else tagger.tag(newest["from"]["email"], newest["subject"])}

    # Coming back ----------------------------------------------------------

    def _wake(self, plans, rows):
        """Bring back what's due. rows is the inbox as it is now. Only looks at Gmail, never changes it."""
        for p in plans:
            row, now = rows.get(p["thread"]), later.now()
            fresh = bool(row) and row["stamp"] > max(p["since"], p["checked"]) + 1
            due = not p["back"] and (p["until"] <= now or fresh)
            unnamed = not p["thread"] and now - p["since"] < 3600  # Just sent; find out which conversation it's in.
            stale = p["back"] and not row and now - self._looked.get(p["id"], 0) > 600
            try:
                if p["kind"] == "snooze" and (due or stale) or p["kind"] == "reply" and stale and not fresh:
                    found = self._look_up(p["thread"], p["kind"] == "reply")
                    self._looked[p["id"]] = now
                    if found is None:
                        later.drop(p["id"])  # Deleted meanwhile, on the phone for example.
                    else:
                        later.change(p, row=later.kept(found), back=1, **({"until": min(p["until"], now)} if due else {}))
                elif p["kind"] == "reply" and (due or unnamed or fresh):
                    self._ask_for_reply(p, now, row)
            except PigeonError as error:
                if error.kind:
                    raise
                # Something is odd about this one. That must not take the inbox down, or lose it.
                if p["kind"] == "snooze" and due:
                    later.change(p, back=1)

    def _look_up(self, thread, to_whom=False):
        """A conversation's line, or None when it's in the trash or gone."""
        def work():
            self._select(self._folder("archive"))
            uids = self._thread_uids(thread)
            return self._records(self._uid("FETCH", b",".join(uids).decode(), FIELDS)) if uids else []
        rows = [r for r in (self._row(*r) for r in self._run(work)) if r]
        if not rows:
            return None
        tagger = sorter.Tagger()
        try:
            return self._gather(rows, tagger, to_whom)
        finally:
            tagger.close()

    def _ask_for_reply(self, p, now, seen):
        """Look whether someone answered. An automatic answer, such as "I'm away", doesn't count."""
        fields = FIELDS.replace("CC SUBJECT", "CC SUBJECT MESSAGE-ID AUTO-SUBMITTED PRECEDENCE")

        def work():
            self._select(self._folder("archive"))
            uids = self._uid("SEARCH", None, "HEADER", "Message-ID", self._quote(p["message"]))[0].split()
            if not uids:
                return []
            mine = self._row(*self._records(self._uid("FETCH", uids[-1].decode(), FIELDS))[0])
            return self._records(self._uid("FETCH", b",".join(self._thread_uids(mine["thread"])).decode(), fields))
        mine, answers = None, []
        found = [(self._row(meta, header), email.message_from_bytes(header)) for meta, header in self._run(work)]
        found = [(row, h) for row, h in found if row]
        for row, h in found:
            if str(h.get("Message-ID", "")).strip() == p["message"]:
                mine = row
        if mine is None:
            if p["until"] <= now:
                later.drop(p["id"])  # The email itself is gone.
            return
        for row, h in found:
            robot = str(h.get("Auto-Submitted", "no")).strip().lower() != "no" or re.search("auto", str(h.get("Precedence", "")), re.I) \
                or re.match(r"(?:mailer-daemon|postmaster)@", row["from"]["email"], re.I)
            if row["stamp"] >= mine["stamp"] and row is not mine and row["from"]["email"].lower() != (self.address or "").lower() and not robot:
                answers.append(row)
        if answers:
            later.drop(p["id"])
            return
        new = {"thread": mine["thread"], "since": mine["stamp"], "checked": max(p["checked"], seen["stamp"] if seen else 0)}
        if p["until"] <= now:
            tagger = sorter.Tagger()
            try:
                new.update(back=1, row=later.kept(self._gather([mine], tagger, True)))
            finally:
                tagger.close()
            self._looked[p["id"]] = now
        later.change(p, **new)

    def snooze(self, thread, until):
        """Snooze by number, for the terminal."""
        row = self._look_up(thread)
        if row is None:
            raise PigeonError("That conversation isn't there anymore.")
        return later.snooze(thread, row, until)

    def index_inbox(self, db):
        """Keep a small local list of the inbox: who, subject and read or not."""
        def work():
            self._select("INBOX")
            valid = self._imap.response("UIDVALIDITY")[1][0].decode()
            if db.execute("SELECT value FROM facts WHERE key='uidvalidity'").fetchone() != (valid,):
                with db:
                    db.execute("DELETE FROM inbox")
                    db.execute("DELETE FROM automatic")
                    db.execute("INSERT OR REPLACE INTO facts VALUES('uidvalidity', ?)", (valid,))
            there = {int(u) for u in self._uid("SEARCH", None, "ALL")[0].split()}
            have = {u for u, in db.execute("SELECT uid FROM inbox")}
            fresh = sorted(there - {u for u, in db.execute("SELECT uid FROM inbox JOIN automatic USING(uid)")}, reverse=True)
            for start in range(0, len(fresh), 1000):
                rows, automatic = [], []
                ids = ",".join(map(str, fresh[start:start + 1000]))
                for meta, header in self._records(self._uid("FETCH", ids, "(UID FLAGS X-GM-THRID X-GM-MSGID BODY.PEEK[HEADER.FIELDS (FROM SUBJECT LIST-UNSUBSCRIBE LIST-ID PRECEDENCE AUTO-SUBMITTED)])")):
                    row = self._row(meta, header)
                    if row:
                        rows.append((int(row["uid"]), row["thread"], row["from"]["email"].lower(), row["from"]["name"], row["subject"], 1))
                        automatic.append((int(row["uid"]), int(is_automatic(header))))
                with db:
                    db.executemany("INSERT OR REPLACE INTO automatic VALUES(?,?)", automatic)
                    db.executemany("INSERT OR REPLACE INTO inbox VALUES(?,?,?,?,?,?)", rows)
            unseen = {int(u) for u in self._uid("SEARCH", None, "UNSEEN")[0].split()}
            with db:
                for table in ("inbox", "automatic"):
                    db.executemany(f"DELETE FROM {table} WHERE uid=?", [(u,) for u in have - there])
                db.execute("UPDATE inbox SET unread=0")
                db.executemany("UPDATE inbox SET unread=1 WHERE uid=?", [(u,) for u in unseen])
        self._run(work)

    @staticmethod
    def cached_list(folder="inbox"):
        if folder == "snoozed":
            return {"threads": later.Later().list()}
        try:
            found = json.loads((cache_dir("lists") / (re.sub(r"\W", "_", folder) + ".json")).read_text())
        except (OSError, ValueError):
            return None
        if folder == "inbox" or folder.startswith("tag:"):
            # What came back last time may have been dealt with since, so that part is worked out afresh.
            found["threads"] = later.arrange([t for t in found["threads"] if not t.get("back")], later.due(), folder == "inbox")
        return found

    @staticmethod
    def _row(meta, header):
        def number(key):
            m = re.search(key + rb" (\d+)", meta)
            return m[1].decode() if m else ""
        if not number(b"X-GM-THRID"):
            return None
        h = email.message_from_bytes(header)
        flags = re.search(rb"FLAGS \(([^)]*)\)", meta)
        flags = flags[1] if flags else b""
        when = re.search(rb'INTERNALDATE "([^"]+)"', meta)
        stamp = datetime.strptime(when[1].decode().strip(), "%d-%b-%Y %H:%M:%S %z") if when else datetime.now(ics.LOCAL)
        sender = people(h.get("From"))
        return {"id": number(b"X-GM-MSGID"), "uid": number(b"UID"), "thread": number(b"X-GM-THRID"),
                "from": sender[0] if sender else {"name": "(unknown)", "email": ""},
                "to": people(h.get("To"), h.get("Cc")), "subject": decode(h.get("Subject")),
                "date": local_time(stamp), "stamp": stamp.timestamp(),
                "unread": b"\\Seen" not in flags, "starred": b"\\Flagged" in flags, "draft": b"\\Draft" in flags,
                "attachment": b'"attachment"' in meta.lower(), "size": int(number(b"RFC822.SIZE") or 0)}

    def _thread_uids(self, thread):
        if not re.fullmatch(r"\d+", str(thread)):
            raise PigeonError("That isn't a conversation.")
        return self._uid("SEARCH", None, "X-GM-THRID", str(thread))[0].split()

    def _raw_path(self, msgid):
        if not re.fullmatch(r"\d+", str(msgid)):
            raise PigeonError("That isn't a message.")
        return cache_dir("messages") / f"{msgid}.eml"

    def thread(self, thread, folder="inbox", most=0):
        """A whole conversation. most skips one bigger than that many bytes."""
        def work():
            home = folder
            place = self._home(home)
            uids = self._thread_uids(thread) if self._selected == place else []
            if not uids:
                self._select(place)
                uids = self._thread_uids(thread)
            if not uids and home not in ("spam", "trash"):
                for home in ("trash", "spam"):
                    self._select(self._folder(home))
                    uids = self._thread_uids(thread)
                    if uids:
                        break
            if not uids:
                raise PigeonError("That conversation isn't there anymore.")
            records = self._records(self._uid("FETCH", b",".join(uids).decode(), FIELDS))
            rows = sorted((r for r in (self._row(*r) for r in records) if r), key=lambda r: r["stamp"])
            missing = {r["uid"]: r for r in rows if not self._raw_path(r["id"]).exists()}
            if most and sum(r["size"] for r in missing.values()) > most:
                return None, home
            waiting = list(missing)
            for start in range(0, len(waiting), 15):  # Together, or a long conversation takes a trip per message.
                for meta, literal in self._records(self._uid("FETCH", ",".join(waiting[start:start + 15]), "(UID BODY.PEEK[])")):
                    uid = re.search(rb"UID (\d+)", meta)
                    if uid and uid[1].decode() in missing:
                        write_private(self._raw_path(missing[uid[1].decode()]["id"]), literal)
            return rows, home
        rows, home = self._run(work)
        if rows is None:
            return None
        messages = []
        for row in rows:
            details = self._details(row["id"])
            details.update({k: row[k] for k in ("id", "uid", "date", "unread", "starred", "draft")})
            messages.append(details)
        subject = next((m["subject"] for m in messages if m["subject"]), "(no subject)")
        found = {"thread": str(thread), "folder": home, "subject": subject, "messages": messages, "me": self.address}
        write_private(self._thread_path(thread), json.dumps({"version": SAVED, **found}).encode())
        self._prune()
        return found

    @staticmethod
    def _thread_path(thread):
        if not re.fullmatch(r"\d+", str(thread)):
            raise PigeonError("That isn't a conversation.")
        return cache_dir("threads") / f"{thread}.json"

    def saved_thread(self, thread):
        """The conversation as it was last time, without asking Gmail, or None."""
        path = self._thread_path(thread)
        try:
            found = json.loads(path.read_text())
            if found.pop("version") != SAVED:
                return None
            for item in (path, *(self._raw_path(m["id"]) for m in found["messages"])):
                os.utime(item)  # So that what's being read is the last to be cleared away.
        except (OSError, ValueError, KeyError):
            return None
        return found

    def ahead(self, thread, newest):
        """Fetch a conversation before it's opened. Reading it here marks nothing as read."""
        found = self.saved_thread(thread)
        if not found or newest not in [m["id"] for m in found["messages"]]:
            self.thread(thread, most=4_000_000)
        return {}

    def _message(self, msgid):
        try:
            return email.message_from_bytes(self._raw_path(msgid).read_bytes(), policy=email.policy.default)
        except OSError:
            raise PigeonError("Open the conversation again first.") from None

    def fetch_message(self, msgid):
        path = self._raw_path(msgid)
        if path.exists():
            return

        def work():
            for folder in ("archive", "trash", "spam"):
                self._select(self._folder(folder))
                uids = self._uid("SEARCH", None, "X-GM-MSGID", str(msgid))[0].split()
                if uids:
                    write_private(path, self._records(self._uid("FETCH", uids[0].decode(), "(UID BODY.PEEK[])"))[0][1])
                    return
            raise PigeonError("That message isn't there anymore.")
        self._run(work)

    def _details(self, msgid):
        message = self._message(msgid)
        sender = people(message.get("From"))
        plain, html = render.bodies(message)
        text = plain if plain.strip() else render.to_text(html)
        sent = render.sent_date(message)
        subject = decode(str(message.get("Subject", "")))
        files, invite = [], None
        for index, part in enumerate(render.attachments(message)):
            data = render.payload(part)
            name = render.file_name(part, index)
            if part.get_content_type() == "text/calendar" and invite is None:
                invite = self._invite(data)
            files.append({"index": index, "name": name, "size": len(data), "type": part.get_content_type(), "shows": preview.shows(part.get_content_type(), name, len(data))})
        if invite is None:
            for part in message.walk():
                if part.get_content_type() == "text/calendar":
                    invite = self._invite(render.payload(part))
                    break
        fresh = re.split(r"\n(?:On .{5,200}wrote:|.{5,100}작성:|-+ ?Original Message)", text)[0]
        when = None if invite else dates.find_when(subject + "\n" + fresh, sent.astimezone(ics.LOCAL).replace(tzinfo=None))
        return {"from": sender[0] if sender else {"name": "(unknown)", "email": ""},
                "to": people(message.get("To")), "cc": people(message.get("Cc")), "bcc": people(message.get("Bcc")),
                "replyTo": people(message.get("Reply-To")), "subject": subject, "text": text,
                "snippet": re.sub(r"\s+", " ", fresh).strip()[:160], "html": bool(html.strip()),
                "remote": render.has_remote(html), "leave": render.leave(message), "attachments": files, "invite": invite, "when": when,
                "messageId": str(message.get("Message-ID", "")).strip(),
                "references": re.findall(r"<[^<>\s]+>", str(message.get("References", "")))}

    @staticmethod
    def _invite(data):
        try:
            events = [e for e in ics.parse_events(data.decode("utf-8", "replace")) if "recurrence_id" not in e]
            event = events[0]
            begins = ics.aware(event["start"], event["zone"])
            ends = begins + event["length"]
            if event["zone"] is not None:
                begins, ends = begins.astimezone(ics.LOCAL), ends.astimezone(ics.LOCAL)
        except (IndexError, ValueError, KeyError):
            return None
        return {"title": event.get("summary", ""), "location": event.get("location", ""),
                "start": begins.strftime("%Y-%m-%dT%H:%M"), "end": ends.strftime("%Y-%m-%dT%H:%M"),
                "allDay": event["zone"] is None}

    def view(self, msgid, images=False, colors=None):
        """Write one message as a page the app can show; returns its path."""
        message, colors = self._message(msgid), colors or {}
        page = render.page(message, images, colors)
        html = render.bodies(message)[1]
        path = cache_dir("view") / f"{int(msgid)}{'-images' if images else ''}.html"
        write_private(path, page.encode("utf-8", "replace"))
        return {"path": str(path), "clear": bool(colors.get("clear")) and render.is_simple(html)}

    def preview(self, msgid, index, colors=None):
        """Write one attachment as a page the app can show; returns its path."""
        parts = render.attachments(self._message(msgid))
        if not 0 <= int(index) < len(parts):
            raise PigeonError("That attachment isn't there.")
        part = parts[int(index)]
        page = preview.page(part.get_content_type(), render.file_name(part, int(index)), render.payload(part), colors or {})
        path = cache_dir("view") / f"{int(msgid)}-file-{int(index)}.html"
        write_private(path, page.encode("utf-8", "replace"))
        return {"path": str(path)}

    def save_attachment(self, msgid, index, directory=""):
        parts = render.attachments(self._message(msgid))
        if not 0 <= int(index) < len(parts):
            raise PigeonError("That attachment isn't there.")
        part = parts[int(index)]
        target = Path(directory).expanduser() if directory else Path.home() / "Downloads"
        target.mkdir(parents=True, exist_ok=True)
        name = render.file_name(part, int(index))
        stem, suffix, n = Path(name).stem, Path(name).suffix, 1
        while True:
            path = target / (name if n == 1 else f"{stem} ({n}){suffix}")
            try:
                with open(path, "xb") as out:  # Never replaces a file.
                    out.write(render.payload(part))
                return {"path": str(path)}
            except FileExistsError:
                n += 1

    @staticmethod
    def _prune(keep=800):
        for name in ("messages", "view", "threads"):
            with os.scandir(cache_dir(name)) as found:
                files = sorted(found, key=lambda f: f.stat().st_mtime, reverse=True)
            for old in files[keep:]:
                Path(old.path).unlink(missing_ok=True)

    # Changing -----------------------------------------------------------

    def mark(self, thread, folder="inbox", read=None, starred=None):
        def work():
            self._select(self._home(folder), write=True)
            uids = self._thread_uids(thread)
            if not uids:
                return
            every = b",".join(uids).decode()
            if read is not None:
                self._uid("STORE", every if read else uids[-1].decode(), "+FLAGS" if read else "-FLAGS", "(\\Seen)")
            if starred is not None:
                # Gmail stars the newest message, and clears them all.
                self._uid("STORE", uids[-1].decode() if starred else every, "+FLAGS" if starred else "-FLAGS", "(\\Flagged)")
        self._run(work)
        later.patch(thread, **{k: v for k, v in (("unread", None if read is None else not read), ("starred", starred)) if v is not None})
        return {}

    def move(self, thread, folder, to):
        """Move a conversation. to is inbox, archive, trash or spam."""
        if to not in ("inbox", "archive", "trash", "spam"):
            raise PigeonError("Pigeon can't move mail there.")

        def work():
            if to == "archive" and folder not in ("spam", "trash"):
                source = "INBOX"  # Archiving only takes it out of the inbox.
            else:
                source = self._home(folder)
            self._select(source, write=True)
            uids = self._thread_uids(thread)
            if uids:
                keep = to == "inbox" and folder not in ("spam", "trash")
                self._uid("COPY" if keep else "MOVE", b",".join(uids).decode(), self._quote(self._folder(to)))
            return len(uids)
        moved = self._run(work)
        return {"moved": moved, "later": later.finish(thread, to)}

    # Writing ------------------------------------------------------------

    def _build(self, to="", cc="", bcc="", subject="", body="", reply="", attachments=(), strict=True):
        if self.address is None:
            self.address = credentials()[0]
        message = EmailMessage()
        message["From"] = self.address
        total = 0
        for name, value in (("To", to), ("Cc", cc), ("Bcc", bcc)):
            pairs = [(n, a) for n, a in email.utils.getaddresses([re.sub(r"[;\n]+", ",", value)]) if n or a]
            for _, address in pairs:
                if strict and not re.fullmatch(r"[^@\s,<>]+@[^@\s,<>]+\.[^@\s,<>]+", address):
                    raise PigeonError(f"\"{address or value.strip()}\" isn't an email address.")
            pairs = [p for p in pairs if "@" in p[1]]
            total += len(pairs)
            if pairs:
                message[name] = ", ".join(email.utils.formataddr(p) for p in pairs)
        if strict and not total:
            raise PigeonError("Add someone to send it to.")
        message["Subject"] = re.sub(r"\s+", " ", subject).strip()
        message["Date"] = email.utils.formatdate(localtime=True)
        message["Message-ID"] = email.utils.make_msgid(domain="gmail.com")
        if reply:
            original = self._message(reply)
            their_id = str(original.get("Message-ID", "")).strip()
            if their_id:
                chain = re.findall(r"<[^<>\s]+>", str(original.get("References", ""))) + [their_id]
                message["In-Reply-To"] = their_id
                message["References"] = " ".join(dict.fromkeys(chain))
        message.set_content(body.rstrip() + "\n")
        size = 0
        for item in attachments:
            path = Path(item).expanduser()
            try:
                data = path.read_bytes()
            except OSError:
                raise PigeonError(f"Can't read {path.name}.") from None
            size += len(data)
            if size > MAX_ATTACHMENTS:
                raise PigeonError("The attachments are too big. Gmail allows about 25 MB in total.")
            kind = (mimetypes.guess_type(path.name)[0] or "application/octet-stream").split("/")
            message.add_attachment(data, maintype=kind[0], subtype=kind[1], filename=path.name)
        return message

    def send(self, to="", cc="", bcc="", subject="", body="", reply="", attachments=(), draft="", remind=0):
        """remind is how many days to wait for an answer before the email comes back; 0 is never."""
        if reply:
            self.fetch_message(reply)  # An email picked up again later may answer one that's been cleared away.
        message = self._build(to, cc, bcc, subject, body, reply, attachments)
        address, password = credentials()
        refused = {}
        try:
            server = smtplib.SMTP_SSL("smtp.gmail.com", 465, context=ssl.create_default_context(), timeout=30)
        except (smtplib.SMTPException, OSError):
            raise PigeonError("Can't reach Gmail, so nothing was sent. Check the internet connection.", "offline") from None
        try:
            with server:
                signed_in = False
                if isinstance(password, Token):
                    said = [proof(address, password)]
                    server.ehlo_or_helo_if_needed()
                    server.auth("XOAUTH2", lambda _=None: said.pop() if said else "")
                else:
                    server.login(address, password)
                signed_in = True
                refused = server.send_message(message)
        except smtplib.SMTPAuthenticationError:
            raise PigeonError("Google didn't accept the sign-in. Nothing was sent.", "signin") from None
        except smtplib.SMTPRecipientsRefused:
            raise PigeonError("Gmail wouldn't deliver to that address. Nothing was sent.") from None
        except (smtplib.SMTPSenderRefused, smtplib.SMTPDataError) as error:
            why = error.smtp_error.decode("utf-8", "replace") if isinstance(error.smtp_error, bytes) else str(error.smtp_error)
            why = re.sub(r"\s+", " ", why)[:200]
            raise PigeonError(f"Gmail refused it, so nothing was sent: {why}") from None
        except (smtplib.SMTPException, OSError):
            if not signed_in:
                raise PigeonError("Lost the connection to Gmail before sending. Nothing was sent.", "offline") from None
            # The line may have dropped after Gmail took it, so look rather than send it twice.
            if not self._was_sent(message["Message-ID"]):
                raise PigeonError("The connection broke while sending. Check Sent before trying again.") from None
        if draft:
            try:
                self.discard_draft(draft)
            except PigeonError:
                pass
        return {"sent": True, "refused": sorted(refused), **(self._remind(message, remind) if remind else {})}

    @staticmethod
    def _remind(message, days):
        """The email is out by now, so trouble here must not look like it wasn't sent."""
        to = people(message.get("To"), message.get("Cc"), message.get("Bcc"))
        try:
            made = later.remind(str(message["Message-ID"]).strip(), {"people": [p["name"] for p in to], "address": to[0]["email"], "subject": str(message["Subject"]), "stamp": time.time()}, days)
            return {"remind": made["until"]}
        except (PigeonError, OSError, sqlite3.Error, IndexError):
            return {"remind": ""}

    def _was_sent(self, message_id):
        def work():
            self._select(self._folder("sent"))
            return bool(self._uid("SEARCH", None, "HEADER", "Message-ID", self._quote(message_id))[0].split())
        try:
            return self._run(work)
        except PigeonError:
            return False

    def save_draft(self, to="", cc="", bcc="", subject="", body="", reply="", attachments=(), draft="", remind=0):
        if reply:
            self.fetch_message(reply)
        message = self._build(to, cc, bcc, subject, body, reply, attachments, strict=False)
        folder = self._folder("drafts")
        # Adding twice would leave two drafts, so check the line first instead of repeating.
        self._run(lambda: self._imap.noop())
        try:
            status, _ = self._imap.append(self._quote(folder), "(\\Draft \\Seen)",
                                          imaplib.Time2Internaldate(time.time()), message.as_bytes())
        except (imaplib.IMAP4.error, OSError):
            self._hang_up()
            raise PigeonError("Lost the connection to Gmail, so the draft isn't in Drafts.", "offline") from None
        if status != "OK":
            raise PigeonError("Couldn't save the draft.")
        if draft:
            self.discard_draft(draft)
        return {"messageId": message["Message-ID"]}

    def discard_draft(self, msgid):
        if not re.fullmatch(r"\d+", str(msgid)):
            raise PigeonError("That isn't a draft.")

        def work():
            self._select(self._folder("drafts"), write=True)
            uids = self._uid("SEARCH", None, "X-GM-MSGID", str(msgid))[0].split()
            if uids:
                self._uid("MOVE", uids[0].decode(), self._quote(self._folder("trash")))
        self._run(work)
        return {}

    def contacts(self):
        """People you've written to, most recent first."""
        def work():
            total = self._select(self._folder("sent"))
            if not total:
                return []
            return self._records(self._imap.fetch(f"{max(1, total - 399)}:{total}",
                                                  "(BODY.PEEK[HEADER.FIELDS (TO CC)])")[1])
        found = {}
        for _, header in reversed(self._run(work)):
            h = email.message_from_bytes(header)
            for person in people(h.get("To"), h.get("Cc")):
                found.setdefault(person["email"].lower(), person)
        sorter.remember_written(found)
        named = [{"name": name, "email": address} for name, address in finder.nicknames().items()]
        return named + [p for p in found.values() if p["email"].lower() not in {n["email"].lower() for n in named}]


FIELDS = ("(UID FLAGS INTERNALDATE RFC822.SIZE X-GM-THRID X-GM-MSGID BODYSTRUCTURE "
          "BODY.PEEK[HEADER.FIELDS (FROM TO CC SUBJECT)])")
