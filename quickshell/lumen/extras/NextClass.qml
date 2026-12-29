import QtQuick
import ".."
import "IslandRules.js" as Rules

BarBit {
    readonly property var on: Classes.at.now
    readonly property var next: Classes.at.next
    function room(c) { return c.room ? ", " + c.room : "" }
    icon: "school"; tint: Theme.green; most: 240
    text: !Classes.list.length ? "Add your classes" : on ? on.name + room(on) + " · " + Rules.span(on.end - Classes.minute) + " left"
        : next ? next.name + room(next) + " · " + (next.start - Classes.minute <= 60 ? "in " + Rules.span(next.start - Classes.minute) : Theme.time(new Date(2000, 0, 1, 0, next.start))) : ""
    taps: true; onTapped: { if (!Extras.on("timetable")) Extras.setOn("timetable", true); Extras.open("timetable") }
}
