import QtQuick
import Quickshell
import "when.js" as When
import ".."

// Half a minute of fireworks at midnight on New Year, once. Not when the computer wakes up later, and not over a game or the lock screen
Scope {
    id: f
    readonly property real last: 30
    property int seen: 0             // the last year that was greeted
    property bool on: false
    property string year: ""
    Kept { id: kept; name: "fireworks"; onRead: t => { const y = JSON.parse(t); if (Number.isInteger(y)) f.seen = y } }
    function start(y) { year = String(y); on = true; time = 0; run.restart() }
    function look() { const y = When.newYear(new Date(), seen); if (!y || !kept.ready || Game.on || Sys.locked) return; seen = y; kept.keep(y); start(y) }
    property real time: 0
    NumberAnimation { id: run; target: f; property: "time"; from: 0; to: f.last; duration: f.last * 1000; onFinished: f.on = false }
    SystemClock { precision: SystemClock.Minutes; onDateChanged: f.look() }
    Timer { running: true; interval: 1500; onTriggered: f.look() }        // Lumen started just after midnight
    readonly property bool wanted: Extras.opt("fireworks", "try")
    onWantedChanged: if (wanted) soon.start()
    Component.onCompleted: if (wanted) soon.start()
    Timer { id: soon; interval: 50; onTriggered: f.test() }
    function test() { if (wanted) { Extras.set("fireworks", "try", false); const d = new Date(); start(d.getMonth() ? d.getFullYear() + 1 : d.getFullYear()) } }
    Variants {
        model: f.on ? Quickshell.screens : []
        Overlay {
            id: o
            required property var modelData
            screen: modelData
            Item { id: word; anchors.fill: parent; visible: false; layer.enabled: true; Text { anchors.centerIn: parent; anchors.verticalCenterOffset: -parent.height * 0.1; text: f.year; color: "white"; font.family: "Inter"; font.pixelSize: parent.height * 0.36; font.weight: Font.Black; font.letterSpacing: parent.height * 0.012 } }
            ShaderEffect { anchors.fill: parent; readonly property real time: f.time; readonly property real last: f.last; readonly property size res: Qt.size(width, height); readonly property var word: word; fragmentShader: Qt.resolvedUrl("../live/fireworks.frag.qsb") }
        }
    }
}
