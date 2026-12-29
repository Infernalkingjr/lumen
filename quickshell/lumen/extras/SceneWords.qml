import QtQuick
import QtQuick.Layouts
import ".."

// "a rainy evening with a book": Ask's assistant picks a theme, colours, a wallpaper, a style and widgets from what's here.
// It's put on right away to look at, and kept as a scene or put back.
ExtraWindow {
    id: win
    extra: "scenewords"; title: "A scene from a sentence"; implicitWidth: 560; implicitHeight: 440
    property bool mine: false        // what Ask did last came from here
    property string note: ""
    readonly property bool busy: Ask.phase === "thinking" || Ask.phase === "doing" || Scenes.busy
    readonly property bool there: mine && Ask.phase === "done" && Ask.canUndo
    Component.onCompleted: Ask.look()
    Component.onDestruction: if (mine && Ask.phase === "thinking") Ask.stop()
    function go() { if (busy || !input.text.trim()) return; if (there) return; note = ""; mine = true; Ask.dress(input.text) }
    function keep() {
        try { const n = Scenes.save(name.text); Scenes.change(n, "apps"); note = "Kept as " + n; mine = false } catch (e) { note = e.message.replace(/^./, c => c.toUpperCase()) }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead { title: "A scene from a sentence"; warn: win.mine && Ask.phase === "error"; about: win.mine && Ask.phase === "error" ? Ask.say : win.note || "Say what it should feel like" }
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 46; radius: Theme.r(23); color: Theme.alpha(Theme.text, 0.07)
            TextInput { id: input; anchors { fill: parent; leftMargin: 18; rightMargin: 18 } verticalAlignment: TextInput.AlignVCenter; focus: true; clip: true; maximumLength: 400; enabled: !win.busy && !win.there; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(15); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                        onAccepted: win.go(); Component.onCompleted: forceActiveFocus()
                        Label { visible: !input.text; anchors.fill: parent; text: "A rainy evening with a book"; color: Theme.muted; font.pixelSize: Theme.px(15) } }
        }
        RowLayout {
            visible: win.mine && Ask.phase === "setup"; Layout.fillWidth: true; spacing: 6
            Label { text: Ask.ai.list.length ? "Which one should do it?" : "This needs Claude Code or OpenCode, and neither is here"; color: Theme.subtext; Layout.fillWidth: true }
            Repeater { model: Ask.ai.list; PillButton { required property var modelData; text: "Use " + modelData.name; primary: true; onClicked: Ask.choose(modelData.id) } }
        }
        RowLayout {
            visible: !win.there && Ask.phase !== "setup"; Layout.fillWidth: true
            Label { text: Ask.aiName ? "Sends your sentence, your settings and the names of your themes, wallpapers, widgets and apps to " + Ask.aiName : ""; color: Theme.subtext; font.pixelSize: Theme.px(11); wrapMode: Text.Wrap; Layout.fillWidth: true }
            PillButton { text: win.busy ? "One moment" : "Try it"; busy: win.busy && win.mine; primary: true; enabled: input.text.trim() !== "" && !win.busy; onClicked: win.go() }
        }
        ColumnLayout {
            visible: win.there; Layout.fillWidth: true; spacing: 8
            Label { text: Ask.say; visible: text !== ""; font.weight: Font.DemiBold; wrapMode: Text.Wrap; Layout.fillWidth: true }
            Repeater { model: win.there ? Ask.did.slice(0, 7) : []; RowLayout { required property var modelData; spacing: 10; Icon { name: modelData.icon; size: 17; color: Theme.accent } Label { text: modelData.say; Layout.fillWidth: true } } }
        }
        Item { Layout.fillHeight: true }
        RowLayout {
            visible: win.there; Layout.fillWidth: true; spacing: 8
            Rectangle { Layout.fillWidth: true; implicitHeight: 36; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.07)
                        TextInput { id: name; anchors { fill: parent; leftMargin: 14; rightMargin: 14 } verticalAlignment: TextInput.AlignVCenter; clip: true; maximumLength: 40; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); text: win.there ? input.text.trim().slice(0, 30).replace(/^./, c => c.toUpperCase()) : ""; onAccepted: win.keep() } }
            PillButton { text: "Put it back"; icon: "undo"; onClicked: { Ask.undo(); win.mine = false; win.note = "Back to how it was" } }
            PillButton { text: "Keep it"; primary: true; enabled: name.text.trim() !== ""; onClicked: win.keep() }
        }
    }
}
