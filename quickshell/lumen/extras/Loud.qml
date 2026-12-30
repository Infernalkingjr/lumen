import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import ".."

// Why the fan is loud: how fast it turns, how hot it is, and who keeps the processor busy
ExtraWindow {
    id: win
    extra: "loud"; title: "Why it's loud"; implicitWidth: 600; implicitHeight: 520
    property var now: null
    property var heard: []           // the last minutes, so one short peak doesn't get the blame
    readonly property var fan: (now?.fans ?? []).reduce((a, b) => !a || b.rpm > a.rpm ? b : a, null)
    readonly property int hot: now?.temps?.[0]?.c ?? 0
    readonly property var apps: { const s = {}; for (const h of heard) for (const a of h.apps) s[a.name] = (s[a.name] ?? 0) + a.cpu; return Object.keys(s).map(n => ({ name: n, cpu: s[n] / heard.length })).sort((a, b) => b.cpu - a.cpu).slice(0, 6) }
    readonly property string why: {
        if (!now) return "Looking"; const a = apps[0], loud = fan && fan.max > 0 ? fan.rpm / fan.max > 0.55 : fan ? fan.rpm > 2800 : hot > 75;
        const busy = a && a.cpu >= 8 ? a.name + " keeps the processor busy" : now.gpu > 50 ? "The graphics card is working hard" : "";
        if (fan && fan.rpm === 0) return "The fan is off"; if (busy) return busy;
        return loud ? "It's still cooling down. Nothing is busy now" : fan ? "It's quiet. Nothing is busy" : "Nothing is busy";
    }
    Process { running: true; command: [LaunchMore.tool, "heat"]; stdout: SplitParser { onRead: line => { let j; try { j = JSON.parse(line) } catch (e) { return } win.now = j; win.heard = [...win.heard, j].slice(-12) } } }
    component Big: Rectangle {
        property string name
        property string value
        property real part: 0
        property color tint: Theme.accent
        Layout.fillWidth: true; Layout.preferredWidth: 10; implicitHeight: 92; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.05)
        Column { anchors { left: parent.left; leftMargin: 16; top: parent.top; topMargin: 14 } spacing: 2
                 Label { text: parent.parent.name; color: Theme.subtext; font.pixelSize: Theme.px(12) }
                 Label { text: parent.parent.value; font.family: Theme.big; font.pixelSize: Theme.px(24); font.weight: Font.Bold; font.features: { "tnum": 1 } } }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14 } height: 4; radius: 2; color: Theme.alpha(Theme.text, 0.1)
                    Rectangle { width: parent.width * Math.max(0, Math.min(1, parent.parent.part)); height: 4; radius: 2; color: parent.parent.tint; Behavior on width { NumberAnimation { duration: Theme.ms(400) } } } }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 14
        ToolHead { title: win.why; about: win.now ? "Over the last " + (win.heard.length < 12 ? win.heard.length * 5 + " seconds" : "minute") : "It takes a second" }
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            Big { visible: win.fan !== null; name: "Fan"; value: win.fan ? (win.fan.rpm ? win.fan.rpm + " rpm" : "Off") : ""; part: win.fan ? win.fan.rpm / (win.fan.max || 5000) : 0 }
            Big { visible: win.hot > 0; name: "Hottest part"; value: win.hot + "°"; part: (win.hot - 30) / 70; tint: win.hot > 85 ? Theme.red : win.hot > 70 ? Theme.yellow : Theme.green }
            Big { name: "Processor"; value: (win.now?.all ?? 0) + "%"; part: (win.now?.all ?? 0) / 100 }
            Big { visible: (win.now?.gpu ?? -1) >= 0; name: "Graphics"; value: (win.now?.gpu ?? 0) + "%"; part: (win.now?.gpu ?? 0) / 100 }
        }
        Label { visible: win.now !== null && !win.fan; text: "This computer doesn't tell how fast its fan is"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
        Label { text: "Who's busy"; font.weight: Font.DemiBold; Layout.topMargin: 4 }
        Repeater {
            model: win.apps
            Item {
                required property var modelData
                Layout.fillWidth: true; implicitHeight: 30
                Label { width: 170; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; textFormat: Text.PlainText }
                Rectangle { x: 180; anchors.verticalCenter: parent.verticalCenter; width: Math.max(4, (parent.width - 250) * Math.min(1, modelData.cpu / Math.max(20, win.apps[0].cpu))); height: 10; radius: 5; color: Theme.accent }
                Label { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: modelData.cpu.toFixed(1) + "%"; color: Theme.subtext; font.features: { "tnum": 1 } }
            }
        }
        Label { visible: win.now !== null && !win.apps.length; text: "Nobody"; color: Theme.subtext }
        Item { Layout.fillHeight: true }
        PillButton { visible: Extras.on("procs"); icon: "list_alt"; text: "What's running"; onClicked: Extras.open("procs") }
    }
}
