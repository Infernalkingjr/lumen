import QtQuick
import ".."
import "ToolRules.js" as Rules

// When the last backup was. A click makes a new one
BarBit {
    readonly property var last: Backups.last
    readonly property real days: last ? (piece.now.getTime() / 1000 - last.at) / 86400 : 99
    icon: Backups.busy ? "sync" : "backup"; tint: days > 14 ? Theme.yellow : Theme.green; taps: true
    text: Backups.busy ? Math.round(Backups.at * 100) + "%" : last ? Rules.ago(last.at * 1000, piece.now.getTime()).replace(/^./, c => c.toUpperCase()) : "No backup"
    onTapped: Backups.run()
}
