pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Services.Notifications
import "BatteryRules.js" as Rules

// Warns when the battery runs low: once at 15%, and at 5% until the charger is in
// or it's dismissed. Hibernating doesn't work on every laptop, so running flat can
// lose everything that's open. UPower says when something changes; nothing here polls.
Singleton {
    id: root
    readonly property var device: UPower.displayDevice
    readonly property int pct: Math.round((device?.percentage ?? 0) * 100)
    readonly property bool unplugged: UPower.onBattery
    readonly property bool ready: device?.ready ?? false
    readonly property bool battery: device?.isLaptopBattery ?? false
    onPctChanged: Qt.callLater(look)
    onUnpluggedChanged: Qt.callLater(look)
    onReadyChanged: Qt.callLater(look)
    onBatteryChanged: Qt.callLater(look)
    Component.onCompleted: Qt.callLater(look)

    property int level: 0
    property var notes: []           // the warning that's up, for the control centre
    function look() {
        const now = Rules.level(level, { ready: ready, battery: battery, unplugged: unplugged, pct: pct, low: Prefs.low, last: Prefs.last });
        if (now === level) return;
        level = now;
        for (const n of notes) n.dismiss();
        if (now > 0) { notes = [warningC.createObject(root, { last: now === 2 })]; Notifs.pop(notes[0]) }
    }

    // Looks like a normal notification to the cards (as Apps.AppNotif does), but
    // `always` gets it past game mode, silence and fullscreen windows.
    Component {
        id: warningC
        QtObject {
            id: warning
            property bool last
            readonly property bool always: true
            readonly property bool sticky: last
            readonly property string id: "battery:" + last
            readonly property string appName: "Battery"
            readonly property string summary: root.pct + "% left"
            readonly property string body: last ? "Plug in or save your work." : "Plug in when you can."
            readonly property string symbol: last ? "battery_alert" : "battery_2_bar"
            readonly property string image: ""
            readonly property string appIcon: ""
            readonly property var actions: []
            readonly property int urgency: last ? NotificationUrgency.Critical : NotificationUrgency.Normal
            readonly property real expireTimeout: 15000
            readonly property bool plain: true
            function dismiss() { root.notes = root.notes.filter(n => n !== warning); Notifs.dismissPopup(warning); warning.destroy(1000) }
        }
    }
}
