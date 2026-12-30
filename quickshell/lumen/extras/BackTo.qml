import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."
import "Round3Rules.js" as Rules

// After a break, a small card says what you were at, and takes you there
Scope {
    id: root
    readonly property bool on: WinLog.wanted
    property var was: null
    property var show: null
    // the last thing that was in front for a minute or more
    function last() { const l = WinLog.list; for (let i = l.length - 1; i >= 0 && i > l.length - 12; i--) if (l[i].s >= 60) return l[i]; return null }
    IdleMonitor {
        timeout: Extras.opt("backto", "after") * 60; respectInhibitors: false
        onIsIdleChanged: if (isIdle) { root.was = root.last(); root.show = null } else if (root.was) back.restart()
    }
    Timer { id: back; interval: 1500; repeat: true; onTriggered: { if (Sys.locked) return; stop(); if (!Game.on && !Lumen.dnd) root.show = root.was; root.was = null; gone.restart() } }       // first the lock
    Timer { id: gone; interval: 25000; onTriggered: root.show = null }
    LazyLoader {
        active: root.show !== null
        Nudge {
            name: "backto"
            ColumnLayout {
                width: parent.width; spacing: 3
                Label { text: "Before the break"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
                Label { text: root.show?.t || WinLog.name(root.show?.a ?? ""); font.pixelSize: Theme.px(16); font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label { text: WinLog.name(root.show?.a ?? "") + ", " + Rules.long(root.show?.s ?? 0); color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
                RowLayout {
                    Layout.topMargin: 8; spacing: 6
                    PillButton { text: "Go there"; icon: "arrow_forward"; primary: true; onClicked: { const e = root.show; root.show = null; WinLog.go(e) } }
                    PillButton { text: "Close"; onClicked: root.show = null }
                }
            }
        }
    }
}
