"""Calendars that are only a file or a link, such as a school's or a team's (.ics)."""
import re
from datetime import datetime, timedelta
from pathlib import Path

from .. import ics
from ..account import PigeonError
from . import net
from .base import Connector, action


class Calendars(Connector):
    id, name, icon = "calendars", "Calendar links", "event_upcoming"
    about = "Events from .ics links and files, such as a school calendar."
    item = {"one": "calendar", "many": "calendars", "label": "The .ics link, or a file on this computer", "secret": True}

    def prepare(self, value):
        value = re.sub(r"^webcal:", "https:", value)
        if not re.match(r"https?://", value):
            value = str(Path(value).expanduser().resolve())
        self._load(value, "The calendar")
        return value

    def title(self, value):
        found = re.search(r"^X-WR-CALNAME[^:]*:(.+)$", self._load(value, "The calendar"), re.M)
        return net.short(ics.unescape(found[1]), 60) if found else "Calendar"

    @staticmethod
    def _load(value, who):
        if re.match(r"https?://", value):
            text = net.text_of(*net.web(value, who))
        else:
            try:
                path = Path(value)
                if path.stat().st_size > net.LIMIT:
                    raise PigeonError(f"{who} is too big to read.")
                text = path.read_text(errors="replace")
            except OSError:
                raise PigeonError(f"{who} can't be opened. Has the file moved?") from None
        if "BEGIN:VCALENDAR" not in text:
            raise PigeonError(f"{who} isn't an .ics calendar.")
        return text

    @action("The calendars the user added")
    def calendars(self):
        return [i["name"] for i in self.items()]

    @action("What's planned", calendar="only this one; all if left out", start="first day, YYYY-MM-DD; today if left out", days="how many days")
    def events(self, calendar: str = "", start: str = "", days: int = 14):
        try:
            first = datetime.fromisoformat(start[:10]) if start else datetime.now().replace(hour=0, minute=0, second=0, microsecond=0)
        except ValueError:
            raise PigeonError("Write the day as YYYY-MM-DD.") from None
        first = first.replace(tzinfo=ics.LOCAL)
        out, problems = [], []
        for i in [self.picked(calendar)] if calendar else self.items():
            try:
                text = self._load(i.get("value") or self.secret("item:" + i["name"]), i["name"])
                for found in ics.instances(text, first, first + timedelta(days=max(1, min(days, 366)))):
                    e, form = found["event"], "%Y-%m-%d" if found["all_day"] else "%Y-%m-%dT%H:%M"
                    begin, end = ((t if found["all_day"] else t.astimezone(ics.LOCAL)).strftime(form) for t in (found["start"], found["end"]))
                    out.append({"title": e.get("summary", ""), "start": begin, "end": end, "location": e.get("location", ""), "calendar": i["name"]})
            except PigeonError as error:
                problems.append({"calendar": i["name"], "problem": str(error)})
        return {"events": sorted(out, key=lambda e: e["start"]), "problems": problems}
