import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import ".."

// Once a day, how much the battery holds of what it did when it was new. In ~/.config/lumen/battery-health.json
Scope {
    id: root
    property bool open: false
    property var days: []
    property var now: null
    property bool read: false
    Connections { target: Extras; function onAct(id, what) { if (id === "bathealth") root.open = !root.open } }
    Process { id: ask; running: true; command: [Lumen.home + "/.local/bin/lumen-sys", "battery"]; stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); root.days = j.days ?? []; root.now = j.now } catch (e) {} root.read = true } } }
    Timer { interval: 3 * 3600000; repeat: true; running: true; onTriggered: ask.running = true }
    LazyLoader {
        active: root.open
        ExtraWindow {
            id: win
            title: "Battery health"; implicitWidth: 640; implicitHeight: 400
            onClosed: root.open = false
            readonly property var days: root.days
            readonly property var last: days[days.length - 1] ?? null
            function when(d) { return new Date(d + "T12:00").getTime() }
            readonly property real begin: days.length ? when(days[0].day) : 0
            readonly property real wide: days.length > 1 ? when(last.day) - begin : 1
            readonly property real low: days.length ? Math.max(0, Math.floor((Math.min(...days.map(d => d.health)) - 3) / 5) * 5) : 0
            readonly property real high: days.length ? Math.min(120, Math.ceil((Math.max(...days.map(d => d.health)) + 2) / 5) * 5) : 100
            ColumnLayout {
                anchors.fill: parent; spacing: 14; focus: true
                Keys.onEscapePressed: root.open = false
                ToolHead {
                    title: win.last ? "The battery holds " + Math.round(win.last.health) + "%" : "Battery health"
                    about: !root.read ? "Looking" : !win.last ? "There's no battery that tells" : "Of what it did when it was new" + (win.last.cycles > 0 ? ". Charged " + win.last.cycles + " times" : "") + (win.days.length > 1 ? ". " + (win.days[0].health - win.last.health > 0.4 ? "Down " + (win.days[0].health - win.last.health).toFixed(1) + " since " : "About the same as on ") + Qt.formatDate(new Date(win.begin), "d MMMM yyyy") : "")
                }
                Item {
                    id: g
                    visible: win.days.length > 1; Layout.fillWidth: true; Layout.fillHeight: true
                    readonly property real gw: width - 44
                    readonly property real gh: height - 26
                    function px(d) { return 44 + (win.when(d.day) - win.begin) / win.wide * (gw - 8) }
                    function py(v) { return (win.high - v) / (win.high - win.low) * gh }
                    Repeater {
                        model: 4
                        Item {
                            required property int index
                            readonly property real v: win.low + (win.high - win.low) * index / 3
                            y: g.py(v); width: g.width
                            Rectangle { x: 44; width: g.gw; height: 1; color: Theme.alpha(Theme.text, 0.08) }
                            Label { y: -height / 2; text: Math.round(parent.v) + "%"; color: Theme.subtext; font.pixelSize: Theme.px(11) }
                        }
                    }
                    Shape {
                        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                        ShapePath { strokeColor: Theme.accent; strokeWidth: 2.5; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: win.days.map(d => Qt.point(g.px(d), g.py(d.health))) } }
                    }
                    Rectangle { visible: win.last !== null; x: (win.last ? g.px(win.last) : 0) - 5; y: (win.last ? g.py(win.last.health) : 0) - 5; width: 10; height: 10; radius: 5; color: Theme.accent; border.width: 2; border.color: Theme.bg }
                    Label { x: 44; anchors.bottom: parent.bottom; text: Qt.formatDate(new Date(win.begin), "d MMM yyyy"); color: Theme.subtext; font.pixelSize: Theme.px(11) }
                    Label { anchors { bottom: parent.bottom; right: parent.right } text: win.last ? Qt.formatDate(new Date(win.when(win.last.day)), "d MMM yyyy") : ""; color: Theme.subtext; font.pixelSize: Theme.px(11) }
                }
                Label { visible: win.days.length === 1; Layout.fillWidth: true; Layout.fillHeight: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: "The first day is written down. The line starts tomorrow, and says something after a few weeks"; color: Theme.subtext }
            }
        }
    }
}
