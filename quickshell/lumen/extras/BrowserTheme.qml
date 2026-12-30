import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// Makes a theme for Chrome, Chromium, Brave, Edge or Vivaldi out of the one that's on. It's a folder, and only they can put it in their browser
ExtraWindow {
    id: w
    extra: "browsertheme"; title: "Browser theme"; implicitWidth: 520; implicitHeight: 470
    property string folder: ""
    property bool failed: false
    Process {
        id: make
        command: ["timeout", "20", "python3", "-I", Quickshell.shellPath("extras/dye.py"), "browser"]
        stdout: StdioCollector { id: out }
        onExited: { try { w.folder = JSON.parse(out.text).folder ?? "" } catch (e) { w.folder = "" } w.failed = !w.folder }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 14
        // what it's going to look like
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 132; radius: Theme.r(16); color: Theme.surface; clip: true
            Rectangle { x: 14; y: 12; width: 150; height: 40; radius: 10; color: Theme.surface2; Label { x: 14; y: 7; text: "This tab"; font.pixelSize: 12 } }
            Label { x: 184; y: 20; text: "Another one"; color: Theme.subtext; font.pixelSize: 12 }
            Rectangle {
                y: 42; width: parent.width; height: 44; color: Theme.surface2
                Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10; Repeater { model: ["arrow_back", "arrow_forward", "refresh"]; Icon { required property string modelData; name: modelData; size: 18; color: Theme.subtext } } }
                Rectangle { x: 106; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 122; height: 28; radius: 14; color: Theme.bg; Label { x: 14; anchors.verticalCenter: parent.verticalCenter; text: "example.com"; font.pixelSize: 12 } }
            }
            Rectangle { y: 86; width: parent.width; height: 46; color: Theme.bg }
        }
        Label { text: "For Chrome, Chromium, Brave, Edge and Vivaldi"; font.weight: Font.Bold; font.pixelSize: Theme.px(15) }
        Repeater {
            model: ["Make the theme. It's a folder with your colours in it.", "In the browser, go to chrome://extensions and switch on Developer mode, top right.", "Press Load unpacked and pick that folder."]
            RowLayout {
                required property string modelData
                required property int index
                spacing: 12
                Label { text: index + 1; color: Theme.accent; font.weight: Font.Bold; font.pixelSize: Theme.px(16); Layout.preferredWidth: 14; Layout.alignment: Qt.AlignTop }
                Label { text: modelData; wrapMode: Text.Wrap; Layout.fillWidth: true }
            }
        }
        Item { Layout.fillHeight: true }
        Label { text: w.failed ? "It couldn't be made" : w.folder ? w.folder.replace(Lumen.home, "~") : "Another theme later? Make it again and press reload in the browser."; color: w.failed ? Theme.red : Theme.subtext; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
        RowLayout {
            spacing: 8
            PillButton { text: w.folder ? "Make it again" : "Make the theme"; icon: "palette"; primary: !w.folder; busy: make.running; onClicked: make.running = true }
            PillButton { visible: w.folder !== ""; text: "Copy where it is"; icon: "content_copy"; primary: true; onClicked: Quickshell.clipboardText = w.folder }
            PillButton { visible: w.folder !== ""; text: "Open"; icon: "folder_open"; onClicked: Quickshell.execDetached(["xdg-open", w.folder.replace(/\/[^/]*$/, "")]) }
        }
    }
}
