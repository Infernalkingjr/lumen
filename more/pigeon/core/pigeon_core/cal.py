"""Google Calendar over CalDAV, with the app password or Google's sign-in."""
import base64
import re
import urllib.error
import urllib.parse
import urllib.request
import uuid
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone

from . import ics
from .account import PigeonError, credentials
from .online import Token

HOST = "https://www.google.com"
# An app password only works at the old place, a Token only at the new one.
PLACES = {False: (HOST, "/calendar/dav/"), True: ("https://apidata.googleusercontent.com", "/caldav/v2/")}
NS = {"d": "DAV:", "c": "urn:ietf:params:xml:ns:caldav", "i": "http://apple.com/ns/ical/"}
MAIL_LINK = re.compile(r"https://mail\.google\.com/mail/u/0/#all/([0-9a-f]+)")


class SameHostRedirects(urllib.request.HTTPRedirectHandler):
    """The sign-in travels with each request, so never follow it elsewhere."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not newurl.startswith("/".join(req.full_url.split("/")[:3]) + "/"):
            return None
        return super().redirect_request(req, fp, code, msg, headers, newurl)


class Calendar:
    def __init__(self):
        self._calendars = None
        self._opener = urllib.request.build_opener(SameHostRedirects)
        self._auth = None

    def _sign(self):
        """Every time, because a Token doesn't last."""
        if self._auth is None or self._auth.startswith("Bearer "):
            self.address, key = credentials()
            self._auth = f"Bearer {key}" if isinstance(key, Token) else "Basic " + base64.b64encode(f"{self.address}:{key}".encode()).decode()
        return PLACES[self._auth.startswith("Bearer ")]

    def _request(self, method, path, body=None, **headers):
        request = urllib.request.Request(self._sign()[0] + path, method=method,
                                         data=body.encode() if body is not None else None)
        request.add_header("Authorization", self._auth)
        request.add_header("Content-Type", "application/xml; charset=utf-8")
        for name, value in headers.items():
            request.add_header(name.replace("_", "-"), value)
        try:
            with self._opener.open(request, timeout=30) as reply:
                return reply.read().decode("utf-8", "replace"), reply.headers
        except urllib.error.HTTPError as error:
            messages = {401: "Google didn't accept the sign-in. Sign in again.",
                        403: "You can't change this calendar.",
                        404: "That event isn't there anymore.",
                        412: "This event was changed somewhere else. Refresh and try again."}
            raise PigeonError(messages.get(error.code, f"Google Calendar said no (error {error.code}).")) from None
        except (urllib.error.URLError, TimeoutError, OSError):
            raise PigeonError("Can't reach Google Calendar. Check the internet connection.") from None

    def calendars(self, refresh=False):
        if self._calendars is None or refresh:
            body, _ = self._request("PROPFIND", f"{self._sign()[1]}{urllib.parse.quote(self.address)}/",
                                    '<d:propfind xmlns:d="DAV:" xmlns:i="http://apple.com/ns/ical/"><d:prop>'
                                    '<d:displayname/><d:resourcetype/><i:calendar-color/>'
                                    '<d:current-user-privilege-set/></d:prop></d:propfind>', Depth="1")
            found = []
            for response in ET.fromstring(body).findall("d:response", NS):
                if response.find(".//c:calendar", NS) is None:
                    continue
                href = response.findtext("d:href", "", NS)
                rights = response.find(".//d:current-user-privilege-set", NS)
                can_write = rights is None or any(
                    rights.find(f".//d:{r}", NS) is not None for r in ("write", "write-content", "all"))
                owner = urllib.parse.unquote(href.split("/")[3])
                if owner.endswith("@virtual") or owner.endswith("@holiday.calendar.google.com"):
                    can_write = False
                found.append({"href": href, "name": response.findtext(".//d:displayname", "", NS) or owner,
                              "color": (response.findtext(".//i:calendar-color", "", NS) or "#5c80bc")[:7],
                              "editable": can_write, "primary": owner == self.address})
            self._calendars = sorted(found, key=lambda c: (not c["primary"], c["name"].lower()))
        return self._calendars

    def events(self, start, end):
        """start and end are dates (YYYY-MM-DD); end is not included."""
        begin = datetime.fromisoformat(start).replace(tzinfo=ics.LOCAL)
        finish = datetime.fromisoformat(end).replace(tzinfo=ics.LOCAL)
        query = ('<c:calendar-query xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav"><d:prop><d:getetag/>'
                 '<c:calendar-data/></d:prop><c:filter><c:comp-filter name="VCALENDAR"><c:comp-filter name="VEVENT">'
                 f'<c:time-range start="{begin.astimezone(timezone.utc):%Y%m%dT%H%M%SZ}" '
                 f'end="{finish.astimezone(timezone.utc):%Y%m%dT%H%M%SZ}"/>'
                 '</c:comp-filter></c:comp-filter></c:filter></c:calendar-query>')
        calendars = self.calendars()

        def fetch(entry):
            try:
                return self._request("REPORT", entry["href"], query, Depth="1")[0]
            except PigeonError:
                if entry["primary"]:
                    raise
                return None  # A broken shared calendar shouldn't hide the rest.

        with ThreadPoolExecutor(6) as pool:
            bodies = list(pool.map(fetch, calendars))
        out = []
        for entry, body in zip(calendars, bodies):
            if not body:
                continue
            for response in ET.fromstring(body).findall("d:response", NS):
                text = response.findtext(".//c:calendar-data", "", NS)
                href = response.findtext("d:href", "", NS)
                etag = response.findtext(".//d:getetag", "", NS)
                for item in ics.instances(text, begin, finish):
                    out.append(self._describe(entry, href, etag, item))
        out.sort(key=lambda e: (e["start"][:10], not e["allDay"], e["start"], e["title"]))
        return out

    def _describe(self, entry, href, etag, item):
        event = item["event"]
        start, end = item["start"].astimezone(ics.LOCAL), item["end"].astimezone(ics.LOCAL)
        notes = event.get("description", "")
        link = MAIL_LINK.search(notes)
        return {"id": f"{href}|{start.isoformat()}", "href": href, "etag": etag, "calendar": entry["name"],
                "calendarHref": entry["href"], "color": entry["color"], "editable": entry["editable"],
                "title": event.get("summary") or "(no title)", "location": event.get("location", ""),
                "notes": notes, "start": start.strftime("%Y-%m-%dT%H:%M"), "end": end.strftime("%Y-%m-%dT%H:%M"),
                "allDay": item["all_day"], "repeats": item["series"], "changed": "recurrence_id" in event,
                "guests": event["guests"], "thread": str(int(link[1], 16)) if link else ""}

    def _target(self, calendar):
        writable = [c for c in self.calendars() if c["editable"]]
        if calendar:
            writable = [c for c in writable if calendar in (c["href"], c["name"])]
        if not writable:
            raise PigeonError("There's no calendar with that name that you can change.")
        return writable[0]

    @staticmethod
    def _times(start, end, all_day):
        try:
            begins = datetime.fromisoformat(start)
            ends = datetime.fromisoformat(end) if end else None
        except ValueError:
            raise PigeonError("That date or time doesn't look right.") from None
        if all_day:
            begins = begins.replace(hour=0, minute=0)
            ends = (ends or begins).replace(hour=0, minute=0)
            if ends <= begins:
                ends = begins + timedelta(days=1)
        else:
            ends = ends or begins + timedelta(hours=1)
            if ends < begins:
                raise PigeonError("The event ends before it starts.")
        return begins, ends

    def add(self, title, start, end="", allDay=False, location="", notes="", repeat="", calendar="", thread=""):
        if not title.strip():
            raise PigeonError("Give the event a name first.")
        if repeat and repeat.upper() not in ("DAILY", "WEEKLY", "MONTHLY", "YEARLY"):
            raise PigeonError("Repeat has to be daily, weekly, monthly or yearly.")
        begins, ends = self._times(start, end, allDay)
        if thread:
            notes = (notes.rstrip() + f"\n\nEmail: https://mail.google.com/mail/u/0/#all/{int(thread):x}").strip()
        uid = uuid.uuid4().hex + "@pigeon"
        target = self._target(calendar)
        href = target["href"] + urllib.parse.quote(uid, safe="") + ".ics"
        self._request("PUT", href, ics.build(uid, title.strip(), begins, ends, allDay, location, notes, repeat),
                      Content_Type="text/calendar; charset=utf-8", If_None_Match="*")
        return {"href": href, "calendar": target["name"], "title": title.strip(), "start": start}

    def _load(self, href):
        text, headers = self._request("GET", self._checked(href))
        return text, headers.get("ETag")

    @staticmethod
    def _checked(href):
        if not href.startswith(tuple(place for _, place in PLACES.values())) or ".." in href:
            raise PigeonError("That isn't a calendar event.")
        return href

    def _save(self, href, text, etag):
        extra = {"If_Match": etag} if etag else {}
        self._request("PUT", href, text, Content_Type="text/calendar; charset=utf-8", **extra)

    def update(self, href, was, title, start, end="", allDay=False, location="", notes="", etag=""):
        """Edit an event. For a repeating one this moves the whole series by
        the same amount as the occurrence that was edited (was = its old start)."""
        begins, ends = self._times(start, end, allDay)
        text, current = self._load(href)
        if etag and current and etag != current:
            raise PigeonError("This event was changed somewhere else. Refresh and try again.")
        master = next((e for e in ics.parse_events(text) if "recurrence_id" not in e), None)
        if master is None:
            raise PigeonError("Pigeon can't edit this kind of event. Use Google Calendar.")
        zone = master["zone"]
        old_all_day = zone is None
        replace = {"SUMMARY": "SUMMARY:" + ics.escape(title.strip() or "(no title)"),
                   "LOCATION": "LOCATION:" + ics.escape(location) if location else "",
                   "DESCRIPTION": "DESCRIPTION:" + ics.escape(notes) if notes else ""}
        old_start = datetime.fromisoformat(was)
        old_length = master["length"]
        moved = begins != old_start or allDay != old_all_day or (ends - begins) != old_length
        if moved:
            if "rrule" in master:
                if allDay != old_all_day:
                    raise PigeonError("A repeating event can't switch to or from all-day here. Use Google Calendar.")
                first = (master["start"] if old_all_day else
                         master["start"].replace(tzinfo=zone).astimezone(ics.LOCAL).replace(tzinfo=None))
                if begins.date() != old_start.date() and set(master["rrule"]) & {"BYDAY", "BYMONTHDAY", "BYSETPOS"}:
                    raise PigeonError("Moving this repeating event to another day isn't supported here. Use Google Calendar.")
                if any("recurrence_id" in e for e in ics.parse_events(text)):
                    raise PigeonError("Some days of this event were changed on their own, so it can't be moved here. Use Google Calendar.")
                length = ends - begins
                shift = begins - old_start
                begins = first + shift
                if master["exdates"]:
                    # Skipped days are stored by their start time, so they move too.
                    replace["EXDATE"] = ics.skip_line(master, shift)
                ends = begins + length
            replace.update(DTSTART=ics.time_line("DTSTART", begins, allDay),
                           DTEND=ics.time_line("DTEND", ends, allDay), DURATION="")
        self._save(href, ics.edit_master(text, replace), current)
        return {"href": href}

    def delete(self, href, only="", etag=""):
        """Delete an event, or with only=<start> just that one occurrence."""
        text, current = self._load(href)
        if etag and current and etag != current:
            raise PigeonError("This event was changed somewhere else. Refresh and try again.")
        if not only:
            self._request("DELETE", href, **({"If_Match": current} if current else {}))
            return {"undo": text, "href": href}
        master = next((e for e in ics.parse_events(text) if "recurrence_id" not in e), None)
        if master is None or "rrule" not in master:
            raise PigeonError("This event doesn't repeat.")
        stamp = datetime.fromisoformat(only)
        master["exdates"].append((stamp, None if master["zone"] is None else ics.LOCAL))
        self._save(href, ics.edit_master(text, {"EXDATE": ics.skip_line(master)}), current)
        return {"undo": "", "href": href}

    def restore(self, href, text):
        self._request("PUT", self._checked(href), text, Content_Type="text/calendar; charset=utf-8")
        return {"href": href}
