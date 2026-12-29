pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "extras/IslandRules.js" as Rules

// When notifications wait, which apps are quiet today, and the ones that come back in an hour.
// Only awake while one of its extras is on (Notifs asks `Extras.on` first).
Singleton {
    id: root
    readonly property int minute: clock.date.getHours() * 60 + clock.date.getMinutes()
    readonly property string today: Qt.formatDate(clock.date, "yyyy-MM-dd")
    // why it's quiet now, or ""
    readonly property string why: Extras.on("quiethours") && Rules.between(minute, Rules.minute(Extras.opt("quiethours", "from")), Rules.minute(Extras.opt("quiethours", "to"))) ? "Quiet hours"
        : Extras.on("quietclass") && Classes.inClass ? "In class"
        : Extras.on("quietshare") && (Watch.screen.length > 0 || Extras.opt("quietshare", "rec") && Sys.recording) ? "Sharing the screen" : ""
    function vip(n) { return Extras.on("vip") && Rules.vip(Extras.opt("vip", "who"), n.appName, n.summary) }

    // ---------- one app, until midnight ----------
    property var apps: ({})          // name → the day it's quiet
    function muted(app) { return Extras.on("mutetoday") && !!app && Object.keys(apps).includes(app) && apps[app] === today }
    function mute(app, on) { const a = {}; for (const k of Object.keys(apps)) if (apps[k] === today && k !== app) a[k] = today; if (on && app) a[app] = today; apps = a; store.setText(JSON.stringify(a) + "\n") }
    FileView { id: store; path: Quickshell.env("HOME") + "/.cache/lumen/muted.json"; printErrors: false; blockLoading: true; onLoaded: { try { const j = JSON.parse(text()); root.apps = j && typeof j === "object" ? j : {} } catch (e) {} } }

    // ---------- again in an hour ----------
    // The words are kept too, in memory that's gone after a restart of the computer: the app may take its own back before then
    property var later: []           // { at, id, app, summary, body, icon, image }
    property var notes: []           // the ones that came back without their app
    readonly property int wait: Number(Extras.opt("snooze", "min")) * 60000
    function snooze(n) {
        const plain = String(n.body ?? "");
        later = [...later, { at: Date.now() + wait, id: String(n.id), app: n.appName, summary: n.summary, body: n.plain ? plain : plain.replace(/<[^>]*>/g, ""), icon: n.appIcon ?? "", image: n.image ?? "" }].slice(-30);
        Notifs.dismissPopup(n); keep();
    }
    function waiting(n) { return !!n && later.some(l => l.id === String(n.id) && l.summary === n.summary) }
    function keep() { snoozed.setText(JSON.stringify(later) + "\n") }
    function wake() {
        const now = Date.now(), due = later.filter(l => l.at <= now); if (!due.length) return;
        later = later.filter(l => l.at > now); keep();
        for (const l of due) {
            const own = Notifs.history.find(n => String(n.id) === l.id && n.summary === l.summary && n.appName === l.app);
            if (own) { Notifs.pop(own); continue }
            const n = noteC.createObject(root, { id: "snooze:" + l.id + ":" + l.at, appName: l.app, summary: l.summary, body: l.body, appIcon: l.icon, image: /^(\/|file:)/.test(l.image) ? l.image : "" });
            notes = [...notes, n]; Notifs.pop(n);
        }
    }
    Timer { interval: Math.max(500, Math.min(60000, Math.min(...root.later.map(l => l.at)) - Date.now())); running: root.later.length > 0; repeat: true; onTriggered: root.wake() }
    FileView {
        id: snoozed; path: Quickshell.env("XDG_RUNTIME_DIR") + "/lumen-snoozed.json"; printErrors: false; blockLoading: true; atomicWrites: true
        property bool read: false
        onLoaded: { if (read) return; read = true; try { root.later = JSON.parse(text()).filter(l => typeof l.at === "number" && typeof l.summary === "string") } catch (e) {} }
        onLoadFailed: read = true
    }
    Component {
        id: noteC
        QtObject {
            id: note
            property string id
            property string appName
            property string summary
            property string body
            property string appIcon
            property string image
            readonly property bool plain: true
            readonly property int urgency: NotificationUrgency.Normal
            readonly property real expireTimeout: 0
            readonly property var actions: []
            function dismiss() { if (!root.notes.includes(note)) return; root.notes = root.notes.filter(n => n !== note); Notifs.dismissPopup(note); note.destroy(1000) }
        }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
