import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "Round3Rules.js" as Rules

// Which colours of the theme are hard to read, and the same theme with those mended. Saved as a theme of its own, and one press goes back
ExtraWindow {
    id: win
    extra: "fixcolours"; title: "Fix the colours"; implicitWidth: 620; implicitHeight: 560
    property var theme: ({})
    property string old: ""          // the theme from before
    property string problem: ""
    readonly property var plan: Rules.fixed(theme)
    FileView { path: Lumen.home + "/.config/lumen/current-theme.json"; watchChanges: true; blockLoading: true; printErrors: false; onFileChanged: reload(); onLoaded: { try { win.theme = JSON.parse(text()) } catch (e) {} } }
    function apply() { if (save.running) return; const t = Object.assign({}, plan.theme); t.name = String(theme.name ?? "Theme").replace(/ mended$/, "").slice(0, 32) + " mended"; delete t.id; save.was = String(theme.id ?? ""); save.stdinEnabled = true; save.running = true; save.write(JSON.stringify(t)); save.stdinEnabled = false }
    Process {
        id: save
        property string was
        command: [Lumen.home + "/.local/bin/lumen", "theme", "save"]
        stdout: StdioCollector { id: out }
        onExited: code => { const id = out.text.trim(); if (code !== 0 || !/^[a-z0-9-]{1,48}$/.test(id)) { win.problem = "Couldn't save it"; return } win.problem = ""; win.old = was; Quickshell.execDetached([Lumen.home + "/.local/bin/lumen", "theme", "set", id]) }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: win.plan.changes.length ? win.plan.changes.length + (win.plan.changes.length === 1 ? " colour is hard to read" : " colours are hard to read") : "Everything can be read"; warn: win.problem !== ""
            about: win.problem || (win.plan.changes.length ? "On \"" + (win.theme.name ?? "this theme") + "\". They stay the same colour, only lighter or darker" : "Every colour of \"" + (win.theme.name ?? "this theme") + "\" stands out enough from what's behind it")
            PillButton { visible: win.old !== ""; icon: "undo"; text: "Put it back"; onClicked: { Quickshell.execDetached([Lumen.home + "/.local/bin/lumen", "theme", "set", win.old]); win.old = "" } }
            PillButton { visible: win.plan.changes.length > 0; icon: "contrast"; text: "Fix them"; primary: true; busy: save.running; onClicked: win.apply() }
        }
        RowLayout {
            visible: win.plan.changes.length > 0; Layout.fillWidth: true; spacing: 12
            Repeater {
                model: [win.theme, win.plan.theme]
                Rectangle {
                    id: card
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 150; radius: Theme.r(18); color: modelData.bg ?? "black"; border.width: 1; border.color: Theme.alpha(Theme.text, 0.12)
                    Column {
                        anchors { fill: parent; margins: 16 } spacing: 5
                        Label { text: card.index ? "After" : "Now"; color: card.modelData.subtext ?? "grey"; font.pixelSize: Theme.px(11) }
                        Label { text: "Tuesday"; color: card.modelData.text ?? "grey"; font.pixelSize: Theme.px(20); font.weight: Font.Bold }
                        Label { text: "Small text about it"; color: card.modelData.subtext ?? "grey" }
                        Label { text: "Something faint"; color: card.modelData.muted ?? "grey" }
                        Row { spacing: 6; Repeater { model: ["accent", "accent2", "red", "green", "yellow", "blue"]; Rectangle { required property string modelData; width: 20; height: 20; radius: 10; color: card.modelData[modelData] ?? "transparent" } } }
                    }
                }
            }
        }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; model: win.plan.changes; boundsBehavior: Flickable.StopAtBounds
            delegate: RowLayout {
                id: row
                required property var modelData
                width: ListView.view.width; height: 34; spacing: 10
                Rectangle { implicitWidth: 24; implicitHeight: 24; radius: Theme.r(8); color: row.modelData.was }
                Icon { name: "arrow_forward"; size: 15; color: Theme.muted }
                Rectangle { implicitWidth: 24; implicitHeight: 24; radius: Theme.r(8); color: row.modelData.is }
                Label { text: row.modelData.name; Layout.fillWidth: true }
                Label { text: row.modelData.before.toFixed(1) + " to " + row.modelData.after.toFixed(1); color: Theme.subtext; font.pixelSize: Theme.px(12) }
            }
        }
    }
}
