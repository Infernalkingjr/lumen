import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "BindRules.js" as Rules

// Every keybinding, read from ~/.cache/lumen/keybinds.json (written by hypr/bindings.lua).
ColumnLayout {
    id: root
    spacing: 10

    property var own: []
    readonly property bool change: Extras.on("keys")          // then every row is what's really there, and most can be changed
    readonly property var all: change ? Shortcuts.rows : own
    property var asking: null        // { row, key, what }: that key does something already
    property string query: ""
    readonly property var shown: {
        const q = query.trim().toLowerCase();
        if (!q) return all;
        return all.filter(b => b.desc.toLowerCase().includes(q) || (change ? Rules.parts(b.keys) : pretty(b)).join(" ").toLowerCase().includes(q)
                               || b.section.toLowerCase().includes(q));
    }

    FileView {
        path: Lumen.home + "/.cache/lumen/keybinds.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.own = JSON.parse(text()) } catch (e) { root.own = [] } }
    }

    readonly property var names: ({
        "SUPER": "Super", "SHIFT": "Shift", "CTRL": "Ctrl", "ALT": "Alt", "RETURN": "Enter", "SPACE": "Space",
        "ESCAPE": "Esc", "TAB": "Tab", "PRINT": "Print", "DELETE": "Del", "BACKSPACE": "Backspace",
        "LEFT": "←", "RIGHT": "→", "UP": "↑", "DOWN": "↓", "comma": ",", "SLASH": "/", "grave": "`",
        "code:20": "-", "code:21": "=", "code:201": "Copilot", "mouse:272": "Drag", "mouse:273": "Right-drag",
        "mouse_down": "Scroll ↓", "mouse_up": "Scroll ↑"
    })
    function pretty(b) {
        return b.keys.split(/\s*\+\s*/).map(k => {
            const m = k.match(/^code:(1[0-9])$/);
            if (m) {
                const n = parseInt(m[1]) - 9;
                if (b.desc.includes("1–10")) return "1 … 0";
                if (b.desc.includes("1–5")) return "1 … 5";
                return String(n % 10);
            }
            if (names[k]) return names[k];
            if (k.startsWith("XF86")) return k.slice(4).replace(/([a-z])([A-Z])/g, "$1 $2");
            return k.length === 1 ? k.toUpperCase() : k;
        });
    }

    RowLayout {
        Layout.fillWidth: true
        ColumnLayout {
            spacing: 2
            Label { text: "Keybindings"; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
            Label { text: root.change ? "Click one to give it another key. Your own config stays as it is" : root.all.length + " shortcuts. Super is the Command key on a Mac"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
        }
        Item { Layout.fillWidth: true }
        PillButton { visible: root.change && Shortcuts.saved.length > 0; text: "Undo all"; icon: "undo"; onClicked: Shortcuts.reset() }
        Rectangle {
            implicitWidth: 230; implicitHeight: 36; radius: Theme.r(18)
            color: Theme.alpha(Theme.text, 0.07)
            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                Icon { name: "search"; size: 18; color: Theme.subtext }
                TextInput {
                    id: field
                    Layout.fillWidth: true
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13)
                    clip: true; selectionColor: Theme.accent
                    Component.onCompleted: forceActiveFocus()
                    onTextChanged: root.query = text
                    Text { visible: !field.text; text: "Search shortcuts"; color: Theme.muted; font: field.font; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }

    // what's in the way of a new key, and two things on one key
    Loader {
        active: root.change; visible: active && item.text !== ""; Layout.fillWidth: true
        sourceComponent: Rectangle {
            readonly property string text: root.asking ? Rules.name(root.asking.key) + " already does: " + root.asking.what : grab.on ? "Press the new keys. Esc stops" : Shortcuts.note || Shortcuts.clash.map(c => Rules.name(Binds.all.find(b => b.id === c.id).key) + " does two things: " + c.names.join(", ")).slice(0, 3).join("\n")
            implicitHeight: Math.max(44, words.implicitHeight + 20); radius: Theme.r(14); color: Theme.alpha(grab.on ? Theme.accent : Theme.yellow, 0.14)
            RowLayout {
                anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
                Icon { name: grab.on ? "keyboard" : "warning"; size: 18; color: grab.on ? Theme.accent : Theme.yellow }
                Label { id: words; text: parent.parent.text; Layout.fillWidth: true; font.pixelSize: Theme.px(12) }
                PillButton { visible: root.asking !== null; implicitHeight: 28; text: "Use it anyway"; onClicked: { Shortcuts.set(root.asking.row, root.asking.key, true); root.asking = null } }
                PillButton { visible: root.asking !== null || grab.on; implicitHeight: 28; text: "Cancel"; onClicked: { root.asking = null; grab.stop() } }
            }
        }
    }
    KeyGrab {
        id: grab
        property var row: null
        function change(r) { Shortcuts.note = ""; root.asking = null; row = r; start() }
        onPicked: k => { const t = Binds.taken(k), mine = Object.keys(Binds.wants).find(w => !Binds.trouble[w] && Rules.id(Binds.wants[w].key) === Rules.id(k)); if (mine) Shortcuts.note = Rules.name(k) + " belongs to an extra: " + Binds.wants[mine].desc; else if (t && Rules.id(k) !== Rules.id(row.keys || "none") && Rules.id(k) !== Rules.id(row.move?.was || "none")) root.asking = { row: row, key: k, what: Binds.what(t) }; else Shortcuts.set(row, k, false) }
        onRefused: w => Shortcuts.note = w
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        model: root.shown
        section.property: "section"
        section.delegate: Label {
            required property string section
            text: section
            color: Theme.accent; font.pixelSize: Theme.px(12); font.weight: Font.Bold
            topPadding: 12; bottomPadding: 4
        }
        delegate: Item {
            id: row
            required property var modelData
            width: ListView.view.width
            height: 34
            readonly property bool can: root.change && !!modelData.act
            Rectangle { visible: row.can && (hov.hovered || grab.on && grab.row === row.modelData); anchors { fill: parent; leftMargin: -6; topMargin: 1; bottomMargin: 1 } radius: Theme.r(10); color: Theme.alpha(Theme.text, 0.07) }
            HoverHandler { id: hov; enabled: row.can; cursorShape: Qt.PointingHandCursor }
            TapHandler { enabled: row.can; onTapped: grab.change(row.modelData) }
            RowLayout {
                anchors { fill: parent; rightMargin: 6 }
                spacing: 12
                Label { text: row.modelData.desc; Layout.fillWidth: true; font.pixelSize: Theme.px(13) }
                Label { visible: !!row.modelData.bad; text: row.modelData.bad ?? ""; color: Theme.red; font.pixelSize: Theme.px(11) }
                Icon { visible: row.can && hov.hovered; name: "edit"; size: 16; color: Theme.subtext }
                PillButton { visible: row.can && hov.hovered && row.modelData.keys !== "" && !row.modelData.off; implicitHeight: 24; icon: "close"; onClicked: if (row.modelData.move && !row.modelData.move.was) Shortcuts.back(row.modelData); else Shortcuts.set(row.modelData, "", false) }
                PillButton { visible: !!row.modelData.move; implicitHeight: 24; icon: "undo"; onClicked: Shortcuts.back(row.modelData) }
                Row {
                    spacing: 4; opacity: row.modelData.off ? 0.35 : 1
                    Repeater {
                        model: root.change ? row.modelData.keys ? Rules.parts(row.modelData.keys) : [] : root.pretty(row.modelData)
                        Rectangle {
                            required property string modelData
                            width: Math.max(26, kl.implicitWidth + 14); height: 24; radius: Theme.r(7)
                            color: Theme.alpha(Theme.text, 0.08)
                            border.width: 1; border.color: Theme.alpha(Theme.text, 0.1)
                            Label { id: kl; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: Theme.px(11); font.weight: Font.DemiBold }
                        }
                    }
                }
            }
        }
        footer: Item {
            width: list.width; height: 40
            Label {
                anchors.centerIn: parent
                visible: root.shown.length === 0
                text: root.all.length === 0 ? "Log in to Lumen once to build this list" : "No shortcuts match"
                color: Theme.subtext
            }
        }
    }
}
