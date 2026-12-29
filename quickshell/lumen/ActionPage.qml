import QtQuick
import QtQuick.Layouts
import Quickshell
import "ActionRules.js" as Rules

// Settings → Action button: which key, and what a tap and a hold do.
ColumnLayout {
    id: page
    spacing: 8
    property string problem: ""
    readonly property var list: Rules.LIST.filter(a => !a.own)
    function stop() { Action.picking = false; wait.stop() }
    Component.onDestruction: Action.picking = false
    onVisibleChanged: if (!visible) stop()

    SetRow {
        icon: "keyboard_command_key"; title: "Key"; where: "action button copilot shortcut iphone"
        about: Action.picking ? "Press it now. If nothing happens, that key already does something else" : page.problem || (Action.key ? Action.keyName : "Off until you pick one")
        PillButton { text: "Copilot key"; primary: Prefs.actionKey === Rules.COPILOT; onClicked: { page.stop(); page.problem = ""; Prefs.set("actionKey", Rules.COPILOT) } }
        PillButton { Layout.preferredWidth: Theme.px(96); text: Action.picking ? "Cancel" : "Pick a key"; onClicked: if (Action.picking) page.stop(); else { page.problem = ""; Action.picking = true; wait.restart(); grab.forceActiveFocus() } }
        PillButton { visible: Prefs.actionKey !== ""; enabled: !Action.picking; icon: "close";     // nothing moves while it waits: a second click would land on another button
                     onClicked: { page.problem = ""; Prefs.set("actionKey", "") } }
        Item {
            id: grab
            onActiveFocusChanged: if (!activeFocus) page.stop()
            Keys.onShortcutOverride: e => e.accepted = Action.picking
            Keys.onPressed: e => {
                if (!Action.picking) return;
                e.accepted = true;
                if (e.isAutoRepeat) return;
                if (e.key === Qt.Key_Escape) { page.stop(); return }
                const mod = [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_CapsLock, Qt.Key_NumLock].includes(e.key);
                const typing = e.text !== "" || [Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Return, Qt.Key_Enter, Qt.Key_Backspace, Qt.Key_Delete, Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(e.key) || e.nativeScanCode < 66;
                if (mod) return;
                const k = Rules.key(e.nativeScanCode, { meta: !!(e.modifiers & Qt.MetaModifier), ctrl: !!(e.modifiers & Qt.ControlModifier), alt: !!(e.modifiers & Qt.AltModifier), shift: !!(e.modifiers & Qt.ShiftModifier) }, typing ? "type" : "free");
                page.stop();
                if (k) Prefs.set("actionKey", k); else page.problem = "That one is for typing. Try it with Super, Ctrl or Alt";
            }
        }
        Timer { id: wait; interval: 12000; onTriggered: page.stop() }
    }

    component Does: SetRow {
        id: does
        property string key
        readonly property var now: Rules.part(Prefs.all[key])
        property string find: ""
        when: Prefs.actionKey !== ""
        where: "action button " + page.list.map(a => a.name).join(" ")
        about: { const a = Rules.LIST.find(a => a.id === now.id); return now.id === "app" ? Action.app(now.arg)?.name ?? "Pick an app" : now.id === "scene" ? now.arg || "Pick a scene" : now.id === "run" ? now.arg || "Type a command" : a.name }
        PillButton { visible: does.now.id !== ""; text: "Try it"; onClicked: Action.act(Prefs.all[does.key]) }
        below: ColumnLayout {
            Layout.fillWidth: true; spacing: 10
            Flow {
                Layout.fillWidth: true; spacing: 6
                Repeater { model: page.list; PillButton { required property var modelData; implicitHeight: 28; icon: modelData.icon; text: modelData.name; primary: does.now.id === modelData.id; onClicked: if (!primary) Prefs.set(does.key, modelData.id + (modelData.more ? ":" : "")) } }
            }
            Rectangle {
                visible: does.now.id === "app" || does.now.id === "run"
                Layout.fillWidth: true; implicitHeight: 36; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.07)
                TextInput {
                    id: field
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 400
                    color: Theme.text; font.family: does.now.id === "run" ? "monospace" : Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                    readonly property string kind: does.now.id
                    onKindChanged: { text = kind === "run" ? does.now.arg : ""; does.find = "" }
                    Component.onCompleted: if (kind === "run") text = does.now.arg
                    onTextEdited: if (kind === "run") Prefs.set(does.key, "run:" + text); else does.find = text.trim().toLowerCase()
                    Label { visible: !field.text; anchors.fill: parent; text: field.kind === "run" ? "A command, like you'd type in a terminal" : "Search your apps"; color: Theme.muted }
                }
            }
            Flow {
                visible: does.now.id === "app"
                Layout.fillWidth: true; spacing: 6
                Repeater {
                    model: does.now.id !== "app" ? [] : DesktopEntries.applications.values.filter(e => !e.noDisplay && Rules.okDo("app:" + e.id) && (does.find ? e.name.toLowerCase().includes(does.find) : true)).sort((a, b) => a.name.localeCompare(b.name)).slice(0, 18)
                    PillButton { required property var modelData; implicitHeight: 28; text: modelData.name; primary: does.now.arg === modelData.id; onClicked: Prefs.set(does.key, "app:" + modelData.id) }
                }
            }
            Flow {
                visible: does.now.id === "scene"
                Layout.fillWidth: true; spacing: 6
                Repeater {
                    model: does.now.id !== "scene" ? [] : Scenes.all
                    PillButton { required property var modelData; implicitHeight: 28; text: modelData.name; primary: does.now.arg === modelData.name; onClicked: Prefs.set(does.key, "scene:" + modelData.name) }
                }
            }
        }
    }
    Does { key: "actionTap"; icon: "touch_app"; title: "Tap" }
    Does { key: "actionHold"; icon: "timer"; title: "Hold" }
    Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }     // an empty layout keeps its old height
}
