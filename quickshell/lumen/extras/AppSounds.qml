import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// A sound of its own for each app's notifications. The sounds are made here the first time (lumen-tools tone)
Scope {
    id: root
    readonly property var kinds: [{ v: "", name: "None" }, { v: "drop", name: "Drop" }, { v: "rise", name: "Rise" }, { v: "three", name: "Three" }, { v: "bell", name: "Bell" }, { v: "glass", name: "Glass" }, { v: "wood", name: "Wood" }, { v: "low", name: "Low" }]
    property var sounds: ({})        // app → sound. "*" is everything else
    property var seen: []            // apps that sent something
    Kept { id: file; name: "app-sounds"; onRead: j => { const v = JSON.parse(j) ?? {}, o = {}; for (const a of Object.keys(v.sounds ?? {})) if (root.kinds.some(k => k.v === v.sounds[a])) o[a.slice(0, 80)] = v.sounds[a]; root.sounds = o; root.seen = [...new Set([...root.seen, ...(Array.isArray(v.seen) ? v.seen.filter(a => typeof a === "string") : [])])].slice(0, 60) } }
    function save() { file.keep({ sounds: sounds, seen: seen }) }
    function set(app, s) { const o = Object.assign({}, sounds); if (app === "*" || s !== (sounds["*"] ?? "")) o[app] = s; else delete o[app]; sounds = o; save(); play(s) }
    function of(app) { return sounds[app] ?? sounds["*"] ?? "" }
    function play(s) {
        if (!s || player.running) return;
        const f = Lumen.home + "/.cache/lumen/tones/" + s + ".wav";
        player.command = ["sh", "-c", '[ -s "$2" ] || "$1" tone "$3" "$2" >/dev/null || exit; exec timeout 5 pw-play --volume "$4" "$2"', "sh", LaunchMore.tool, f, s, String(Extras.opt("appsounds", "loud"))]; player.running = true;
    }
    Process { id: player }
    Connections {
        target: Notifs
        function onArrived(n) { const a = String(n.appName ?? "").slice(0, 80); if (a && !root.seen.includes(a)) { root.seen = [a, ...root.seen].slice(0, 60); root.save() } }
        function onShown(n) { if (n.hints?.["suppress-sound"] !== true) root.play(root.of(n.appName ?? "")) }
    }
    LazyLoader {
        active: Extras.windows.includes("appsounds")
        ExtraWindow {
            id: win
            extra: "appsounds"; title: "Sounds"; implicitWidth: 680; implicitHeight: 520
            ColumnLayout {
                anchors.fill: parent; spacing: 12
                ToolHead { title: "Sounds for notifications"; about: "Apps come in here when they send their first one. Quiet when notifications are" }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
                    model: ["*", ...root.seen]
                    delegate: Rectangle {
                        id: row
                        required property string modelData
                        readonly property string now: root.of(modelData)
                        width: ListView.view.width; height: 50; radius: Theme.r(16); color: Theme.surface; border.width: 1; border.color: Theme.alpha(Theme.text, 0.08)
                        RowLayout {
                            anchors { fill: parent; leftMargin: 16; rightMargin: 10 } spacing: 5
                            Label { text: row.modelData === "*" ? "Everything else" : row.modelData; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Repeater { model: root.kinds; PillButton { required property var modelData; implicitHeight: 28; implicitWidth: Math.max(46, chip.implicitWidth + 20); primary: row.now === modelData.v; onClicked: root.set(row.modelData, modelData.v)
                                       Label { id: chip; anchors.centerIn: parent; text: modelData.name; font.pixelSize: Theme.px(12); color: parent.fg } } }
                        }
                    }
                }
            }
        }
    }
}
