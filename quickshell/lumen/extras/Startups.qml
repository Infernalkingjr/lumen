import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// What opens by itself after logging in, and your own services. Off keeps the file and only says so in it.
ExtraWindow {
    id: win
    extra: "startups"; title: "What starts by itself"; implicitWidth: 620; implicitHeight: 560
    readonly property string tool: Lumen.home + "/.local/bin/lumen-sys"
    property string tab: "apps"
    property var apps: []
    property var services: []
    property string problem: ""
    component Asker: Process {
        id: a
        property string into
        property string busy: ""
        stdout: StdioCollector { id: o }
        onExited: { busy = ""; let j = null; try { j = JSON.parse(o.text) } catch (e) {} if (j?.list) win[into] = j.list; else win.problem = j?.error ?? "That didn't work"; if (j?.error) { command = [win.tool, into === "apps" ? "starts" : "services"]; const p = j.error; running = true; win.problem = p } }
        function ask(args, who) { if (running) return; win.problem = ""; busy = who; command = [win.tool, ...args]; running = true }
    }
    Asker { id: appAsk; into: "apps"; Component.onCompleted: ask(["starts"], "") }
    Asker { id: serviceAsk; into: "services"; Component.onCompleted: ask(["services"], "") }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: "What starts by itself"; warn: win.problem !== ""
            about: win.problem || (win.tab === "apps" ? "Counts from the next time you log in" : "From ~/.config/systemd/user. The switch is for now, the button for every login")
            PillButton { text: "Apps"; primary: win.tab === "apps"; onClicked: win.tab = "apps" }
            PillButton { text: "Services"; primary: win.tab === "services"; onClicked: win.tab = "services" }
        }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
            model: win.tab === "apps" ? win.apps : win.services
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool app: win.tab === "apps"
                width: ListView.view.width; height: 52; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.05)
                RowLayout {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 } spacing: 12
                    Icon { name: row.app ? "apps" : row.modelData.bad ? "error" : "settings_applications"; size: 20; color: row.modelData.bad ? Theme.red : row.modelData.on ? Theme.accent : Theme.subtext }
                    ColumnLayout {
                        spacing: 0; Layout.fillWidth: true
                        Label { text: row.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Label { text: row.app ? row.modelData.about : row.modelData.id.replace(/\.service$/, "") + (row.modelData.bad ? ", it crashed" : row.modelData.on ? ", running" : ""); visible: text !== ""; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
                    }
                    PillButton { visible: !row.app && row.modelData.can === true; implicitHeight: 28; text: row.modelData.login === true ? "At login" : "Not at login"; primary: row.modelData.login === true; onClicked: serviceAsk.ask(["service", row.modelData.id, row.modelData.login ? "disable" : "enable"], row.modelData.id) }
                    Switch { on: row.modelData.on; opacity: serviceAsk.busy !== "" && serviceAsk.busy === row.modelData.id ? 0.5 : 1; onToggled: if (row.app) appAsk.ask(["start", row.modelData.file, row.modelData.on ? "off" : "on"], row.modelData.file); else serviceAsk.ask(["service", row.modelData.id, row.modelData.on ? "stop" : "start"], row.modelData.id) }
                }
            }
            Label { visible: parent.count === 0 && !appAsk.running && !serviceAsk.running; anchors.centerIn: parent; text: win.tab === "apps" ? "Nothing opens by itself" : "You have no services of your own"; color: Theme.subtext }
        }
    }
}
