import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// A short sleep: the screen goes dark, notifications wait, and it gets light again when it's over
Scope {
    id: root
    property real end: 0
    property real now: 0
    readonly property bool on: end > 0
    property bool quiet: false       // do not disturb was turned on from here
    function start(min) { Extras.shut("nap"); now = Date.now(); end = now + min * 60000; if (!Lumen.dnd) { Lumen.dnd = true; quiet = true } }
    function stop() { end = 0; if (quiet) { Lumen.dnd = false; quiet = false } }
    Component.onDestruction: stop()
    Timer { interval: 1000; repeat: true; running: root.on; onTriggered: { root.now = Date.now(); if (root.now - root.end > 900000) root.stop() } }
    // the last minute is for the light
    WakeUp { dark: root.on; light: root.on && root.end - root.now < 60000 ? Math.max(0.02, Math.min(1, 1 - (root.end - root.now) / 60000)) : 0; loud: root.on && root.now >= root.end; words: loud ? "Time to get up" : ""; until: root.on ? "Until " + Theme.time(new Date(root.end)) : ""; onStop: root.stop(); onLater: { root.end = Date.now() + 600000; root.now = Date.now() } }
    LazyLoader {
        active: Extras.windows.includes("nap")
        ExtraWindow {
            extra: "nap"; title: "Nap"; implicitWidth: 400; implicitHeight: 230
            ColumnLayout {
                anchors.fill: parent; spacing: 12
                ToolHead { title: "Nap"; about: "The screen goes dark and wakes you with light. It isn't locked" }
                GridLayout {
                    columns: 4; Layout.fillWidth: true; columnSpacing: 8
                    Repeater {
                        model: [[10, "Quick"], [20, "Best"], [30, "Longer"], [90, "Whole round"]]
                        Rectangle { id: b; required property var modelData; Layout.fillWidth: true; implicitHeight: 84; radius: Theme.r(18); color: over.containsMouse ? Theme.alpha(Theme.accent, 0.25) : Theme.alpha(Theme.text, 0.06)
                                    ColumnLayout { anchors.centerIn: parent; spacing: 0; Label { Layout.alignment: Qt.AlignHCenter; text: b.modelData[0]; font.family: Theme.big; font.pixelSize: Theme.px(28); font.weight: Font.Bold } Label { Layout.alignment: Qt.AlignHCenter; text: b.modelData[1]; color: Theme.subtext; font.pixelSize: Theme.px(11) } }
                                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.start(b.modelData[0]) } }
                    }
                }
                Label { text: "Minutes. After longer than 30 you're in deep sleep, and getting up is harder."; color: Theme.muted; font.pixelSize: Theme.px(11); Layout.fillWidth: true; wrapMode: Text.Wrap }
            }
        }
    }
}
