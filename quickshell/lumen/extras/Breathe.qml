import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// A circle to breathe with
ExtraWindow {
    id: win
    extra: "breathe"; title: "Breathe"; implicitWidth: 420; implicitHeight: 500
    readonly property var ways: ({ even: [4, 0, 4, 0], box: [4, 4, 4, 4], sleep: [4, 7, 8, 0] })
    readonly property var way: ways[Extras.opt("breathe", "way")]
    readonly property var words: ["In", "Hold", "Out", "Hold"]
    property int step: 0
    property int count: way[0]
    property int rounds: 0
    readonly property bool full: step === 0 || step === 1
    onWayChanged: { step = 0; count = way[0]; rounds = 0 }
    Timer {
        interval: 1000; repeat: true; running: win.backingWindowVisible
        onTriggered: {
            if (--win.count > 0) return;
            let s = win.step; do { s = (s + 1) % 4; if (s === 0) win.rounds++ } while (win.way[s] === 0);
            win.step = s; win.count = win.way[s];
        }
    }
    property bool started: false
    Component.onCompleted: started = true
    ColumnLayout {
        anchors.fill: parent; spacing: 8
        Item {
            id: room
            Layout.fillWidth: true; Layout.fillHeight: true
            readonly property real big: Math.min(width, height) * 0.92
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    anchors.centerIn: parent; width: room.big; height: width; radius: width / 2; color: Theme.accent; opacity: [0.12, 0.2, 1][index]
                    scale: win.started && win.full ? [1, 0.84, 0.68][index] : 0.36
                    // it moves because that's what you follow, also with animations off
                    Behavior on scale { NumberAnimation { duration: win.way[win.step] * 1000; easing.type: Easing.InOutSine } }
                }
            }
            Column {
                anchors.centerIn: parent
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: win.words[win.step]; color: Theme.accentFg; font.family: Theme.big; font.pixelSize: Theme.px(24); font.weight: Font.Bold }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: win.count; color: Theme.alpha(Theme.accentFg, 0.75); font.pixelSize: Theme.px(16); font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
            }
        }
        Label { Layout.alignment: Qt.AlignHCenter; text: win.rounds === 0 ? "Through your nose, slowly" : win.rounds === 1 ? "1 breath" : win.rounds + " breaths"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter; spacing: 6
            Repeater { model: Extras.get("breathe").opts[0].options; PillButton { required property var modelData; text: modelData.name; primary: Extras.opt("breathe", "way") === modelData.v; onClicked: Extras.set("breathe", "way", modelData.v) } }
        }
    }
}
