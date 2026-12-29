import QtQuick
import ".."
import "IslandRules.js" as Rules

BarBit {
    readonly property var until: Rules.days(piece.now, Extras.opt("countdown", "date"))
    readonly property string name: Extras.opt("countdown", "name").trim()
    icon: "event_upcoming"; tint: Theme.accent
    text: until === null || until < 0 ? "" : (name ? name + " " : "") + (until === 0 ? "today" : until === 1 ? "tomorrow" : until + " days")
}
