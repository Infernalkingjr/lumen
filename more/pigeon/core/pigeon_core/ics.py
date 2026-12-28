"""Just enough iCalendar to read, repeat, write and edit events."""
import calendar
import re
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

DAYS = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]


def local_zone_name():
    try:
        return str(Path("/etc/localtime").resolve()).split("/zoneinfo/")[1]
    except (IndexError, OSError):
        return "UTC"


LOCAL_NAME = local_zone_name()
LOCAL = ZoneInfo(LOCAL_NAME)


def zone(name):
    try:
        return ZoneInfo(name)
    except Exception:  # Outlook and others invent zone names.
        return LOCAL


def escape(text):
    return (text.replace("\\", "\\\\").replace(";", "\\;").replace(",", "\\,")
            .replace("\r\n", "\n").replace("\r", "\n").replace("\n", "\\n"))


def unescape(text):
    return re.sub(r"\\(.)", lambda m: "\n" if m[1] in "nN" else m[1], text)


def unfold(text):
    return re.sub(r"\r?\n[ \t]", "", text).splitlines()


def fold(line):
    """Lines may be at most 75 bytes, and a character must not be split."""
    out, current, size = [], "", 0
    for char in line:
        width = len(char.encode())
        if size + width > 74:
            out.append(current)
            current, size = " ", 1
        current += char
        size += width
    return "\r\n".join(out + [current])


def split_line(line):
    """NAME;PARAM=x;PARAM="y:z":value -> (NAME, {PARAM: x}, value)"""
    quoted = False
    for i, char in enumerate(line):
        if char == '"':
            quoted = not quoted
        elif char == ":" and not quoted:
            break
    else:
        return line.upper(), {}, ""
    head, value = line[:i], line[i + 1:]
    parts = re.findall(r'(?:[^;"]|"[^"]*")+', head)
    params = {}
    for part in parts[1:]:
        key, _, val = part.partition("=")
        params[key.upper()] = val.strip('"')
    return parts[0].upper(), params, value


def parse_time(value, params):
    """Return (naive local wall time, zone or None for all-day)."""
    value = value.strip()
    if params.get("VALUE") == "DATE" or re.fullmatch(r"\d{8}", value):
        return datetime.strptime(value[:8], "%Y%m%d"), None
    stamp = datetime.strptime(value[:15], "%Y%m%dT%H%M%S")
    if value.endswith("Z"):
        return stamp, timezone.utc
    return stamp, zone(params["TZID"]) if "TZID" in params else LOCAL


def parse_duration(value):
    m = re.fullmatch(r"([+-]?)P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?", value.strip())
    if not m:
        return timedelta(0)
    w, d, h, mi, s = (int(x or 0) for x in m.groups()[1:])
    delta = timedelta(weeks=w, days=d, hours=h, minutes=mi, seconds=s)
    return -delta if m[1] == "-" else delta


def parse_events(text):
    events, current, depth = [], None, 0
    for line in unfold(text):
        name, params, value = split_line(line)
        if name == "BEGIN":
            if value.upper() == "VEVENT":
                current, depth = {"exdates": [], "guests": 0}, 0
            elif current is not None:
                depth += 1  # An alarm has its own DESCRIPTION; skip it.
        elif name == "END":
            if value.upper() == "VEVENT" and current is not None:
                if "start" in current:
                    finish(current)
                    events.append(current)
                current = None
            elif current is not None:
                depth -= 1
        elif current is not None and depth == 0:
            try:
                read_property(current, name, params, value)
            except ValueError:
                pass  # One odd property should not hide the event.
    return events


def read_property(event, name, params, value):
    if name == "DTSTART":
        event["start"], event["zone"] = parse_time(value, params)
    elif name == "DTEND":
        event["end_raw"] = parse_time(value, params)
    elif name == "DURATION":
        event["duration"] = parse_duration(value)
    elif name == "RECURRENCE-ID":
        event["recurrence_id"] = parse_time(value, params)
    elif name == "EXDATE":
        event["exdates"] += [parse_time(v, params) for v in value.split(",") if v]
    elif name == "RRULE":
        event["rrule"] = dict(p.split("=", 1) for p in value.upper().split(";") if "=" in p)
    elif name == "ATTENDEE":
        event["guests"] += 1
    elif name in ("SUMMARY", "LOCATION", "DESCRIPTION"):
        event[name.lower()] = unescape(value)
    elif name in ("UID", "STATUS"):
        event[name.lower()] = value


