import QtQuick
import ".."

BarBit {
    readonly property var next: Events.shown.find(e => e.time !== "all day") ?? null
    icon: "event"; tint: Theme.blue; most: 180
    text: next ? (next.isToday ? "" : "Tomorrow ") + next.time + " " + next.title : ""
}
