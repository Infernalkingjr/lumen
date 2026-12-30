pragma Singleton
import QtQuick
import Quickshell

// Extra: what's in the next hour, for the marks on the island. From the calendar in Pigeon, the timetable and the focus timer
Singleton {
    id: s
    readonly property bool on: Extras.on("marks")
    readonly property date now: clock.date
    readonly property var list: {
        if (!on) return [];
        const t = now.getTime(), out = [], day = Qt.formatDate(now, "yyyy-MM-dd"), put = (at, title, icon, tone) => { const min = Math.ceil((at - t) / 60000); if (min >= 0 && min <= 60) out.push({ at: at, min: min, title: title, icon: icon, tone: tone }) };
        for (const e of Events.events) if (!e.allDay && e.start.length > 10) put(new Date(e.start.length === 16 ? e.start + ":00" : e.start).getTime(), e.title || "No title", "event", "blue");
        for (const c of Classes.list) if (c.day === Classes.day) { const d = new Date(now); d.setHours(0, 0, 0, 0); put(d.getTime() + c.start * 60000, c.name + (c.room ? ", " + c.room : ""), "school", "accent"); put(d.getTime() + c.end * 60000, c.name + " ends", "school", "subtext") }
        if (Focus.on && !Focus.paused) put(Focus.end, "Focus ends", "timer", "green");
        return out.filter(m => m.at >= t - 30000).sort((a, b) => a.at - b.at).slice(0, 8);
    }
    function tint(m) { return Theme[m.tone] ?? Theme.accent }
    SystemClock { id: clock; enabled: s.on; precision: SystemClock.Minutes }
}
