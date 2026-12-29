import QtQuick
import QtQuick.Shapes
import Quickshell.Io
import ".."
import "IslandRules.js" as Rules

// A small arc with the sun on it, and when it goes down, or comes up again
Item {
    id: s
    property var piece
    readonly property bool shown: next !== null
    readonly property var typed: Rules.spot(Extras.opt("sun", "where"))
    property var guess: null         // the time zone's city
    readonly property var at: typed ?? guess
    readonly property real now: piece.now.getTime()
    readonly property var today: at ? Rules.sun(now, at[0], at[1]) : null
    readonly property var tomorrow: at ? Rules.sun(now + 86400000, at[0], at[1]) : null
    readonly property bool up: today !== null && now >= today[0] && now < today[1]
    readonly property var next: !today ? null : now < today[0] ? today[0] : now < today[1] ? today[1] : tomorrow ? tomorrow[0] : null
    readonly property real part: up ? (now - today[0]) / (today[1] - today[0]) : 0
    implicitWidth: row.implicitWidth; implicitHeight: 24
    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter; spacing: 6
        Item {
            width: 26; height: 14; anchors.verticalCenter: parent.verticalCenter
            Shape {
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: Theme.alpha(Theme.text, 0.35); strokeWidth: 1.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: 13; centerY: 13; radiusX: 11; radiusY: 11; startAngle: 180; sweepAngle: 180 } }
            }
            Rectangle { visible: s.up; width: 7; height: 7; radius: 3.5; color: Theme.yellow; x: 13 - 11 * Math.cos(Math.PI * s.part) - 3.5; y: 13 - 11 * Math.sin(Math.PI * s.part) - 3.5 }
        }
        Icon { visible: !s.up; anchors.verticalCenter: parent.verticalCenter; name: "arrow_upward"; size: 13; color: Theme.subtext }
        Icon { visible: s.up; anchors.verticalCenter: parent.verticalCenter; name: "arrow_downward"; size: 13; color: Theme.subtext }
        Label { anchors.verticalCenter: parent.verticalCenter; text: s.next ? Theme.time(new Date(s.next)) : ""; font.family: Theme.bar; font.pixelSize: Theme.barPx(12); font.features: { "tnum": 1 } }
    }
    Process {
        running: s.typed === null
        command: ["sh", "-c", 'readlink -f /etc/localtime; cat /usr/share/zoneinfo/zone1970.tab']
        stdout: StdioCollector { onStreamFinished: { const i = text.indexOf("\n"); s.guess = Rules.zoneSpot(text.slice(i + 1), text.slice(0, i).replace(/^.*\/zoneinfo\/((posix|right)\/)?/, "")) } }
    }
}
