"""Reads "math homework friday 5pm" into a task or an event, without AI. English only.

Words leave the text only when they stand at its end (or its start, with a
time) and can't mean much else. When it's likely but not sure, the date is set
and the words stay. When it's a guess, nothing happens.
"""
import re
from datetime import datetime, timedelta

from .dates import EN_DAYS, MONTH, MONTHS

SHORT = {"mon": 0, "tue": 1, "tues": 1, "wed": 2, "weds": 2, "thu": 3, "thur": 3, "thurs": 3, "fri": 4, "sat": 5, "sun": 6}
DAY = "|".join(EN_DAYS)
TOMORROW = r"tomorrow|tommorrow|tommorow|tomorow|tmrw|tmr"
CLOCK = r"(?P<h>1[0-2]|0?[1-9])(?::(?P<m>[0-5]\d))?\s?(?P<half>[ap])\.?m\.?"
CLOCK24 = r"(?P<h>[01]?\d|2[0-3]):(?P<m>[0-5]\d)"
NUMBER = {"a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6}
COUNT = r"(?P<n>\d{1,3}|an?|one|two|three|four|five|six)"
# After these, a day or time isn't when the task is due: "until friday", "black friday", "monday to friday".
NOT_DUE = set("for the of and or to than last until till before since after from past - – — & + black good cyber super blue freaky ash fat palm every each".split())

# (what it gives, pattern, how sure). "with" needs a day or time beside it; "after" needs the day right before it.
PARTS = [
    ("date", rf"(?:(?:on|by|due)\s+)?(?P<word>today|{TOMORROW})", "sure"),
    ("date", r"(?:by\s+)?(?P<word>tonight)", "sure"),
    ("date", r"(?P<word>(?:the\s+)?day\s+after\s+tomorrow)", "sure"),
    ("date", rf"(?:(?:on|by|due)\s+)?(?:(?P<next>next|this)\s+)?(?P<day>{DAY})", "sure"),
    ("date", rf"(?:on|by|due|next|this)\s+(?P<day>{'|'.join(SHORT)})", "sure"),
    ("date", rf"(?P<day>{'|'.join(SHORT)})", "with"),
    ("date", r"(?P<word>next\s+week)", "sure"),
    ("date", r"(?:(?:on|by|due)\s+)?(?P<iso>20\d\d-\d\d-\d\d)", "sure"),
    ("date", rf"(?:(?:on|by|due)\s+)?(?P<month>{MONTH})\.?\s+(?P<num>\d{{1,2}})(?:st|nd|rd|th)?(?:,?\s+(?P<year>20\d\d))?", "sure"),
    ("date", rf"(?:(?:on|by|due)\s+)?(?P<num>\d{{1,2}})(?:st|nd|rd|th)?\s+(?:of\s+)?(?P<month>{MONTH})(?:,?\s+(?P<year>20\d\d))?", "sure"),
    ("date", r"(?:on|by|due)\s+the\s+(?P<num>\d{1,2})(?:st|nd|rd|th)", "sure"),
    ("date", r"(?:on|by|due)\s+(?P<m1>\d{1,2})/(?P<m2>\d{1,2})", "sure"),
    ("time", rf"(?:(?:at|by)\s+)?{CLOCK}", "sure"),
    ("time", rf"(?:at|by)\s+(?:{CLOCK24}|(?P<noon>noon))", "sure"),
    ("time", rf"(?:{CLOCK24}|(?P<noon>noon))", "after"),
    ("time", r"at\s+(?P<h>1[0-2]|[1-9])", "with"),
    ("repeat", r"(?P<every>every\s?day|daily)", "sure"),
    ("repeat", r"(?:on\s+)?(?P<every>every\s+weekday|weekdays)", "sure"),
    ("repeat", r"(?P<every>every\s+(?:week|month|year)|weekly|monthly|yearly)", "sure"),
    ("repeat", rf"every\s+(?P<day>{DAY}|{'|'.join(SHORT)})", "sure"),
    ("repeat", r"every\s+(?P<n>\d{1,3}|two|three|four|five|six|other)\s+(?P<unit>day|week|month|year)s?", "sure"),
]
AT_END = [(kind, re.compile(rf"(?:^|(?<=\s)|(?<=,)){p}[.!]?$", re.I), sure) for kind, p, sure in PARTS]
AT_START = [(kind, re.compile(rf"{p}(?=[\s,:])", re.I), sure) for kind, p, sure in PARTS]
WHEN = rf"(?P<word>today|{TOMORROW})|(?P<day>{DAY})|(?P<iso>20\d\d-\d\d-\d\d)|(?P<month>{MONTH})\s+(?P<num>\d{{1,2}})(?:st|nd|rd|th)?"
# Likely, but the words say more than the date, so they stay.
SOFT = [
    re.compile(rf"(?<!\S)(?:{WHEN}),?\s+(?:at\s+)?{CLOCK}(?!\S)", re.I),
    re.compile(rf"(?<!\S)(?P<word>{TOMORROW}|tonight)(?!\S)", re.I),
    re.compile(rf"(?<!\S)for\s+(?:{WHEN})$", re.I),
    re.compile(rf"(?<!\S)(?P<day>{DAY})\s+(?:morning|afternoon|evening|night)$", re.I),
    re.compile(rf"(?<!\S)in\s+{COUNT}\s+(?P<unit>minute|min|hour|day|week)s?$", re.I),
]
EVERY_NIGHT = re.compile(r"(?<!\S)every\s+(?:morning|afternoon|evening|night)$", re.I)


def date_of(m, now):
    """The day a match means, as a datetime at midnight, or None."""
    g, today = m.groupdict(), now.replace(hour=0, minute=0, second=0, microsecond=0)
    try:
        if g.get("word"):
            word = re.sub(r"\s+", " ", g["word"].lower())
            return today + timedelta(days=0 if word in ("today", "tonight") else 7 if word == "next week" else 2 if "after" in word else 1)
        if g.get("day"):
            day = g["day"].lower()
            target = EN_DAYS.index(day) if day in EN_DAYS else SHORT[day]
            ahead = (target - today.weekday()) % 7
            if (g.get("next") or "").lower() == "next" or re.match(r"next\s", m[0], re.I):  # The one in next week.
                return today + timedelta(days=7 - today.weekday() + target)
            return today + timedelta(days=ahead or 7)
        if g.get("iso"):
            return datetime.fromisoformat(g["iso"])
        if g.get("month"):
            month, day = MONTHS.index(g["month"][:3].lower()) + 1, int(g["num"])
            if g.get("year"):
                return datetime(int(g["year"]), month, day)
            when = datetime(today.year, month, day)
            return when if when >= today else when.replace(year=today.year + 1)
        if g.get("m1"):
            a, b = int(g["m1"]), int(g["m2"])
            when = datetime(today.year, *((b, a) if a > 12 else (a, b)))
            return when if when >= today else when.replace(year=today.year + 1)
        if g.get("num"):
            when = today
            for _ in range(62):
                if when.day == int(g["num"]):
                    return when
                when += timedelta(days=1)
    except ValueError:
        pass
    return None


def time_of(m):
    g = m.groupdict()
    if g.get("noon"):
        return 12, 0
    hour, minute = int(g["h"]), int(g.get("m") or 0)
    if g.get("half"):
        return hour % 12 + (12 if g["half"].lower() == "p" else 0), minute
    if ":" not in m[0] and hour < 8:  # "friday at 5" is hardly ever five in the morning.
        hour += 12
    return hour, minute


def repeat_of(m):
    g = m.groupdict()
    if g.get("every"):
        word = re.sub(r"\s+", " ", g["every"].lower())
        return {"every day": "daily", "everyday": "daily", "every weekday": "weekdays", "every week": "weekly", "every month": "monthly", "every year": "yearly"}.get(word, word)
    if g.get("day"):
        return "weekly"
    n = 2 if g["n"].lower() == "other" else NUMBER.get(g["n"].lower()) or int(g["n"])
    unit = g["unit"].lower()
    return {"day": "daily", "week": "weekly", "month": "monthly", "year": "yearly"}[unit] if n == 1 else f"{n} {unit}s" if n else None


def allowed(before):
    last = before.split()[-1].lower() if before.split() else ""
    return last not in NOT_DUE and not before.endswith(("-", "–", "—", "/"))


def peel(text, now):
    """Takes what it's sure of off the end. Gives (what's left, {kind: match}) or None."""
    rest, got, waiting = text.rstrip(), {}, None
    while True:
        for kind, pattern, sure in AT_END:
            m = pattern.search(rest)
            if not m or kind in got or not allowed(rest[:m.start()]) or not rest[:m.start()].strip(" ,"):
                continue
            if kind == "date" and not date_of(m, now) or kind == "repeat" and not repeat_of(m):
                continue
            if sure == "with" and kind == "date" and "time" not in got:
                continue
            if kind == "date" and got.get("repeat") and got["repeat"].groupdict().get("day"):
                continue
            if waiting and kind != "date" and kind != "repeat":
                continue
            before = rest, dict(got)
            got[kind], rest = m, rest[:m.start()].rstrip(" ,")
            if kind == "time" and (sure == "after" or sure == "with" and "date" not in got and "repeat" not in got):
                waiting = before
            elif waiting:
                waiting = None
            break
        else:
            break
    if waiting:  # A bare "3:16" with no day before it is just text.
        rest, got = waiting
    return rest, got


def read(text, now, lists=()):
    """What a task would be, and whether a date and a time were in the words."""
    text = re.sub(r"\s+", " ", str(text)).strip()
    found = {"text": text, "due": "", "repeat": "", "list": ""}
    names = {n.lower(): n for n in lists}
    for m in re.finditer(r"(?<!\S)#(\S+)(?!\S)", text):
        rest = " ".join((text[:m.start()] + text[m.end():]).split())
        if m[1].lower() in names and rest:
            found["list"], text = names[m[1].lower()], rest
            break
    rest, got = peel(text, now)
    if not got:  # "friday 5pm: math homework"
        head = {}
        left = text
        while True:
            for kind, pattern, sure in AT_START:
                m = pattern.match(left)
                if m and kind not in head and kind != "repeat" and (kind == "date" and sure != "with" and date_of(m, now) or kind == "time" and head and sure != "with"):
                    head[kind], left = m, left[m.end():].lstrip(" ,:")
                    break
            else:
                break
        if len(head) == 2 and left:
            rest, got = left, head
    found["text"] = rest if got else text
    day, time = date_of(got["date"], now) if "date" in got else None, time_of(got["time"]) if "time" in got else None
    if "repeat" in got:
        found["repeat"] = repeat_of(got["repeat"])
        if not day and got["repeat"].groupdict().get("day"):
            day = date_of(got["repeat"], now)
            if day - timedelta(days=7) == now.replace(hour=0, minute=0, second=0, microsecond=0) and (not time or time > (now.hour, now.minute)):
                day -= timedelta(days=7)
    if not got:
        for pattern in SOFT:
            m = pattern.search(text)
            if not m or not allowed(text[:m.start()]):
                continue
            g = m.groupdict()
            if g.get("unit"):
                n = NUMBER.get(g["n"].lower()) or int(g["n"])
                unit = g["unit"].lower()
                when = now + timedelta(**{{"min": "minute"}.get(unit, unit) + "s": n})
                found["due"] = when.strftime("%Y-%m-%d" if unit in ("day", "week") else "%Y-%m-%dT%H:%M")
                return found, True, "T" in found["due"]
            day, time = date_of(m, now), time_of(m) if g.get("h") else None
            if day:
                break
        else:
            if EVERY_NIGHT.search(text):
                found["repeat"] = "daily"
    if day and time and "date" in got and got["date"].groupdict().get("day") and day - timedelta(days=7) == now.replace(hour=0, minute=0, second=0, microsecond=0) \
            and time > (now.hour, now.minute) and not re.match(r"next\s", got["date"][0], re.I):
        day -= timedelta(days=7)  # "friday 5pm", said on Friday morning.
    dated, timed = bool(day), bool(time)
    if not day and (time or found["repeat"]):
        day = now.replace(hour=0, minute=0, second=0, microsecond=0)
        if time and time <= (now.hour, now.minute):
            day += timedelta(days=1)
        while found["repeat"] == "weekdays" and day.weekday() > 4:
            day += timedelta(days=1)
    if day:
        found["due"] = day.strftime("%Y-%m-%d") + (f"T{time[0]:02}:{time[1]:02}" if time else "")
    return found, dated, timed


def understand(text, now=None, lists=()):
    """{text, due, repeat, list}: what a task would be. Doesn't save anything."""
    return read(text, now or datetime.now(), lists)[0]


# "for 30 min", "for 1.5 hours", "for an hour" or "for 1h30", at the very end.
LENGTH = re.compile(r"\s+for\s+(?:(?P<h>\d{1,2})\s?h\s?(?P<m>[0-5]?\d)(?:\s?m(?:in)?)?|(?P<n>\d{1,4}(?:\.\d{1,2})?|an?)\s?(?P<unit>minutes?|mins?|m|hours?|hrs?|h))[.!]?$", re.I)


def length_of(m):
    """The minutes a match means, or 0 when that's nothing or more than a day."""
    if m["h"]:
        minutes = int(m["h"]) * 60 + int(m["m"])
    else:
        minutes = round((1 if m["n"][0] in "aA" else float(m["n"])) * (60 if m["unit"][0] in "hH" else 1))
    return minutes if minutes <= 24 * 60 else 0


def event(text, day, now=None):
    """{title, start, end, allDay, repeat, problem}: what an event would be on that day, if the words name no other. Doesn't save anything."""
    now = now or datetime.now()
    text = re.sub(r"\s+", " ", str(text)).strip()
    m = LENGTH.search(text)
    minutes = length_of(m) if m else 0
    found, dated, timed = read(text[:m.start()] if minutes else text, now)
    title = found["text"]
    if minutes and not timed:  # Then it's part of the name, such as "plank for 2 minutes".
        title += m[0]
    start = datetime.fromisoformat(found["due"]) if dated else datetime.fromisoformat(day)
    if timed and not dated:
        start = datetime.fromisoformat(f"{start:%Y-%m-%d}{found['due'][10:]}")
    end = start + (timedelta(minutes=minutes or 60) if timed else timedelta(days=1))
    good = found["repeat"] in ("", "daily", "weekly", "monthly", "yearly")
    return {"title": title, "start": start.strftime("%Y-%m-%dT%H:%M"), "end": end.strftime("%Y-%m-%dT%H:%M"), "allDay": not timed,
            "repeat": found["repeat"], "problem": "" if good else "Events can repeat daily, weekly, monthly or yearly."}
