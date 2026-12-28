"""Find the date an email is talking about, in English or Korean."""
import re
from datetime import datetime, timedelta

MONTHS = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
MONTH = r"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"
EN_DAYS = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
KO_DAYS = "월화수목금토일"

DATES = [
    (re.compile(r"(?<!\d)(20\d\d)[-./]\s?(\d{1,2})[-./]\s?(\d{1,2})(?!\d)"), "ymd"),
    (re.compile(r"(?:(20\d\d)년\s*)?(\d{1,2})월\s*(\d{1,2})일"), "ymd"),
    (re.compile(rf"\b{MONTH}\.?\s+(\d{{1,2}})(?:st|nd|rd|th)?\b(?:,?\s+(20\d\d))?", re.I), "mdy"),
    (re.compile(rf"\b(\d{{1,2}})(?:st|nd|rd|th)?\s+(?:of\s+)?{MONTH}\b\.?(?:,?\s+(20\d\d))?", re.I), "dmy"),
]
TIME = re.compile(r"(오전|오후|저녁|밤)?\s*(?<!\d)(\d{1,2})시(?!간)(?:\s*(\d{1,2})분|\s*(반))?"
                  r"|(?<![\d:.])(\d{1,2}):(\d{2})(?!\d)\s*([ap])?\.?(?:m\b)?"
                  r"|(?<![\d:.,₩$])(\d{1,2})\s*([ap])\.?m\b", re.I)


def find_time(text, start, end):
    """The time nearest to the date, looking a little to each side."""
    best = None
    low = max(0, start - 30)
    for m in TIME.finditer(text[low:end + 60]):
        if m[2]:
            hour, minute = int(m[2]), 30 if m[4] else int(m[3] or 0)
            if m[1] in ("오후", "저녁", "밤") and hour < 12:
                hour += 12
            elif m[1] == "오전" and hour == 12:
                hour = 0
        else:
            hour, minute, half = (int(m[5]), int(m[6]), m[7]) if m[5] else (int(m[8]), 0, m[9])
            if half:
                if hour > 12:
                    continue
                hour = hour % 12 + (12 if half.lower() == "p" else 0)
        if hour > 23 or minute > 59:
            continue
        at = low + m.start()
        distance = max(0, at - end, start - low - m.end())
        if best is None or distance < best[0]:
            best = (distance, hour, minute)
    return best[1:] if best else None


def find_when(text, sent, now=None):
    """The first date in the text that hasn't passed, or None.

    sent is when the email was written, so "tomorrow" means its tomorrow.
    """
    now = now or datetime.now()
    text = text[:6000]
    found = []
    for pattern, order in DATES:
        for m in pattern.finditer(text):
            if order == "ymd":
                year, month, day = m[1], int(m[2]), int(m[3])
            else:
                name, day, year = (m[1], m[2], m[3]) if order == "mdy" else (m[2], m[1], m[3])
                month, day = MONTHS.index(name[:3].lower()) + 1, int(day)
            try:
                when = datetime(int(year or sent.year), month, day)
            except ValueError:
                continue
            if not year and when.date() < sent.date() - timedelta(days=60):
                try:
                    when = when.replace(year=when.year + 1)
                except ValueError:
                    continue
            found.append((m.start(), m.end(), when, True))
    for word, days in (("tomorrow", 1), ("tonight", 0), ("내일", 1), ("모레", 2)):
        for m in re.finditer(word, text, re.I):
            found.append((m.start(), m.end(), sent + timedelta(days=days), False))
    for m in re.finditer(r"\b(" + "|".join(EN_DAYS) + r")\b|([" + KO_DAYS + r"])요일", text, re.I):
        target = EN_DAYS.index(m[1].lower()) if m[1] else KO_DAYS.index(m[2])
        found.append((m.start(), m.end(), sent + timedelta(days=(target - sent.weekday()) % 7 or 7), False))

    for start, end, when, exact in sorted(found, key=lambda f: (not f[3], f[0])):
        time = find_time(text, start, end)
        if not exact and not time:
            continue  # "See you Friday" alone is too vague to suggest.
        when = when.replace(hour=time[0] if time else 0, minute=time[1] if time else 0, second=0, microsecond=0)
        if when.date() < now.date() or when > now + timedelta(days=730):
            continue
        return {"start": when.strftime("%Y-%m-%dT%H:%M"), "allDay": time is None}
    return None
