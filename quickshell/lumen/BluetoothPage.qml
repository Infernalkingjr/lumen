import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

// Bluetooth devices: connect, pair, forget. It only searches while this is open.
ColumnLayout {
    id: page
    signal back()
    property bool alone: false       // a page in the Settings window
    spacing: 8
    readonly property var hub: Bluetooth.defaultAdapter
    readonly property bool on: hub?.enabled ?? false
    readonly property var all: (hub?.devices.values ?? []).filter(d => d.paired || d.bonded || (d.deviceName ?? "") !== "")
        .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
    property var after: null         // connect to it once it's paired
    readonly property var pics: [["headset", "headphones"], ["headphone", "headphones"], ["audio", "speaker"], ["keyboard", "keyboard"], ["mouse", "mouse"], ["gaming", "sports_esports"], ["phone", "smartphone"], ["computer", "computer"], ["display", "tv"], ["tablet", "stylus"]]
    function pic(d) { return (pics.find(p => (d.icon ?? "").includes(p[0])) ?? ["", "bluetooth"])[1] }
    Component.onCompleted: if (on) hub.discovering = true
    onOnChanged: if (on) hub.discovering = true
    Component.onDestruction: if (hub && hub.discovering) hub.discovering = false
    Connections { target: page.after; function onPairedChanged() { if (page.after?.paired) { page.after.trusted = true; page.after.connect(); page.after = null } } }
    function press(d) {
        if (d.connected) d.disconnect();
        else if (d.pairing) d.cancelPair();
        else if (d.paired) d.connect();
        else { after = d; d.pair() }
    }
    SubPage {
        hasBack: !page.alone
        title: "Bluetooth"; on: page.on; busy: page.hub?.discovering ?? false
        about: !page.hub ? "No Bluetooth found" : !page.on ? "Off" : "Put a new device in pairing mode and it shows up here"
        onBack: page.back(); onToggled: if (page.hub) page.hub.enabled = !page.hub.enabled
    }
    ListView {
        Layout.fillWidth: true
        implicitHeight: Math.min(contentHeight, 380); clip: true; spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: page.on ? page.all : [] }
        delegate: PickRow {
            id: d
            required property var modelData
            width: ListView.view.width
            icon: page.pic(modelData); title: modelData.name; on: modelData.connected
            busy: modelData.pairing || modelData.state === BluetoothDeviceState.Connecting || modelData.state === BluetoothDeviceState.Disconnecting
            about: modelData.pairing ? "Pairing. Click to stop" : busy ? "Just a moment" : on ? "Connected" + (modelData.batteryAvailable ? ", " + Math.round(modelData.battery * 100) + "%" : "") : modelData.paired ? "Saved" : "New"
            onClicked: page.press(modelData)
            IconButton { visible: d.modelData.paired; icon: "delete"; iconSize: 16; iconColor: Theme.subtext; onClicked: d.modelData.forget() }
        }
    }
}
