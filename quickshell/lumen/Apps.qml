pragma Singleton
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "AppSchema.js" as Schema

// Apps connected to Lumen (docs/API.md). An app drops a manifest into
// ~/.config/lumen/apps/<id>.json, then sends plain data over IPC. Only the
// manifest can name commands, so a message can never make Lumen run something new.
Singleton {
    id: root

    readonly property string dir: Lumen.home + "/.config/lumen/apps"
    property var manifests: ({})     // id → manifest
    property var activities: []      // newest first: { app, name, title, ... }
    property var widgets: ({})       // id → widget data
    property var notifs: []          // AppNotif objects, oldest first
    signal actionTriggered(string event)

    readonly property var list: Object.values(manifests).sort((a, b) => a.name.localeCompare(b.name))
    function isOff(id) { return Desktop.appsOff.includes(id) }
    readonly property var shownActivities: activities.filter(a => !isOff(a.app))

    // ---------- manifests ----------
    property var folder: null
    Process {   // the folder has to exist before it can be watched
        running: true
        command: ["mkdir", "-p", root.dir]
        onExited: root.folder = folderC.createObject(root)
    }
    Component {
        id: folderC
        FolderListModel { folder: "file://" + root.dir; nameFilters: ["*.json"]; showDirs: false }
    }
    Instantiator {
        model: root.folder
        delegate: FileView {
            id: mf
            required property string fileName
            required property int fileSize
            readonly property string appId: fileName.slice(0, -5)
            path: fileSize <= Schema.MAX_JSON ? root.dir + "/" + fileName : ""
            printErrors: false
            watchChanges: true
            onFileChanged: reload()
            onLoaded: {
                try {
                    const m = Schema.manifest(text(), appId, Lumen.home);
                    root.manifests = Object.assign({}, root.manifests, { [appId]: m });
                } catch (e) {
                    console.warn("lumen apps:", fileName, e.message);
                    root.forget(appId);
                }
            }
            Component.onDestruction: sweep.restart()
        }
    }
    // Any change in the folder rebuilds the list above, so look at what is really gone.
    Timer {
        id: sweep
        interval: 400
        onTriggered: {
            const there = [], folder = root.folder;
            for (let i = 0; i < folder.count; i++) there.push(folder.get(i, "fileName"));
            for (const id in root.manifests) if (!there.includes(id + ".json")) root.forget(id);
        }
    }
    function forget(id) {
        if (!(id in manifests)) return;
        const m = Object.assign({}, manifests); delete m[id]; manifests = m;
        clearActivity(id); clearWidget(id);
        for (const n of notifs.filter(n => n.app === id)) n.dismiss();
    }

    // ---------- limits ----------
    // An app gets 20 messages at once and 10 more each second; notifications 5, then one every 3 seconds.
    property var buckets: ({})
    function allowed(key, burst, perSecond) {
        const now = Date.now(), b = buckets[key] ?? { left: burst, at: now };
        b.left = Math.min(burst, b.left + (now - b.at) / 1000 * perSecond); b.at = now;
        buckets[key] = b;
        if (b.left < 1) return false;
        b.left--;
        return true;
    }
    // Every message comes through here. Answers "ok" or "error: why".
    function receive(id, fn) {
        if (!Schema.validId(id) || !(id in manifests)) return "error: that app isn't registered";
        if (!allowed(id, 20, 10)) return "error: too many messages, slow down";
        try { return fn(manifests[id]) || "ok" } catch (e) { return "error: " + e.message }
    }

    // ---------- pictures ----------
    // A picture shows up once `lumen-do picture` says it's a real image file of a sane size.
    // Without that, a pipe or a giant file could stall or bloat the shell.
    property var pics: ({})          // url → true (fine) | false (not) | undefined (not looked at yet)
    function pic(url) { return url && pics[url] === true ? url : "" }
    function check(url) {
        if (!url || url in pics || looking.includes(url)) return;
        looking = [...looking, url].slice(-20); look();
    }
    property var looking: []
    function look() {
        if (picProc.running || !looking.length) return;
        picProc.command = ["timeout", "5", Lumen.home + "/.local/bin/lumen-do", "picture", decodeURIComponent(looking[0].slice(7))];
        picProc.running = true;
    }
    Process {
        id: picProc
        onExited: code => {
            const url = root.looking[0], p = Object.keys(root.pics).length < 200 ? Object.assign({}, root.pics) : {};
            p[url] = code === 0; root.pics = p;
            root.looking = root.looking.slice(1);
            // a file that isn't there yet may come later
            if (code !== 0) forgetBad.restart();
            Qt.callLater(root.look);
        }
    }
    Timer { id: forgetBad; interval: 30000; onTriggered: { const p = {}; for (const u in root.pics) if (root.pics[u]) p[u] = true; root.pics = p } }

    // ---------- live activities ----------
    function setActivity(id, json) {
        return receive(id, m => {
            const a = Schema.activity(json);
            a.app = id; a.name = m.name; a.icon = a.icon || m.icon; a.canOpen = m.open !== null;
            check(a.image); a.expires = Date.now() + a.seconds * 1000;
            const i = activities.findIndex(o => o.app === id);
            // An update keeps its place, so two busy apps don't fight over the island.
            activities = i < 0 ? [a, ...activities].slice(0, 12) : activities.map((o, n) => n === i ? a : o);
        });
    }
    // Lumen's own extras can show one too, without a manifest. fn(action) hears its buttons, "open" is the card itself
    property var ours: ({})
    function show(id, data, fn) {
        const a = Schema.activity(JSON.stringify(data)); a.app = "lumen " + id; a.name = data.name ?? "Lumen"; a.icon = a.icon || "extension"; a.canOpen = data.open === true; a.expires = Date.now() + a.seconds * 1000;
        ours[a.app] = fn ?? (() => {}); check(a.image);
        activities = activities.some(o => o.app === a.app) ? activities.map(o => o.app === a.app ? a : o) : [a, ...activities].slice(0, 12);
    }
    function hide(id) { clearActivity("lumen " + id) }
    function clearActivity(id) { if (activities.some(a => a.app === id)) activities = activities.filter(a => a.app !== id) }
    Timer {
        interval: 5000; repeat: true
        running: root.activities.length > 0
        onTriggered: {
            const now = Date.now();
            if (root.activities.some(a => a.expires <= now)) root.activities = root.activities.filter(a => a.expires > now);
        }
    }

    // Countdowns ("until") tick once a second, only while one is showing.
    property real now: Date.now()
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: root.shownActivities.some(a => a.until > 0); onTriggered: root.now = Date.now() }
    function countdown(a) {
        const s = Math.max(0, Math.ceil(a.until - now / 1000)), h = Math.floor(s / 3600);
        return (h ? h + ":" + String(Math.floor(s % 3600 / 60)).padStart(2, "0") : Math.floor(s / 60)) + ":" + String(s % 60).padStart(2, "0");
    }

    // ---------- desktop widgets ----------
    function setWidget(id, json) {
        return receive(id, m => {
            const w = Schema.widget(json);
            check(w.image); w.app = id; w.icon = w.icon || m.icon; w.title = w.title || m.name; w.canOpen = m.open !== null;
            widgets = Object.assign({}, widgets, { [id]: w });
            saveSoon.restart();
        });
    }
    function clearWidget(id) {
        if (!(id in widgets)) return;
        const w = Object.assign({}, widgets); delete w[id]; widgets = w;
        saveSoon.restart();
    }
    // The last widget data is kept, so widgets are still there after a restart.
    property var stored: ({})
    function restore() {
        for (const id in stored)
            if (id in manifests && !(id in widgets)) {
                try {
                    const w = Schema.widget(JSON.stringify(stored[id]));
                    if (typeof stored[id].image === "string" && stored[id].image.startsWith("file://"))
                        w.image = Schema.image(decodeURIComponent(stored[id].image.slice(7)));
                    check(w.image); w.app = id; w.icon = w.icon || manifests[id].icon; w.canOpen = manifests[id].open !== null;
                    widgets = Object.assign({}, widgets, { [id]: w });
                } catch (e) {}
                delete stored[id];
            }
    }
    onManifestsChanged: restore()
    FileView {
        id: store
        path: Lumen.home + "/.cache/lumen/app-widgets.json"
        printErrors: false
        onLoaded: { try { root.stored = JSON.parse(text()) || {} } catch (e) { root.stored = {} } root.restore() }
    }
    Timer { id: saveSoon; interval: 5000; onTriggered: store.setText(JSON.stringify(root.widgets)) }

    // ---------- notifications ----------
    // Looks like a normal notification to the cards in the island and control centre.
    component AppNotif: QtObject {
        property string app
        property string key
        property string id
        property string appName
        property string summary
        property string body
        property string picture
        readonly property string image: root.pic(picture)
        property string symbol
        property string appIcon: ""
        property var actions: []
        property int urgency: NotificationUrgency.Normal
        property real expireTimeout
        readonly property bool plain: true
        function dismiss() { root.dropNotif(this) }
    }
    Component { id: notifC; AppNotif {} }
    property int serial: 0
    function dropNotif(n) {
        notifs = notifs.filter(o => o !== n);
        Notifs.dismissPopup(n);
        n.destroy(1000); // cards may still be fading out
    }
    function notify(id, json) {
        return receive(id, m => {
            const d = Schema.notification(json);
            if (isOff(id)) throw new Error("the user turned this app off");
            if (!allowed(id + " notify", 5, 0.34)) throw new Error("too many notifications, slow down");
            check(d.image);
            const key = d.id || "n" + (++serial);
            for (const old of notifs.filter(n => n.app === id && n.key === key)) old.dismiss();
            const mine = notifs.filter(n => n.app === id);
            if (mine.length >= 10) mine[0].dismiss();
            const n = notifC.createObject(root, {
                app: id, key: key, id: "app:" + id + ":" + key + ":" + (++serial), appName: m.name, summary: d.title, body: d.text,
                picture: d.image, symbol: d.icon || m.icon, expireTimeout: d.seconds * 1000,
                urgency: d.urgent ? NotificationUrgency.Critical : NotificationUrgency.Normal
            });
            n.actions = d.actions.map(b => ({ text: b.label || b.id, invoke: () => { root.run(id, b.id, "notification", key); n.dismiss() } }));
            notifs = [...notifs, n];
            Notifs.pop(n);
            return "ok " + key;
        });
    }
    function clearNotif(id, key) { for (const n of notifs.filter(n => n.app === id && (!key || n.key === key))) n.dismiss() }

    // ---------- the user pressed something ----------
    // The app hears about it, and if its manifest names a command for it, that runs too.
    function run(id, action, from, key) {
        if (id.startsWith("lumen ")) { const f = ours[id]; if (f) f(action); return }
        const m = manifests[id];
        if (!m) return;
        const cmd = action === "open" ? m.open : (Object.prototype.hasOwnProperty.call(m.actions, action) ? m.actions[action] : null);
        if (cmd) Quickshell.execDetached(cmd);
        actionTriggered(JSON.stringify({ app: id, action: action, from: from, id: key || "" }));
    }

    function describe() {
        return JSON.stringify(list.map(m => ({ id: m.id, name: m.name, about: m.about, on: !isOff(m.id), activity: activities.some(a => a.app === m.id),
                                               widget: m.id in widgets, notifications: notifs.filter(n => n.app === m.id).length })));
    }
    function toneColor(t) { return Theme[t] ?? Theme.accent }
}