def aware(stamp, tz):
    return stamp.replace(tzinfo=tz or LOCAL)


def finish(event):
    if "end_raw" in event:
        stamp, tz = event.pop("end_raw")
        if event["zone"] is None:
            event["length"] = stamp - event["start"]
        else:
            event["length"] = aware(stamp, tz).astimezone(timezone.utc) - aware(event["start"], event["zone"]).astimezone(timezone.utc)
    else:
        event["length"] = event.get("duration", timedelta(days=1) if event["zone"] is None else timedelta(0))
    if event["zone"] is None and event["length"] < timedelta(days=1):
        event["length"] = timedelta(days=1)
    event["length"] = max(event["length"], timedelta(0))


def month_days(year, month, rule, default_day):
    last = calendar.monthrange(year, month)[1]
    days = None
    if "BYMONTHDAY" in rule:
        days = {d if d > 0 else last + 1 + d for d in map(int, rule["BYMONTHDAY"].split(","))}
    if "BYDAY" in rule:
        chosen = set()
        for item in rule["BYDAY"].split(","):
            m = re.fullmatch(r"([+-]?\d+)?(MO|TU|WE|TH|FR|SA|SU)", item)
            if not m:
                continue
            matching = [d for d in range(1, last + 1) if date(year, month, d).weekday() == DAYS.index(m[2])]
            if m[1]:
                n = int(m[1])
                index = n - 1 if n > 0 else len(matching) + n
                matching = [matching[index]] if 0 <= index < len(matching) else []
            chosen.update(matching)
        days = chosen if days is None else days & chosen
    if days is None:
        days = {default_day}
    return sorted(d for d in days if 1 <= d <= last)


def occurrences(event, window_end):
    """Yield naive start times, in order, up to window_end (naive)."""
    start, rule = event["start"], event.get("rrule")
    if not rule:
        yield start
        return
    freq = rule.get("FREQ")
    step = max(1, int(rule.get("INTERVAL", 1)))
    count = int(rule["COUNT"]) if "COUNT" in rule else None
    until = None
    if "UNTIL" in rule:
        stamp, tz = parse_time(rule["UNTIL"], {})
        if tz is None:
            until = stamp + timedelta(days=1, seconds=-1)
        elif tz is timezone.utc and event["zone"] is not None:
            until = stamp.replace(tzinfo=tz).astimezone(event["zone"]).replace(tzinfo=None)
        else:
            until = stamp
    months = [int(m) for m in rule["BYMONTH"].split(",")] if "BYMONTH" in rule else None
    weekdays = [DAYS.index(d[-2:]) for d in rule["BYDAY"].split(",") if d[-2:] in DAYS] if "BYDAY" in rule else None
    positions = [int(p) for p in rule["BYSETPOS"].split(",")] if "BYSETPOS" in rule else None
    made = 0
    for period in range(0, 20000):
        n = period * step
        if freq == "DAILY":
            day = start + timedelta(days=n)
            first, days = day, [day]
            if weekdays is not None and day.weekday() not in weekdays:
                days = []
        elif freq == "WEEKLY":
            first = start - timedelta(days=start.weekday()) + timedelta(weeks=n)
            days = [first + timedelta(days=d) for d in sorted(set(weekdays or [start.weekday()]))]
        elif freq == "MONTHLY":
            index = start.year * 12 + start.month - 1 + n
            year, month = divmod(index, 12)
            if year > 9998:
                return
            first = start.replace(year=year, month=month + 1, day=1)
            days = [first.replace(day=d) for d in month_days(year, month + 1, rule, start.day)]
        elif freq == "YEARLY":
            year = start.year + n
            if year > 9998:
                return
            first = start.replace(year=year, month=1, day=1)
            days = [first.replace(month=m, day=d) for m in sorted(months or [start.month])
                    for d in month_days(year, m, rule, start.day)]
        else:
            yield start
            return
        if first > window_end:
            return
        if months:
            days = [d for d in days if d.month in months]
        if positions:
            days = [days[p - 1 if p > 0 else len(days) + p] for p in positions
                    if days and -len(days) <= p <= len(days) and p]
        for day in sorted(days):
            if day < start:
                continue
            if (until and day > until) or (count is not None and made >= count):
                return
            made += 1
            if day > window_end:
                return
            yield day


