import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "ThemeRules.js" as Rules

// Make a theme, or change one of your own. The whole island wears it while you do.
ColumnLayout {
    id: root
    property var from                // the theme it starts from
    readonly property string theirs: from?.made ? from.id : ""   // changing this one, not making a new one
    signal done()
    spacing: 12

    property var t: Rules.start(from)
    property string key: "accent"
    property bool sure: false
    property string problem
    readonly property string warning: Rules.warning(t)
    onTChanged: Theme.preview(t)
    Component.onCompleted: Theme.preview(t)
    Component.onDestruction: Theme.endPreview()

    function save() {
        if (saver.running) return;
        problem = "";
        saver.command = [Lumen.bin, "theme", "save"].concat(theirs ? [theirs] : []);
        saver.running = true;
        saver.write(JSON.stringify(Object.assign({}, t, { name: name.text.trim() || "My theme" })) + "\n");
        saver.stdinEnabled = false;
    }
    Process {
        id: saver
        stdinEnabled: true
        stdout: StdioCollector { id: savedId }
        stderr: StdioCollector { id: savedErr }
        onExited: code => {
            stdinEnabled = true;
            if (code !== 0) { root.problem = savedErr.text.trim().replace(/^lumen: /, "") || "It couldn't be saved"; return }
            Theme.keep();            // no flash of the old one until the new file is there
            Lumen.listThemes(); Lumen.setTheme(savedId.text.trim());
            root.done();
        }
    }

    RowLayout {
        Layout.fillWidth: true; spacing: 8
        IconButton { icon: "arrow_back"; onClicked: root.done() }
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 36; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.07)
            TextInput {
                id: name
                anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                verticalAlignment: TextInput.AlignVCenter
                text: root.theirs ? root.from.name : ""
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(14); font.weight: Font.DemiBold
                selectionColor: Theme.accent; selectedTextColor: Theme.accentFg; selectByMouse: true
                maximumLength: 40; clip: true
                Component.onCompleted: forceActiveFocus()
                onAccepted: root.save()
                Text { anchors.verticalCenter: parent.verticalCenter; visible: !name.text; text: "Name your theme"; color: Theme.muted; font: name.font }
            }
        }
        PillButton {
            visible: root.theirs !== ""
            text: root.sure ? "Really delete it?" : "Delete"; danger: root.sure
            onClicked: { if (!root.sure) { root.sure = true; return } Lumen.removeTheme(root.theirs); root.done() }
        }
        PillButton { text: "Save"; icon: "check"; primary: true; busy: saver.running; onClicked: root.save() }
    }

    RowLayout {
        Layout.fillWidth: true; Layout.fillHeight: true; spacing: 14
        GridLayout {
            columns: 2; columnSpacing: 8; rowSpacing: 8
            Layout.preferredWidth: 360; Layout.fillWidth: false; Layout.alignment: Qt.AlignTop
            Repeater {
                model: Rules.PICKED
                Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool sel: root.key === modelData[0]
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    implicitHeight: 54; radius: Theme.r(16)
                    color: hov.hovered ? Theme.surface2 : Theme.surface
                    border.width: sel ? 2 : 1; border.color: sel ? Theme.accent : Theme.alpha(Theme.text, 0.1)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                        spacing: 10
                        Rectangle { implicitWidth: 28; implicitHeight: 28; radius: Theme.r(14); color: root.t[row.modelData[0]]; border.width: 1; border.color: Theme.alpha(Theme.text, 0.2) }
                        ColumnLayout {
                            spacing: 0; Layout.fillWidth: true
                            Label { text: row.modelData[1]; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Label { text: root.t[row.modelData[0]]; color: Theme.subtext; font.pixelSize: Theme.px(11); font.family: Theme.mono }
                        }
                    }
                    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.key = row.modelData[0] }
                }
            }
        }
        ColourPicker {
            Layout.fillWidth: true; Layout.fillHeight: true
            value: root.t[root.key]
            onPicked: v => root.t = Rules.change(root.t, root.key, v)
        }
    }
    Label {
        text: root.problem || root.warning || "The shades in between follow the background and text."
        color: root.problem ? Theme.red : root.warning ? Theme.yellow : Theme.subtext
        font.pixelSize: Theme.px(12); Layout.fillWidth: true
    }
}
