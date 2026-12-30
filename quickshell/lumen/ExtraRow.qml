import QtQuick
import QtQuick.Layouts
import Quickshell.Io

// One extra in the settings: its switch, and its options once it's on
SetRow {
    id: row
    required property var extra
    readonly property bool on: extra.kind === "widget" ? Desktop.isOn(extra.id) : extra.kind === "piece" ? Prefs.pieces.includes("x." + extra.id) : Extras.on(extra.id)
    property bool missing: false
    icon: extra.icon; title: extra.name; about: missing ? "Needs " + extra.needs + ", which isn't installed" : on && extra.keys && Binds.note(extra.id) || on && extra.id === "password" && Prompt.aside && "Another program shows it already. Lumen waits until that one is gone" || extra.about
    where: "extras " + (extra.weird ? "weird " : "") + (Extras.groups.find(g => g.id === extra.group)?.name ?? "")
    Process { running: !!row.extra.needs; command: ["sh", "-c", "command -v \"$1\" >/dev/null", "sh", row.extra.needs ?? ""]; onExited: code => row.missing = code !== 0 }
    PillButton { visible: row.on && (row.extra.kind === "tool" || row.extra.window === true); text: row.extra.window ? row.extra.button ?? "Set up" : "Open"; onClicked: Extras.toggle(row.extra.id) }
    Label { visible: row.extra.kind === "piece"; text: row.on ? "On the bar" : "Add it under Island"; color: Theme.subtext; font.pixelSize: Theme.px(11) }
    Switch {
        visible: row.extra.kind !== "piece"; enabled: row.on || !row.missing
        on: row.on
        onToggled: if (row.extra.kind === "widget") Desktop.setOn(row.extra.id, !row.on); else Extras.setOn(row.extra.id, !row.on)
    }
    below: Repeater {
        model: row.on || row.extra.kind === "piece" ? row.extra.opts ?? [] : []
        RowLayout {
            id: line
            required property var modelData
            readonly property var now: Extras.opt(row.extra.id, modelData.key)
            Layout.fillWidth: true; spacing: 12
            Layout.minimumHeight: 34
            Label { text: line.modelData.name; font.pixelSize: Theme.px(12); color: Theme.subtext; Layout.preferredWidth: Theme.px(150); elide: Text.ElideRight
                    readonly property bool tall: ["do", "app"].includes(line.modelData.type); Layout.alignment: tall ? Qt.AlignTop : Qt.AlignVCenter; topPadding: tall ? 6 : 0 }
            Item { Layout.fillWidth: true; visible: line.modelData.type === "switch" }
            Switch { visible: line.modelData.type === "switch"; on: line.now === true; onToggled: Extras.set(row.extra.id, line.modelData.key, !line.now) }
            Flow {
                visible: line.modelData.type === "choice"; Layout.fillWidth: true; spacing: 6
                Repeater { model: line.modelData.type === "choice" ? line.modelData.options : []; PillButton { required property var modelData; implicitHeight: 28; text: modelData.name; primary: line.now === modelData.v; onClicked: Extras.set(row.extra.id, line.modelData.key, modelData.v) } }
            }
            Loader {
                active: ["key", "do", "app"].includes(line.modelData.type); visible: active; Layout.fillWidth: true
                Component.onCompleted: if (active) setSource(line.modelData.type === "key" ? "KeyPick.qml" : "DoPick.qml", { extra: row.extra.id, opt: line.modelData })
            }
            Rectangle {
                visible: ["text", "number"].includes(line.modelData.type)
                Layout.fillWidth: true; implicitHeight: 34; radius: Theme.r(13); color: Theme.alpha(Theme.text, 0.07)
                TextInput {
                    id: field
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
                    maximumLength: line.modelData.type === "text" ? line.modelData.max ?? 400 : 12
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                    Component.onCompleted: text = String(line.now ?? "")
                    // `enter`: only what's finished with Enter counts. Half a command must never run
                    readonly property bool enter: line.modelData.enter === true
                    onAccepted: if (enter) Extras.set(row.extra.id, line.modelData.key, text)
                    onTextEdited: if (!enter) Extras.set(row.extra.id, line.modelData.key, line.modelData.type === "number" ? Number(text) : text)
                    Label { visible: field.enter && field.text !== String(line.now ?? ""); anchors { right: parent.right; top: parent.top; bottom: parent.bottom } text: "Enter to save"; color: Theme.accent; font.pixelSize: Theme.px(11) }
                    Label { visible: !field.text; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: line.modelData.about ?? ""; color: Theme.muted; font.pixelSize: Theme.px(12) }
                }
            }
        }
    }
}
