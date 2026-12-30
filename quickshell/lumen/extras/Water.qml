import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "StudyRules.js" as Rules

// A glass of water every so often, and how many it was today
Scope {
    id: root
    property bool open: false
    property var count: ({ day: "", n: 0 })
    readonly property int goal: Extras.opt("water", "goal")
    readonly property int n: count.day === School.today ? count.n : 0
    function drink() { count = { day: School.today, n: Math.min(40, n + 1) }; kept.keep(count); root.open = true; done.restart() }
    Own { id: kept; name: "water"; onRead: t => { const j = JSON.parse(t); if (Rules.real(j.day) && j.n >= 0 && j.n <= 40) root.count = { day: j.day, n: Math.round(j.n) } } }
    UseTimer { every: Extras.opt("water", "every"); rests: false; open: root.open; can: root.n < root.goal; onDue: { root.open = true; done.stop(); gone.restart() } }
    Connections { target: Extras; function onAct(id) { if (id === "water") root.drink() } }
    Timer { id: gone; interval: 60000; onTriggered: root.open = false }
    Timer { id: done; interval: 2200; onTriggered: root.open = false }
    LazyLoader {
        active: root.open && !Sys.locked
        Nudge {
            name: "water"; wide: 430
            RowLayout {
                width: parent.width; spacing: 14
                Item {
                    implicitWidth: 34; implicitHeight: 46
                    // a glass, as full as the day is
                    Canvas { id: g; anchors.fill: parent; readonly property real full: Math.min(1, root.n / root.goal); onFullChanged: requestPaint(); onPaint: { const c = getContext("2d"); c.reset(); const side = y => 2 + 5 * (y / 46), top = 44 - 38 * full; c.fillStyle = Theme.alpha(Theme.blue, 0.75); if (full > 0) { c.beginPath(); c.moveTo(side(top) + 1, top); c.lineTo(33 - side(top), top); c.lineTo(33 - side(44), 44); c.lineTo(side(44) + 1, 44); c.closePath(); c.fill() } c.strokeStyle = Theme.text; c.lineWidth = 2; c.lineJoin = "round"; c.beginPath(); c.moveTo(2, 2); c.lineTo(7, 44); c.lineTo(27, 44); c.lineTo(32, 2); c.stroke() } }
                }
                ColumnLayout { spacing: 1; Layout.fillWidth: true; Label { Layout.fillWidth: true; text: done.running ? (root.n >= root.goal ? "That's all for today" : "Good") : "A glass of water?"; font.pixelSize: Theme.px(15); font.weight: Font.DemiBold } Label { Layout.fillWidth: true; text: root.n + " of " + root.goal + " today"; color: Theme.subtext; font.pixelSize: Theme.px(12) } }
                PillButton { visible: !done.running; text: "Later"; onClicked: root.open = false }
                PillButton { visible: !done.running; text: "Had one"; primary: true; onClicked: root.drink() }
            }
        }
    }
}
