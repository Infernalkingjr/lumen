import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Every keybinding, read from ~/.cache/lumen/keybinds.json (written by hypr/bindings.lua).
ColumnLayout {
    id: root
    spacing: 10

    property var all: []
    property string query: ""
    readonly property var shown: {
        const q = query.trim().toLowerCase();
        if (!q) return all;
        return all.filter(b => b.desc.toLowerCase().includes(q) || pretty(b).join(" ").toLowerCase().includes(q)
                               || b.section.toLowerCase().includes(q));
    }

    FileView {
        path: Lumen.home + "/.cache/lumen/keybinds.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.all = JSON.parse(text()) } catch (e) { root.all = [] } }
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
            Label { text: root.all.length + " shortcuts. Super is the Command key on a Mac"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
        }
        Item { Layout.fillWidth: true }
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
            RowLayout {
                anchors { fill: parent; rightMargin: 6 }
                spacing: 12
                Label { text: row.modelData.desc; Layout.fillWidth: true; font.pixelSize: Theme.px(13) }
                Row {
                    spacing: 4
                    Repeater {
                        model: root.pretty(row.modelData)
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
