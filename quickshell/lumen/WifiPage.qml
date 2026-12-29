import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking

// Wi-Fi networks nearby: connect, type a password, forget. NetworkManager does the work and keeps the passwords.
ColumnLayout {
    id: page
    signal back()
    property bool alone: false       // a page in the Settings window
    spacing: 8
    readonly property var dev: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var nets: (dev?.networks.values ?? []).filter(n => n.name).sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))
    property string asking: ""       // the network a password is being typed for
    property string problem: ""
    // it only looks for networks while this is open
    Binding { target: page.dev; when: page.dev !== null; property: "scannerEnabled"; value: true }
    Component.onDestruction: if (dev) dev.scannerEnabled = false

    function open_(n) { return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe }
    function simple(n) { return [WifiSecurityType.Wpa2Psk, WifiSecurityType.WpaPsk, WifiSecurityType.Sae].includes(n.security) }
    function press(n) {
        problem = "";
        if (n.connected) { n.disconnect(); return }
        if (n.known || open_(n)) { asking = ""; n.connect(); return }
        if (simple(n)) { asking = asking === n.name ? "" : n.name; return }
        problem = n.name + " needs a name and a password, like at a school or office. Set it up in a terminal with nmtui";
    }

    SubPage {
        hasBack: !page.alone
        title: "Wi-Fi"; on: Networking.wifiEnabled
        about: !page.dev ? "No Wi-Fi card found" : !Networking.wifiEnabled ? "Off" : page.nets.length ? "" : "Looking for networks"
        busy: Networking.wifiEnabled && page.nets.length === 0 && page.dev !== null
        onBack: page.back(); onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
    }
    Label { visible: page.problem !== ""; text: page.problem; color: Theme.yellow; font.pixelSize: Theme.px(11); wrapMode: Text.Wrap; Layout.fillWidth: true; Layout.leftMargin: 6 }
    WifiExtras { id: net; visible: net.any; Layout.fillWidth: true }
    ListView {
        id: list
        Layout.fillWidth: true
        implicitHeight: Math.min(contentHeight, 380); clip: true; spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: Networking.wifiEnabled ? page.nets : [] }
        delegate: ColumnLayout {
            id: cell
            required property var modelData
            readonly property bool typing: page.asking === modelData.name
            width: ListView.view.width; spacing: 4
            Connections {
                target: cell.modelData
                function onConnectionFailed(reason) {
                    page.problem = reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout ? "That password didn't work for " + cell.modelData.name : "Couldn't connect to " + cell.modelData.name;
                    if (page.simple(cell.modelData)) page.asking = cell.modelData.name;
                }
            }
            PickRow {
                Layout.fillWidth: true
                readonly property real s: cell.modelData.signalStrength
                icon: s > 0.7 ? "wifi" : s > 0.4 ? "wifi_2_bar" : "wifi_1_bar"
                title: cell.modelData.name; on: cell.modelData.connected; busy: cell.modelData.stateChanging
                about: on ? "Connected. Click to disconnect" : busy ? "Connecting" : cell.modelData.known ? "Saved" : page.open_(cell.modelData) ? "Open, no password" : ""
                onClicked: page.press(cell.modelData)
                IconButton { visible: cell.modelData.connected && Extras.on("wifiqr"); icon: "qr_code_2"; iconSize: 17; active: net.code !== null; onClicked: net.show("") }
                Icon { visible: !page.open_(cell.modelData) && !cell.modelData.known; name: "lock"; size: 15; color: Theme.subtext; Layout.rightMargin: 6 }
                IconButton { visible: cell.modelData.known; icon: "delete"; iconSize: 16; iconColor: Theme.subtext; onClicked: cell.modelData.forget() }
            }
            Rectangle {
                visible: cell.typing
                Layout.fillWidth: true; implicitHeight: 40; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.08)
                border.width: 1; border.color: Theme.alpha(Theme.accent, 0.5)
                RowLayout {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 4 }
                    TextInput {
                        id: pass
                        property bool shown: false
                        Layout.fillWidth: true
                        echoMode: shown ? TextInput.Normal : TextInput.Password
                        color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); clip: true; selectByMouse: true
                        onVisibleChanged: if (visible) forceActiveFocus(); else text = ""
                        onAccepted: if (text.length >= 8) { page.problem = ""; page.asking = ""; cell.modelData.connectWithPsk(text); text = "" }
                        Label { visible: !pass.text; anchors.fill: parent; text: "Password"; color: Theme.subtext }
                    }
                    IconButton { icon: pass.shown ? "visibility_off" : "visibility"; iconSize: 17; onClicked: pass.shown = !pass.shown }
                    IconButton { icon: "arrow_forward"; active: pass.text.length >= 8; onClicked: pass.accepted() }
                }
            }
        }
    }
}