def instances(text, window_start, window_end):
    """Every occurrence that touches the window (aware datetimes)."""
    parsed = parse_events(text)
    moved = {}
    for event in parsed:
        if "recurrence_id" in event:
            stamp, tz = event["recurrence_id"]
            moved[aware(stamp, tz)] = event
    out = []

    def add(event, start, series):
        if event.get("status") == "CANCELLED":
            return
        tz = event["zone"]
        begins = aware(start, tz)
        if tz is None:
            ends = aware(start + event["length"], None)
        else:
            ends = (begins.astimezone(timezone.utc) + event["length"]).astimezone(tz)
        if begins < window_end and (ends > window_start or begins >= window_start):
            out.append({"event": event, "start": begins, "end": ends, "all_day": tz is None, "series": series})

    for event in parsed:
        if "recurrence_id" in event:
            add(event, event["start"], True)
            continue
        skipped = {aware(s, z if z is not None else event["zone"]) for s, z in event["exdates"]}
        limit = window_end.astimezone(event["zone"] or LOCAL).replace(tzinfo=None)
        for start in occurrences(event, limit):
            stamp = aware(start, event["zone"])
            if stamp in skipped or stamp in moved:
                continue
            add(event, start, "rrule" in event)
    return out


def time_line(name, stamp, all_day, tz_name=None):
    if all_day:
        return f"{name};VALUE=DATE:{stamp:%Y%m%d}"
    if tz_name == "UTC":
        return f"{name}:{stamp:%Y%m%dT%H%M%S}Z"
    return f"{name};TZID={tz_name or LOCAL_NAME}:{stamp:%Y%m%dT%H%M%S}"


def skip_line(event, shift=timedelta(0)):
    """One EXDATE line holding every skipped day, moved along by shift."""
    if event["zone"] is None:
        return "EXDATE;VALUE=DATE:" + ",".join(f"{s + shift:%Y%m%d}" for s, _ in event["exdates"])
    stamps = [(aware(s, z).astimezone(LOCAL).replace(tzinfo=None) + shift).replace(tzinfo=LOCAL).astimezone(timezone.utc)
              for s, z in event["exdates"]]
    return "EXDATE:" + ",".join(f"{s:%Y%m%dT%H%M%SZ}" for s in stamps)


def build(uid, title, start, end, all_day, location="", notes="", repeat=""):
    """start and end are naive local times; an all-day end is exclusive."""
    lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Pigeon//EN", "BEGIN:VEVENT",
             f"UID:{uid}", f"DTSTAMP:{datetime.now(timezone.utc):%Y%m%dT%H%M%SZ}",
             time_line("DTSTART", start, all_day), time_line("DTEND", end, all_day),
             "SUMMARY:" + escape(title)]
    if location:
        lines.append("LOCATION:" + escape(location))
    if notes:
        lines.append("DESCRIPTION:" + escape(notes))
    if repeat:
        lines.append("RRULE:FREQ=" + repeat.upper())
    lines += ["END:VEVENT", "END:VCALENDAR"]
    return "\r\n".join(map(fold, lines)) + "\r\n"


def edit_master(text, replace, append=()):
    """Swap whole property lines in the main event, leaving the rest alone."""
    out, block, inside, depth = [], [], False, 0
    done = False
    for line in unfold(text):
        name, _, value = split_line(line)
        if name == "BEGIN" and value.upper() == "VEVENT":
            inside, block, depth = True, [line], 0
            continue
        if not inside:
            out.append(line)
            continue
        block.append(line)
        if name == "BEGIN":
            depth += 1
        elif name == "END" and value.upper() != "VEVENT":
            depth -= 1
        elif name == "END":
            inside = False
            is_master = not any(split_line(b)[0] == "RECURRENCE-ID" for b in block)
            if is_master and not done:
                done = True
                kept, level = [], 0
                for item in block[:-1]:
                    key, _, _ = split_line(item)
                    if key == "BEGIN" and item != block[0]:
                        level += 1
                    drop = level == 0 and key in replace
                    if key == "END":
                        level -= 1
                    if not drop:
                        kept.append(item)
                added = [v for v in replace.values() if v] + list(append)
                block = [kept[0]] + added + kept[1:] + [block[-1]]
            out += block
    return "\r\n".join(map(fold, out)) + "\r\n"
