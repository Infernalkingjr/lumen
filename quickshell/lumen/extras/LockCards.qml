import QtQuick
import Quickshell
import ".."

// The cards on Lumen's own lock screen. What's planned is only "Busy", and tasks are only counted, unless you ask for the words
Scope {
    id: root
    readonly property bool names: Extras.opt("lockcards", "names")
    readonly property var next: Extras.opt("lockcards", "events") ? Events.shown.find(e => e.isToday && !e.allDay) ?? null : null
    readonly property var today: Weather.days[0] ?? null
    readonly property int left: Todo.left
    readonly property var cards: [
        Extras.opt("lockcards", "weather") && Weather.ready ? { icon: Weather.icon(Weather.now.sky, Weather.night), title: Weather.temp + " " + Weather.sky, text: today ? "Up to " + Weather.deg(today.high) + ", down to " + Weather.deg(today.low) : Weather.place } : null,
        next ? { icon: "event", title: names ? String(next.title ?? "").slice(0, 80) : "Busy", text: next.time + (next.end ? " to " + Theme.time(new Date(next.end)) : "") } : null,
        Extras.opt("lockcards", "todo") && left > 0 ? { icon: "task_alt", title: left + " to do", text: names ? String(Todo.rows.find(r => !r.done)?.text ?? "").slice(0, 80) : "Unlock to see them" } : null
    ].filter(c => c)
    Timer { interval: 15 * 60000; repeat: true; running: Extras.opt("lockcards", "events") && Desktop.pigeon; triggeredOnStart: true; onTriggered: if (Date.now() - Events.checked > 14 * 60000) Events.ask() }
    LockFile { name: "cards"; text: JSON.stringify(root.cards) }
}
