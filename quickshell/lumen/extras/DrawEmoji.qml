import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "EmojiShapes.js" as Shapes

// Draw one roughly, and pick from the closest. Nothing you draw is kept
ExtraWindow {
    id: win
    extra: "drawemoji"; title: "Draw an emoji"; implicitWidth: 460; implicitHeight: 600
    property var lines: []
    property var found: []
    function copy(e) { Quickshell.execDetached(["wl-copy", "--", e]); Extras.shut("drawemoji"); Action.show("content_copy", e + " copied") }
    ColumnLayout {
        anchors.fill: parent; spacing: 12; focus: true
        Keys.onReturnPressed: if (win.found.length) win.copy(win.found[0])
        ToolHead {
            title: "Draw an emoji"; about: win.found.length ? "Click the one you meant. Enter takes the first" : "A heart, a cat, a house. " + Shapes.SHAPES.length + " of them so far"
            IconButton { icon: "undo"; visible: win.lines.length > 0; onClicked: { win.lines = win.lines.slice(0, -1); win.found = Shapes.find(win.lines, 10) } }
            IconButton { icon: "delete"; visible: win.lines.length > 0; onClicked: { win.lines = []; win.found = [] } }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(24); color: Theme.alpha(Theme.text, 0.05)
            Canvas {
                id: pad
                anchors.fill: parent
                property var now: win.lines
                onNowChanged: requestPaint()
                onPaint: { const c = getContext("2d"); c.reset(); c.strokeStyle = Theme.accent; c.lineWidth = 6; c.lineCap = "round"; c.lineJoin = "round"; for (const l of now) { c.beginPath(); c.moveTo(l[0][0], l[0][1]); for (const p of l) c.lineTo(p[0] + 0.01, p[1]); c.stroke() } }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.CrossCursor; preventStealing: true
                    onPressed: e => win.lines = [...win.lines, [[e.x, e.y]]].slice(-60)
                    onPositionChanged: e => { const l = win.lines[win.lines.length - 1]; if (l && l.length < 2000) win.lines = [...win.lines.slice(0, -1), [...l, [e.x, e.y]]] }
                    onReleased: win.found = Shapes.find(win.lines, 10)
                }
            }
        }
        Grid {
            Layout.alignment: Qt.AlignHCenter; columns: 5; spacing: 8; Layout.preferredHeight: 136
            Repeater {
                model: win.found
                Rectangle {
                    required property string modelData
                    required property int index
                    width: 76; height: 64; radius: Theme.r(18); color: Theme.alpha(index ? Theme.text : Theme.accent, over.containsMouse ? 0.2 : index ? 0.06 : 0.14)
                    Text { anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 32; font.family: "Noto Color Emoji" }
                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.copy(parent.modelData) }
                }
            }
        }
    }
}
