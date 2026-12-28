import QtQuick
import QtQuick.Layouts

// Super+Period: type what you want. Enter does it, Ctrl+Z takes it back.
Item {
    id: root
    implicitWidth: 600
    implicitHeight: col.implicitHeight + 28
    readonly property bool busy: Ask.phase === "thinking" || Ask.phase === "doing"
    property var ready: null         // what Enter does right away
    property int picked: 0
    readonly property var examples: ["Make it cozy and dark", "Do not disturb on and volume 30", "Find my math homework", "Something like the ocean, with the dock"]
    Component.onCompleted: { Ask.look(); input.forceActiveFocus() }
    Component.onDestruction: Ask.stop()
    function go() {
        if (busy) return;
        if (Ask.phase === "find" && !input.text.trim()) { if (Ask.found[picked]) Ask.openFile(Ask.found[picked]); return }
        if (!input.text.trim()) { if (Ask.phase === "done") Lumen.close(); return }
        picked = 0; Ask.run(input.text); if (Ask.phase !== "setup" && Ask.phase !== "error") input.text = "";
    }
    // it goes away by itself once it's done, unless someone is still there
    Timer { interval: 5000; running: Ask.phase === "done" && !input.text && !over.hovered && !Scenes.busy; onTriggered: if (Lumen.panel === "ask") Lumen.close() }
    HoverHandler { id: over }

    component Line: RowLayout {
        id: line
        property string icon
        property string text
        property int index
        spacing: 12; Layout.fillWidth: true; Layout.leftMargin: 6; Layout.rightMargin: 6
        Rectangle { implicitWidth: 30; implicitHeight: 30; radius: Theme.r(10); color: Theme.alpha(Theme.accent, 0.18); Icon { anchors.centerIn: parent; name: line.icon; size: 17; color: Theme.accent } }
        Label { text: line.text; font.pixelSize: Theme.px(14); Layout.fillWidth: true }
    }
    // comes in from below, one after the other
    component Rising: Item {
        id: rise
        required property int index
        required property var modelData
        property bool faint: false
        Layout.fillWidth: true; implicitHeight: 32
        Line { id: l; anchors { left: parent.left; right: parent.right; leftMargin: 6; rightMargin: 6 } icon: rise.modelData.icon; text: rise.modelData.say; opacity: rise.faint ? 0.6 : 0
               transform: Translate { id: t; y: rise.faint ? 0 : 10 } }
        SequentialAnimation {
            running: !rise.faint
            PauseAnimation { duration: Theme.ms(60 * rise.index) }
            ParallelAnimation { NumberAnimation { target: l; property: "opacity"; to: 1; duration: Theme.ms(240) } NumberAnimation { target: t; property: "y"; to: 0; duration: Theme.ms(320); easing.type: Easing.OutCubic } }
        }
    }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
        spacing: 10
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 46; radius: Theme.r(23); color: Theme.alpha(Theme.text, 0.07); clip: true
            RowLayout {
                anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                spacing: 10
                Icon { name: "chat"; size: 20; color: Theme.accent }
                TextInput {
                    id: input
                    Layout.fillWidth: true
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(16); clip: true; focus: true; maximumLength: 1000
                    selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                    onTextChanged: { root.ready = Ask.preview(text); if (text && (Ask.phase === "done" || Ask.phase === "error")) Ask.phase = "" }
                    Keys.onReturnPressed: root.go()
                    Keys.onEnterPressed: root.go()
                    Keys.onUpPressed: { if (Ask.phase === "find") root.picked = Math.max(0, root.picked - 1); else if (!text) text = Ask.asked }
                    Keys.onDownPressed: root.picked = Math.min(Ask.found.length - 1, root.picked + 1)
                    Keys.onPressed: e => { if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier) && !text) { Ask.undo(); e.accepted = true } }
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: !input.text; text: root.busy ? Ask.asked : "What do you want?"; color: Theme.muted; font: input.font; elide: Text.ElideRight; width: parent.width; textFormat: Text.PlainText }
                }
            }
            // a light that runs along the bottom while it thinks
            Rectangle {
                visible: Ask.phase === "thinking"
                height: 2; radius: 1; width: 130; y: parent.height - 2; color: Theme.accent
                SequentialAnimation on x { running: Ask.phase === "thinking" && Prefs.animations; loops: Animation.Infinite; NumberAnimation { from: -130; to: 572; duration: 1100; easing.type: Easing.InOutSine } }
            }
        }

        // nothing typed yet
        ColumnLayout {
            visible: Ask.phase === "" && !input.text
            spacing: 2; Layout.fillWidth: true
            Repeater {
                model: root.examples
                Rectangle {
                    id: ex
                    required property string modelData
                    Layout.fillWidth: true; implicitHeight: 32; radius: Theme.r(12); color: Theme.alpha(Theme.text, exh.hovered ? 0.07 : 0)
                    Label { anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 } text: ex.modelData; color: Theme.subtext }
                    HoverHandler { id: exh; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { input.text = ex.modelData; input.forceActiveFocus() } }
                }
            }
        }
        // understood without AI: what Enter will do
        Repeater { model: Ask.phase === "" && root.ready ? root.ready.filter(a => a.say) : []; Rising { faint: true } }
        Label { visible: Ask.phase === "" && input.text !== "" && !root.ready; text: Ask.aiName ? "Enter asks " + Ask.aiName : "Enter"; color: Theme.muted; font.pixelSize: Theme.px(12); Layout.leftMargin: 14 }

        // which AI, the first time it's needed
        ColumnLayout {
            visible: Ask.phase === "setup"
            spacing: 8; Layout.fillWidth: true; Layout.leftMargin: 6; Layout.rightMargin: 6
            Label { text: Ask.ai.list.length ? "That one needs AI" : "That one needs AI, and there's none here"; font.pixelSize: Theme.px(15); font.weight: Font.Bold }
            Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; text: Ask.ai.list.length ? "It gets what you type, your settings, and the names of your apps, themes, wallpapers, widgets and scenes. Never your files or what's in your windows. It can only pick from what Lumen can do."
                                                                                                                    : "Install Claude Code or OpenCode and sign in. Short ones like \"dock on\" or \"volume 30\" work without it." }
            RowLayout {
                spacing: 8
                Repeater { model: Ask.ai.list; PillButton { required property var modelData; text: "Use " + modelData.name; primary: true; onClicked: Ask.choose(modelData.id) } }
                PillButton { text: "No AI"; onClicked: { Ask.choose("off"); Ask.phase = "" } }
            }
        }

        // what happened
        Label { visible: text !== "" && ["done", "doing", "error", "find"].includes(Ask.phase); text: Ask.say; wrapMode: Text.Wrap; maximumLineCount: 4; font.pixelSize: Theme.px(14); font.weight: Font.DemiBold; color: Ask.phase === "error" ? Theme.yellow : Theme.text
                Layout.fillWidth: true; Layout.leftMargin: 6; Layout.rightMargin: 6 }
        Repeater { model: ["done", "doing", "find"].includes(Ask.phase) ? Ask.did.filter(a => a.kind !== "find") : []; Rising {} }
        Repeater {
            model: Ask.phase === "find" ? Ask.found : []
            Rectangle {
                id: file
                required property var modelData
                required property int index
                Layout.fillWidth: true; implicitHeight: 46; radius: Theme.r(14); color: root.picked === index ? Theme.alpha(Theme.accent, 0.18) : "transparent"
                Line {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 6; rightMargin: 14 }
                    icon: file.modelData.folder ? "folder" : "draft"; text: file.modelData.name
                    Label { text: file.modelData.in; color: Theme.subtext; font.pixelSize: Theme.px(11); elide: Text.ElideMiddle; Layout.maximumWidth: 230 }
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) root.picked = file.index }
                TapHandler { onTapped: Ask.openFile(file.modelData) }
            }
        }
        RowLayout {
            visible: (Ask.phase === "done" || Ask.phase === "") && Ask.canUndo && !input.text
            Layout.fillWidth: true; Layout.leftMargin: 6
            Label { text: Ask.phase === "" ? "Last: " + Ask.asked : "Ctrl+Z"; color: Theme.muted; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
            PillButton { text: "Undo"; icon: "undo"; onClicked: { Ask.undo(); input.forceActiveFocus() } }
        }
    }
}
