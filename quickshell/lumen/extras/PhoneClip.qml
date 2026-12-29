import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import ".."

ExtraWindow {
    id: win
    extra: "phoneclip"; title: "To the phone"; implicitWidth: 460; implicitHeight: 300
    property string said: ""
    readonly property bool ok: Phone.known && Phone.on && Phone.phone.connected
    Component.onCompleted: { Phone.check(); read.running = true }
    Process { id: read; command: ["timeout", "3", "wl-paste", "--no-newline", "--type", "text"]; stdout: StdioCollector { id: clip } }
    Process { id: go; onExited: code => win.said = code === 0 ? "It's on the phone's clipboard" : "That didn't work" }
    ColumnLayout {
        anchors.fill: parent; spacing: 11
        Label { text: "What you copied"; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.07); clip: true
            Label { anchors { fill: parent; margins: 13 } verticalAlignment: Text.AlignTop; wrapMode: Text.Wrap; text: clip.text.slice(0, 600) || "No text on the clipboard"; color: clip.text ? Theme.text : Theme.muted }
        }
        Label { visible: text !== ""; text: win.said || (win.ok ? "" : Phone.note || (Phone.ready ? Phone.name + " isn't connected" : "")); color: Theme.subtext }
        PillButton { text: "Send to " + Phone.name; primary: true; busy: go.running; enabled: win.ok && clip.text !== "" && !go.running; onClicked: { win.said = ""; go.command = ["timeout", "30", "phone-link", "send", "--clip", "--to=" + Phone.name]; go.running = true } }
    }
}
