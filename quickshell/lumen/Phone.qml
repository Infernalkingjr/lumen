pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The paired phone, from `phone-link --json`.
Singleton {
    id: w
    property bool on: false
    property var phone: null         // { name, connected, seen, level, charging }
    property bool ready: false
    property string said: ""         // how ringing went
    readonly property bool known: phone !== null
    readonly property int level: phone?.level ?? -1
    readonly property bool charging: phone?.charging ?? false
    readonly property string name: phone?.name ?? "Phone"
    readonly property string levelText: level < 0 ? "–" : level + "%"
    readonly property color tone: level >= 0 && level <= 15 && !charging ? Theme.red : Theme.green
    readonly property string note: !ready ? "Loading" : !known ? "No phone paired. Run phone-link pair" : !on ? "Phone Link is off" : ""
    readonly property string seen: said || note || (phone.connected ? (charging ? "Connected, charging" : "Connected") : phone.seen ? "Seen " + Feeds.ago(new Date(phone.seen * 1000)) + " ago" : "Not seen yet").replace("now ago", "just now")
    readonly property bool canRing: known && on && phone.connected && !ringer.running
    readonly property string icon: "smartphone"

    function ring() { if (canRing) { said = "Ringing"; ringer.command = ["timeout", "20", "phone-link", "ring", "--to=" + phone.name]; ringer.running = true; hush.restart() } }
    Process { id: ringer; onExited: code => { w.said = code === 0 ? "It's ringing" : "Couldn't ring it"; hush.restart() } }
    Timer { id: hush; interval: 6000; onTriggered: w.said = "" }
    Poll {
        wid: "phone"; every: 1; command: ["timeout", "10", "phone-link", "--json"]
        onGot: text => w.took(text)
        onFailed: { w.phone = null; w.ready = true }
    }
    // for the extras: asked now, not only while the widget can be seen
    function check() { if (!asker.running) asker.running = true }
    Process { id: asker; command: ["timeout", "10", "phone-link", "--json"]; stdout: StdioCollector { id: asked } onExited: code => w.took(code === 0 ? asked.text : "") }
    function took(text) {
        try {
            const j = JSON.parse(text), p = (j.phones ?? []).find(p => p.connected) ?? j.phones?.[0] ?? null;
            w.on = j.on === true || j.listening === true;
            const n = p?.battery?.level;
            w.phone = p ? { name: String(p.name).slice(0, 60), connected: p.connected === true, seen: Number(p.seen) || 0, level: Number.isFinite(n) ? Math.max(0, Math.min(100, Math.round(n))) : -1, charging: p.battery?.charging === true } : null;
        } catch (e) { w.phone = null }
        w.ready = true;
    }
}
