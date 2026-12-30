import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// A crash screen that isn't one. Any key or click ends it, and so does half a minute
Scope {
    id: root
    property bool on: false
    property int part: 0
    Connections { target: Extras; function onAct(id, what) { if (id === "fakecrash") wait.restart() } }
    Timer { id: wait; interval: Extras.opt("fakecrash", "wait") * 1000 + 10; onTriggered: if (!Sys.locked) { root.part = 0; root.on = true; out.restart() } }
    Timer { id: out; interval: 30000; onTriggered: root.on = false }
    Timer { interval: 700; repeat: true; running: root.on; onTriggered: root.part = Math.min(99, root.part + 3 + Math.floor(Math.random() * 9)) }
    Connections { target: Sys; function onLockedChanged() { root.on = false } }
    Variants {
        model: root.on ? Quickshell.screens : []
        PanelWindow {
            id: w
            required property var modelData
            screen: modelData; anchors { top: true; bottom: true; left: true; right: true } color: "#2a4d8f"; exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-joke"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            Item {
                anchors.fill: parent; focus: true; Keys.onPressed: e => { root.on = false; e.accepted = true }
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; cursorShape: Qt.BlankCursor; onPressed: root.on = false }
                Column {
                    x: parent.width * 0.12; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.6; spacing: parent.height * 0.03
                    Text { text: ":("; color: "white"; font.family: Theme.font; font.pixelSize: w.height * 0.16 }
                    Text { width: parent.width; wrapMode: Text.Wrap; text: "The computer ran into a duck and needs a moment. It's writing down what the duck said."; color: "white"; font.family: Theme.font; font.pixelSize: w.height * 0.032 }
                    Text { text: root.part + "% of the duck"; color: "white"; font.family: Theme.font; font.pixelSize: w.height * 0.032 }
                    Text { text: "Stop code: QUACK_NOT_HANDLED"; color: Qt.rgba(1, 1, 1, 0.75); font.family: Theme.font; font.pixelSize: w.height * 0.018 }
                }
            }
        }
    }
}
