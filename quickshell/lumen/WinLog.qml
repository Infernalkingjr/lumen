pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "extras" as All
import "extras/Round3Rules.js" as Rules

// Which window was in front when, for the extras that look back (extras/round3.js). Nothing is written down unless one of them is on.
// It stays in ~/.config/lumen/window-log.json, only for you, for two weeks. Private windows and password managers are left out,
// and titles are only kept for the extras that show them.
Singleton {
    id: root
    readonly property var users: ["timeline", "hadit", "backto", "trio", "keyhint", "likeday"].filter(e => Extras.on(e))
    readonly property bool wanted: users.length > 0
    readonly property bool titles: users.some(e => ["timeline", "hadit", "backto"].includes(e))
    property var list: []            // see Rules.cleanLog
    property var opens: []           // [{ a, at }]
    property var now: null           // the one in front
    readonly property int known: wanted ? DesktopEntries.applications.values.length : 0       // they're only read once somebody asks, and then it takes a moment
    readonly property bool away: idle.isIdle || Sys.locked
    signal opened(string app)

    All.Secret {
        id: file
        name: root.wanted ? "window-log" : ""
        onRead: t => { const j = JSON.parse(t); if (!root.list.length) root.list = Rules.cleanLog(j?.list, Date.now(), 14); if (!root.opens.length) root.opens = Rules.cleanOpens(j?.opens, Date.now()) }
    }
    function keep() { if (wanted) file.keep({ list: list, opens: opens }) }
    Timer { id: later; interval: 20000; onTriggered: root.keep() }
    Component.onDestruction: keep()
    function forget() { list = []; opens = []; now = null; file.keep({ list: [], opens: [] }); look() }

    IdleMonitor { id: idle; enabled: root.wanted; timeout: 120; respectInhibitors: true }
    readonly property var front: wanted ? Hyprland.activeToplevel : null
    readonly property string title: front?.title ?? ""
    onFrontChanged: soon.restart()
    onTitleChanged: soon.restart()
    onAwayChanged: look()
    onWantedChanged: look()
    Timer { id: soon; interval: 700; onTriggered: root.look() }       // titles change a few times while a page opens
    Timer { interval: 30000; repeat: true; running: root.wanted && !root.away; onTriggered: root.look() }
    function look() {
        const t = front, a = t ? Hidden.app(t) : "", ok = wanted && !away && a && !Rules.hushed(a, t.title), e = ok ? { a: a, t: titles ? String(t.title ?? "").slice(0, 200) : "", w: Math.max(0, t.workspace?.id ?? 0) } : null, at = Date.now();
        if (now && e && now.a === e.a && now.t === e.t && now.w === e.w) { note(at); return }
        note(at); now = e ? Object.assign(e, { at: at, s: 0 }) : null;
    }
    // what's in front goes in the list once it was there for five seconds, and grows from then on
    function note(at) {
        if (!now) return;
        const s = Math.round((at - now.at) / 1000); if (s < 5 || s - now.s > 120) { if (s - now.s > 120) now = null; return }        // it slept in between
        const l = list.slice(), i = l.length - 1, last = l[i]; now.s = s;
        if (last && last.a === now.a && last.t === now.t && last.w === now.w && (last.at === now.at || now.at - (last.at + last.s * 1000) < 60000)) { l[i] = Object.assign({}, last, { s: Math.round((at - last.at) / 1000) }); now.at = last.at; now.s = l[i].s }
        else l.push(Object.assign({}, now));
        list = l.length > 6200 ? l.slice(-6000) : l; if (!later.running) later.start();
    }
    Connections {
        target: Hyprland; enabled: root.wanted
        function onRawEvent(e) {
            if (e.name !== "openwindow") return;
            const p = e.data.split(","), a = p[2]; if (!a || Rules.hushed(a, p.slice(3).join(","))) return;
            root.opens = Rules.cleanOpens([...root.opens, { a: a, at: Date.now() }], Date.now()); if (!later.running) later.start(); root.opened(a);
        }
    }

    // ---------- back to one of them ----------
    function name(a) { return DesktopEntries.heuristicLookup(a)?.name || a.split(".").pop().replace(/^./, c => c.toUpperCase()) }
    function windowOf(e) { const l = Hyprland.toplevels.values.filter(t => Hidden.app(t) === e.a); return (e.t ? l.find(t => t.title === e.t) : null) ?? null }
    function start(a) { const d = DesktopEntries.heuristicLookup(a); if (d) d.execute(); return !!d }
    // the launcher gives the window under it the keyboard back, so first that
    function leave(run) { Lumen.close(); after.run = run; after.restart() }
    Timer { id: after; property var run; interval: 260; onTriggered: { const r = run; run = null; if (r) r() } }
    // the same window if it's still there, another one of the app, or the app
    function go(e) {
        const t = windowOf(e) ?? Hyprland.toplevels.values.find(t => Hidden.app(t) === e.a);
        if (t) Hidden.go(t); else if (!start(e.a)) Action.show("block", "Couldn't open " + name(e.a));
    }

    // ---------- the launcher ----------
    readonly property var words: ({ yesterday: [1, 0], "this week": [7, -1], today: [0, -1] })
    function row(name, comment, icon, run, more) { return LaunchMore.row(name, comment, icon, run, more) }
    // "yesterday report" finds what you had, "like last friday" sets it up again. null when it's something else
    function rows(q) {
        let m;
        if (Extras.on("hadit") && (m = /^(yesterday|today|this week|had)(?: (.*))?$/.exec(q))) {
            const d = new Date(), day = n => new Date(d.getFullYear(), d.getMonth(), d.getDate() - n).getTime(), r = words[m[1]] ?? [14, -1];
            const l = Rules.had(list, m[2], day(r[0]), day(r[1])).slice(0, 40);
            return l.length ? l.map((e, i) => row(e.t || name(e.a), name(e.a) + ", " + Qt.formatDate(new Date(e.at), "dddd") + " at " + Theme.time(new Date(e.at)) + (windowOf(e) ? ". Still open" : ""), "history", () => { leave(() => go(e)) }, { id: "had" + i })) : [row(m[2] ? "Nothing like that" : "Nothing yet", "It only knows what was open since you switched this on", "history", () => {}, { id: "had" })];
        }
        if (Extras.on("likeday") && (m = /^like (.+)$/.exec(q))) {
            const at = Rules.dayOf(m[1], Date.now()); if (!at) return null;
            const l = Rules.dayApps(list, at), day = Qt.formatDate(new Date(at), "dddd d MMMM");
            return [l.length ? row("Set it up like " + day, Rules.and(l.map(x => name(x.a) + (x.w ? " on " + x.w : ""))), "event_repeat", () => { leave(() => setUp(l)) }, { id: "like" }) : row("Nothing from " + day, "It only knows the days since you switched this on", "event_repeat", () => {}, { id: "like" })];
        }
        return null;
    }
    // windows that are open go to their place, the rest is opened there. Nothing is closed
    function setUp(l) {
        for (const x of l) {
            const have = Hyprland.toplevels.values.filter(t => Hidden.app(t) === x.a);
            if (have.length) { if (x.w) for (const t of have) Scenes.send("0x" + t.address, x.w) } else { if (x.w) Scenes.expect(x.a, x.w); start(x.a) }
        }
    }

    // ---------- three that go together ----------
    property var groups: []          // [[app, app, app]…]
    property var refused: []
    All.Kept { id: groupFile; name: Extras.on("trio") ? "app-groups" : ""; onRead: t => { const j = JSON.parse(t), ok = l => (Array.isArray(l) ? l : []).filter(g => Array.isArray(g) && g.length === 3 && g.every(a => typeof a === "string" && a)); root.groups = ok(j?.groups).slice(0, 20); root.refused = ok(j?.refused).slice(-60) } }
    function keepGroups() { groupFile.keep({ groups: groups, refused: refused }) }
    function groupRows(q) {
        if (!Extras.on("trio") || q.length < 2) return [];
        return groups.filter(g => g.some(a => name(a).toLowerCase().startsWith(q)) || "together".startsWith(q)).slice(0, 3).map(g => row("Open " + Rules.and(g.map(name)), "Together. Shift+Enter forgets this", "library_add", other => {
            Lumen.close(); if (other) { groups = groups.filter(x => x !== g); keepGroups(); return } for (const a of g) if (!Hyprland.toplevels.values.some(t => Hidden.app(t) === a)) start(a) }, { id: "together " + g.join() }));
    }
}
