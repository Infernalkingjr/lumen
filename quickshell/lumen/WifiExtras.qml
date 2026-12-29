import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Io

// On the Wi-Fi page, for whoever turned them on: the network as a QR code, a hotspot, and VPNs. All of it is NetworkManager's.
ColumnLayout {
    id: root
    readonly property bool hotspots: Extras.on("hotspot")
    readonly property bool vpns: Extras.on("vpn")
    readonly property bool any: hotspots || vpns || code !== null || problem !== ""
    property var code: null          // { name, rows }: only while it's shown
    property bool hot: false
    property var list: []
    property string busy: ""
    property string problem: ""
    spacing: 4
    function show(which) { problem = ""; if (code) { code = null; return } asker.ask("qr", which ? ["qr", which] : ["qr"]) }
    Component.onCompleted: { if (hotspots) asker.ask("hotspot", ["hotspot"]); if (vpns) asker.ask("vpn", ["vpn"]) }
    Process {
        id: asker
        property var next: []
        property string what
        function ask(w, args) { next = [...next, [w, args]]; step() }
        function step() { if (running || !next.length) return; what = next[0][0]; command = [Computer.sys, ...next[0][1]]; next = next.slice(1); running = true }
        stdout: StdioCollector { id: said }
        onExited: {
            let j = null; try { j = JSON.parse(said.text) } catch (e) {}
            root.busy = "";
            if (!j || j.error) root.problem = j?.error ?? "That didn't work";
            else if (what === "qr") root.code = j;
            else if (what === "hotspot") root.hot = j.on;
            else if (what === "vpn") root.list = j.list;
            Qt.callLater(step);
        }
    }
    // a moment later is enough, and it isn't left on a screen
    Timer { interval: 60000; running: root.code !== null; onTriggered: root.code = null }
    Label { visible: root.problem !== ""; text: root.problem; color: Theme.yellow; font.pixelSize: Theme.px(11); wrapMode: Text.Wrap; Layout.fillWidth: true; Layout.leftMargin: 6 }
    Rectangle {
        visible: root.code !== null
        Layout.fillWidth: true; implicitHeight: 212; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.05)
        RowLayout {
            anchors { fill: parent; margins: 14 } spacing: 16
            Rectangle {
                implicitWidth: 184; implicitHeight: 184; radius: Theme.r(10); color: "white"
                Shape {
                    id: dots
                    readonly property var rows: root.code?.rows ?? []
                    readonly property int k: rows.length ? Math.floor(160 / rows.length) : 1
                    anchors.centerIn: parent; width: k * rows.length; height: width
                    ShapePath { fillColor: "black"; strokeWidth: -1; PathSvg { path: dots.rows.map((r, y) => [...r].map((c, x) => c === "1" ? `M${x * dots.k} ${y * dots.k}h${dots.k}v${dots.k}h-${dots.k}z` : "").join("")).join("") } }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 4
                Label { text: root.code?.name ?? ""; font.weight: Font.Bold; font.pixelSize: Theme.px(15); Layout.fillWidth: true }
                Label { text: "Point a phone's camera at it to join. The password is in it, so only show it to people who may have it."; color: Theme.subtext; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
                PillButton { text: "Hide"; Layout.topMargin: 6; onClicked: root.code = null }
            }
        }
    }
    PickRow {
        visible: root.hotspots; Layout.fillWidth: true
        icon: "wifi_tethering"; title: "Hotspot"; on: root.hot; busy: root.busy === "hotspot"
        about: root.hot ? "On, as " + Extras.opt("hotspot", "name") : busy ? "One moment" : "Others can join this computer's internet"
        onClicked: { if (root.busy) return; root.problem = ""; root.busy = "hotspot"; asker.ask("hotspot", root.hot ? ["hotspot", "off"] : ["hotspot", "on", Extras.opt("hotspot", "name")]) }
        IconButton { visible: root.hot; icon: "qr_code_2"; iconSize: 17; onClicked: root.show("hotspot") }
    }
    Repeater {
        model: root.vpns ? root.list : []
        PickRow {
            required property var modelData
            Layout.fillWidth: true; icon: "vpn_lock"; title: modelData.name; on: modelData.on; busy: root.busy === modelData.id; about: on ? "VPN, on" : "VPN"
            onClicked: { if (root.busy) return; root.problem = ""; root.busy = modelData.id; asker.ask("vpn", ["vpn", on ? "off" : "on", modelData.id]) }
        }
    }
    Label { visible: root.vpns && !root.list.length; text: "No VPN set up yet. Add one with nmtui or nmcli"; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.leftMargin: 6 }
}
