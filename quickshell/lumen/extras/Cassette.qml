import QtQuick
import Quickshell.Widgets
import ".."

// The song as a cassette: the tape goes from the left reel to the right one while it plays. A click plays or pauses.
Item {
    id: w
    implicitWidth: 288; implicitHeight: 178
    readonly property bool turning: Play.playing && !Desktop.covered && !Sys.locked && !LowPower.on
    property real turn: 0
    Timer { interval: 60; repeat: true; running: w.turning; onTriggered: w.turn = (w.turn + 8) % 360 }
    readonly property color shell: Theme.mix(Theme.surface2, Theme.text, 0.1)
    readonly property color dark: Theme.mix(Theme.bg, "#000000", 0.4)
    component Reel: Item {
        id: reel
        property real full: 0        // how much tape is on it
        width: 0; height: 0
        Rectangle { anchors.centerIn: parent; readonly property real r: Math.sqrt(17 * 17 + reel.full * (37 * 37 - 17 * 17)); width: r * 2; height: width; radius: r; color: "#2a2320" }
        Item {
            x: -13; y: -13; width: 26; height: 26
            rotation: -w.turn
            Rectangle { anchors.fill: parent; radius: 13; color: "#e8e6e1" }
            Rectangle { anchors.centerIn: parent; width: 16; height: 16; radius: 8; color: w.dark }
            Repeater { model: 6; Item { required property int index; x: 13; y: 13; rotation: index * 60; Rectangle { x: -1.5; y: 4; width: 3; height: 5; color: "#e8e6e1" } } }
        }
    }
    Rectangle { anchors.fill: parent; radius: Theme.r(12); color: w.shell; border.width: 1; border.color: Theme.alpha(Theme.text, 0.18) }
    Repeater { model: [[8, 8], [274, 8], [8, 164], [274, 164]]; Rectangle { required property var modelData; x: modelData[0]; y: modelData[1]; width: 6; height: 6; radius: 3; color: w.dark } }
    // the label, with the cover in its colours
    ClippingRectangle {
        x: 20; y: 14; width: 248; height: 112; radius: Theme.r(8); color: "#ece9e2"
        Rectangle { y: 40; width: parent.width; height: parent.height - 40; color: Theme.accent }
        Rectangle { y: 88; width: parent.width; height: 6; color: Theme.accent2 }
        Image { y: 40; width: parent.width; height: parent.height - 40; source: Play.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 496 }
        Label { x: 12; y: 5; width: parent.width - 24; text: Play.title; color: "#1c1b1a"; font.pixelSize: 13; font.weight: Font.Bold }
        Label { x: 12; y: 21; width: parent.width - 24; text: Play.artist; color: "#5b5852"; font.pixelSize: 11 }
    }
    // the window with the reels
    ClippingRectangle {
        x: 60; y: 62; width: 168; height: 50; radius: Theme.r(25); color: w.dark; border.width: 2; border.color: "#1c1b1a"
        Reel { x: 38; y: 25; full: Play.has ? 1 - Play.part : 1 }
        Reel { x: 130; y: 25; full: Play.has ? Play.part : 0 }
    }
    Rectangle { x: 62; y: 140; width: 164; height: 38; color: Theme.mix(w.shell, Theme.text, 0.08); Repeater { model: [22, 58, 100, 136]; Rectangle { required property int modelData; required property int index; x: modelData; y: 16; width: index % 3 ? 9 : 7; height: width; radius: 5; color: w.dark } } }
    MouseArea { anchors.fill: parent; enabled: Play.has; cursorShape: Qt.PointingHandCursor; onClicked: Play.toggle() }
}
