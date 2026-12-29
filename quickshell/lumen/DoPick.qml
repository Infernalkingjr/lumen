import QtQuick
import QtQuick.Layouts
import Quickshell
import "ActionRules.js" as Rules

// What something does, or which app it opens: an option of an extra. The same list as the action button's, and what other extras add
ColumnLayout {
    id: pick
    required property string extra
    required property var opt
    readonly property bool onlyApp: opt.type === "app"
    readonly property string now: Extras.opt(extra, opt.key) ?? ""
    readonly property var part: onlyApp ? { id: "app", arg: now } : Rules.part(now)
    property bool open: false
    property string find: ""
    readonly property var kind: Rules.LIST.find(a => a.id === part.id)
    readonly property string words: part.id === "app" ? Action.app(part.arg)?.name ?? (part.arg ? "That app isn't here" : onlyApp ? "None" : "Pick an app") : part.id === "scene" ? "Scene: " + (part.arg || "pick one") : part.id === "run" ? part.arg || "Type a command" : kind?.name ?? "Nothing"
    function set(v) { Extras.set(extra, opt.key, v) }
    spacing: 8
    RowLayout {
        Layout.fillWidth: true
        Icon { visible: name !== ""; name: pick.onlyApp ? "" : pick.kind?.icon ?? ""; size: 17; color: Theme.accent }
        Label { text: pick.words; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
        PillButton { visible: pick.onlyApp && pick.now !== ""; implicitHeight: 28; icon: "close"; onClicked: pick.set("") }
        PillButton { implicitHeight: 28; text: pick.open ? "Done" : "Change"; onClicked: { pick.open = !pick.open; pick.find = "" } }
    }
    Flow {
        visible: pick.open && !pick.onlyApp; Layout.fillWidth: true; spacing: 6
        Repeater { model: Rules.LIST.filter(a => !a.extra || Extras.on(a.extra)); PillButton { required property var modelData; implicitHeight: 28; icon: modelData.icon; text: modelData.name; primary: pick.part.id === modelData.id; onClicked: { if (!primary) pick.set(modelData.id + (modelData.more ? ":" : "")); if (!modelData.more) pick.open = false } } }
    }
    Rectangle {
        visible: pick.open && ["app", "run"].includes(pick.part.id)
        Layout.fillWidth: true; implicitHeight: 34; radius: Theme.r(13); color: Theme.alpha(Theme.text, 0.07)
        TextInput {
            id: field
            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
            verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 390
            color: Theme.text; font.family: pick.part.id === "run" ? "monospace" : Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
            readonly property string kind: pick.part.id
            onKindChanged: text = kind === "run" ? pick.part.arg : ""
            Component.onCompleted: if (kind === "run") text = pick.part.arg
            onTextEdited: if (kind === "run") pick.set("run:" + text); else pick.find = text.trim().toLowerCase()
            Label { visible: !field.text; anchors.fill: parent; text: field.kind === "run" ? "A command, like you'd type in a terminal" : "Search your apps"; color: Theme.muted; font.pixelSize: Theme.px(12) }
        }
    }
    Flow {
        visible: pick.open && ["app", "scene"].includes(pick.part.id); Layout.fillWidth: true; spacing: 6
        Repeater {
            model: !pick.open ? [] : pick.part.id === "scene" ? Scenes.all.map(s => ({ v: s.name, name: s.name }))
                 : pick.part.id === "app" ? DesktopEntries.applications.values.filter(e => !e.noDisplay && Rules.okDo("app:" + e.id) && (pick.find === "" || e.name.toLowerCase().includes(pick.find))).sort((a, b) => a.name.localeCompare(b.name)).slice(0, 18).map(e => ({ v: e.id, name: e.name })) : []
            PillButton { required property var modelData; implicitHeight: 28; text: modelData.name; primary: pick.part.arg === modelData.v; onClicked: { pick.set(pick.onlyApp ? modelData.v : pick.part.id + ":" + modelData.v); pick.open = false } }
        }
    }
}
