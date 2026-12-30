import QtQuick
import ".."
import "StudyRules.js" as Rules

BarBit {
    readonly property var list: Rules.buses(Extras.opt("bus", "times"))
    readonly property var next: Rules.nextBus(list, piece.now, Extras.opt("bus", "within"))
    readonly property string what: Extras.opt("bus", "name").trim()
    icon: "directions_bus"; tint: next && next.left <= 5 ? Theme.yellow : Theme.accent
    text: !list ? "Type in the times" : !next ? "" : (what ? what + " " : "") + (next.left === 0 ? "now" : next.left < 60 ? (what ? "in " : "") + next.left + " min" : Theme.time(new Date(2000, 0, 1, 0, next.at)))
}
