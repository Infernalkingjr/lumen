pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import "extras" as All
import "ZenRules.js" as Rules

// Zen: a calm way to study. The wallpaper, widgets, notifications and the forum only look at what's below, so there's nothing of theirs to
// put back. What does change something (game mode, sounds, windows, the status) is written down first, in ~/.cache/lumen/zen.json, and put
// back when Zen ends. If Lumen stopped in the middle, that happens when it starts again: Zen never goes on by itself.
Singleton {
    id: root
    readonly property string name: Rules.NAME
    property bool on: false
    property bool entering: false        // the screen is going quiet (ZenStart)
    property bool fresh: false           // it was just turned on, so its card goes away by itself
    property real since: 0

    // ---------- settings ----------
    property var prefs: Rules.clean(null)
    function set(k, v) { if (!Rules.good(k, v) || prefs[k] === v) return; prefs = Object.assign({}, prefs, { [k]: v }); file.keep(prefs) }
    function flip(k) { set(k, !prefs[k]) }
    All.Own { id: file; name: "zen"; onRead: t => root.prefs = Rules.clean(JSON.parse(t)) }

    // this time only: the card in the island can switch these without changing the settings
    property bool calmWall: true
    property bool muting: false
    readonly property bool quiet: on && prefs.notes
    readonly property bool alone: on && prefs.widgets        // only Now playing is on the wallpaper
    readonly property bool chatsOff: on && prefs.forum
    readonly property string picture: Lumen.wallDir + "/" + Rules.file(prefs.picture)
    readonly property string wall: on && calmWall && look.there ? picture : ""
    property bool slow: false            // the wallpaper takes its time
    FileView { id: look; property bool there: false; path: root.picture; printErrors: false; blockLoading: true; onLoaded: there = true; onLoadFailed: there = false }

    // ---------- on and off ----------
    function toggle() { if (entering) { entering = false; return } if (on) leave(); else start() }
    function start() {
        if (on || entering) return;
        Lumen.close();
        if (Theme.ms(100) > 0) entering = true; else begin();        // ZenStart calls begin() once the screen is quiet
    }
    function begin() {
        if (on) return;
        settle();                        // something may be left of last time
        since = Date.now(); passed = ({}); calmWall = prefs.wall; slow = true; fresh = true;
        owe = Object.assign(empty(), { on: true, since: since, muted: owe.muted, game: prefs.game && Game.on, music: prefs.music && humHere });
        on = true;
        if (owe.game) Game.ask("off");
        if (owe.music) hum("--calm");
        muting = prefs.mute;
        tellForum();
        Lumen.panel = "zen";
    }
    function leave() {
        if (!on) return;
        on = false; muting = false; fresh = false; slowly.restart();
        if (Lumen.panel === "zen") Lumen.close();
        owe = Object.assign({}, owe, { on: false });
        settle();
    }
    Timer { id: slowly; interval: 3000; onTriggered: root.slow = root.on }

    // ---------- what has to be put back ----------
    function empty() { return { on: false, since: 0, here: here, game: false, music: false, aside: [], muted: [], status: null } }
    readonly property string here: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? ""
    property var owe: empty()
    onOweChanged: if (store.ready) store.now(owe)
    All.Kept {
        id: store
        path: Lumen.home + "/.cache/lumen/zen.json"; blockWrites: true
        function now(o) { const t = Rules.rest(o) ? JSON.stringify(o) + "\n" : "{}\n"; if (t !== said) { said = t; setText(t) } }
        property string said: "{}\n"
        onLoadFailed: ready = true
        onLoaded: Qt.callLater(() => ready = true)       // also when it was broken
        onRead: t => {
            const o = Rules.owed(JSON.parse(t));
            if (!Rules.rest(o)) return;
            // Hyprland or the computer started again: its windows and game mode are gone anyway
            if (o.here !== root.here) { o.aside = []; o.game = false }
            o.on = false; root.owe = Object.assign(o, { here: root.here });
            later.start();
        }
    }
    Timer { id: later; interval: 1200; onTriggered: if (!root.on) root.settle() }      // windows, sounds and players are known by then
    function settle() {
        const o = Object.assign({}, owe);
        if (o.game && !Game.on) Game.ask("on");
        o.game = false;
        for (const w of o.aside) if (Hidden.wins.some(t => t.address === w.a)) Hyprland.dispatch(`hl.dsp.window.move({ workspace = "${w.ws}", follow = false, window = "address:0x${w.a}" })`);
        o.aside = [];
        if (o.music && Play.hum) hum("--calm-off");
        o.music = false;
        owe = o;
        loud(); tellForum();
    }

    // ---------- music: hum's own calm playlist. An older hum doesn't know it, and then whatever plays goes on ----------
    readonly property var humApp: DesktopEntries.applications.values.find(e => e.id === "local.hum.Player") ?? null
    readonly property bool humHere: humApp !== null
    readonly property bool calm: Play.hum?.trackAlbum === "Calm"
    function hum(what) { if (humApp) Quickshell.execDetached([...humApp.command, what]) }

    // ---------- other apps are silent ----------
    readonly property var sounds: muting || owe.muted.length ? Pipewire.nodes.values.filter(n => n.isSink && n.isStream) : []
    PwObjectTracker { objects: root.sounds }
    // a music player that isn't hum, when there's no hum
    function player(name) { const p = humHere ? null : Play.player; return !!p && !Rules.BROWSER.test(p.identity ?? "") && [p.identity, p.desktopEntry].some(x => x && x.toLowerCase() === name.toLowerCase()) }
    function free(name) { return Rules.own(name) || passed["sound " + name] || Rules.named([name], prefs.appsOk) || player(name) }
    Variants {
        id: ears
        model: root.sounds
        Scope {
            id: ear
            required property var modelData
            readonly property string who: Rules.who(modelData.properties)
            readonly property bool ready: modelData.ready
            readonly property bool silent: ready && (modelData.audio?.muted ?? false)
            property bool mine: false        // it was silenced here
            property bool early: false       // it was there before Zen
            // whether it's silent comes a moment after the rest
            property bool known: false
            onReadyChanged: ask.restart()
            onSilentChanged: ask.restart()
            Component.onCompleted: { early = !root.settled; ask.start() }
            Timer { id: ask; interval: 250; onTriggered: if (ear.ready) { ear.known = true; ear.hear() } }
            function put(v) { mine = v; modelData.audio.muted = v }
            function hear() {
                if (!known || !who) return;
                const id = modelData.id, noted = root.owe.muted.some(m => m.k === who);
                if (root.muting) {
                    if (root.free(who)) { if (mine) { put(false); root.forget(who, id) } return }
                    if (silent) { if (noted && !mine && !early) { mine = true; root.note(who, id) } return }      // the sound server remembered it. Somebody else's own silence stays theirs
                    if (mine) { mine = false; root.pass("sound " + who); root.forget(who, id); return }      // somebody wants to hear it
                    root.note(who, id); put(true);
                } else if (noted) {
                    if (silent) { put(false); mine = false; root.forget(who, -1) } else if (!wait.running) wait.start();
                }
            }
            Timer { id: wait; interval: 2500; onTriggered: if (!root.muting && !ear.silent) root.forget(ear.who, -1) }
        }
    }
    function note(k, id) { if (!owe.muted.some(m => m.k === k && m.id === id)) owe = Object.assign({}, owe, { muted: [...owe.muted.filter(m => m.k !== k || sounds.some(n => n.id === m.id)), { k: k, id: id }] }) }
    function forget(k, id) { const l = owe.muted.filter(m => m.k !== k || (id >= 0 && m.id !== id)); if (l.length !== owe.muted.length) owe = Object.assign({}, owe, { muted: l }) }
    property bool settled: false
    Timer { id: settling; interval: 1500; onTriggered: root.settled = true }
    onMutingChanged: { settled = false; if (muting) { settling.restart(); listen() } else { settling.stop(); loud() } }
    onPrefsChanged: if (muting) listen()
    function listen() { for (const e of ears.instances) e.hear() }
    // back as it was. An app that's gone is still remembered as silent by the sound server, so its next sound is put right too
    function loud() {
        if (muting) return;
        for (const m of owe.muted) for (const e of ears.instances) if (e.ready && e.modelData.id === m.id && e.who === m.k) { if (e.silent) e.put(false); e.mine = false; forget(m.k, m.id) }
        listen();
    }

    // ---------- what's blocked ----------
    property var passed: ({})            // "app discord", "site reddit": until when it's fine. "sound Tone": heard this time
    function pass(what, until) { passed = Object.assign({}, passed, { [what]: until ?? Infinity }) }
    // out of the way, not closed: it comes back to its workspace when Zen ends
    function aside(t) {
        const ws = t?.workspace?.id ?? 0;
        if (!on || !t || !Hidden.ok(t.address) || ws < 1) return;
        owe = Object.assign({}, owe, { aside: [...owe.aside.filter(w => w.a !== t.address), { a: t.address, ws: ws }] });
        Hidden.hide(t.address);
    }
    Connections { target: Hidden; enabled: root.on && root.owe.aside.length > 0; function onWinsChanged() { again.restart() } }
    // one that was brought back by hand stays where it is now
    Timer { id: again; interval: 600; onTriggered: { const l = root.owe.aside.filter(w => Hidden.wins.some(t => t.address === w.a)); if (l.length !== root.owe.aside.length) root.owe = Object.assign({}, root.owe, { aside: l }) } }

    // ---------- the status on the forum ----------
    function tellForum() {
        if (!Forum.knows("status")) return;
        const there = Forum.mine.status ?? "", s = owe.status;
        if (on && prefs.status) {
            if (s?.put === prefs.status) return;
            owe = Object.assign({}, owe, { status: { put: prefs.status, was: s ? s.was : there, until: s ? s.until : Forum.mine.until ?? 0 } });
            Forum.setMine({ status: prefs.status, hours: 8 });      // so it ends by itself if this computer doesn't come back
        } else if (s) {
            const over = s.until > 0 && s.until * 1000 <= Date.now();
            if (there === s.put || there === "" && Date.now() - owe.since > 8 * 3600000) Forum.setMine(over || !s.was ? { status: "" } : s.until > 0 ? { status: s.was, until: s.until } : { status: s.was });
            owe = Object.assign({}, owe, { status: null });
        }
    }
    readonly property bool forumKnows: Forum.knows("status")
    onForumKnowsChanged: if (on || owe.status) told.restart()
    Timer { id: told; interval: 800; onTriggered: root.tellForum() }
    readonly property string statusPref: prefs.status
    onStatusPrefChanged: if (on) tellForum()

    // ---------- the shortcut. A key that already does something is left alone, see Binds ----------
    HotKey { extra: "zen"; key: root.prefs.key; name: root.name; onDown: root.toggle() }
    readonly property string keyTrouble: Binds.trouble["x-zen-key"] ?? ""
}
