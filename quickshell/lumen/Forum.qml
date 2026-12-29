pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The Lumen Forum: chats, threads, and the forum in this desktop's colours. bin/lumen-forum does the talking.
Singleton {
    id: root
    readonly property string tool: Lumen.home + "/.local/bin/lumen-forum"
    readonly property string site: Quickshell.env("LUMEN_FORUM_URL") || "https://lumen-forum.pages.dev"
    property bool on: false              // connected
    property bool down: false            // no answer for a while
    property bool connecting: false
    property string problem: ""
    property string me: ""
    property var chats: []
    property var threads: []
    property int calls: 0
    property var faces: ({})
    // what this forum knows. An older one says nothing, and then nothing that needs it is shown
    property var can: []
    property var friends: []             // people who follow each other: { id, name, online, status, poke }
    property var pokes: []
    property var mine: ({})              // { status, until, online, poke }: what others see of you
    property var soon: []                // days and events in your chats
    readonly property var signs: ({ up: "thumb_up", heart: "favorite", laugh: "sentiment_very_satisfied", sad: "sentiment_dissatisfied", done: "check" })
    function knows(what) { return on && can.includes(what) }
    readonly property int unread: on ? chats.reduce((n, c) => n + (c.kind === "all" ? 0 : c.fresh), 0) : 0

    // ---------- what's open: { what: "chat" | "thread", id } ----------
    property var at: null
    property var open: null              // the answer for it
    property string tab: "chats"         // chats | threads | new
    property var people: []
    property var drafts: ({})
    property string error: ""
    property bool sending: false
    property int views: 0                // how many of the panel and the window are there
    property bool windowOpen: false
    readonly property bool seen: views > 0 && !Sys.locked
    signal arrived()

    function show(what, id) {
        if (at?.what === what && at?.id === id && open) { load(); return }
        at = { what: what, id: id }; open = null; error = ""; tab = what === "chat" ? "chats" : "threads"; load();
    }
    function load() { if (at && on) send(at.what === "chat" ? { do: "chat", id: at.id, seen: seen ? 1 : 0 } : { do: "thread", id: at.id }, a => took(a), { at: at }) }
    function took(a) {
        if (a.error) { error = a.error; return }
        if (a.id !== at?.id || ("posts" in a) !== (at.what === "thread")) return;
        const was = open; open = a; arrived();
        for (const n of notes.filter(n => n.chat === a.id && at.what === "chat" && seen)) n.dismiss();
    }
    function older() {
        const first = open?.messages?.[0];
        if (first) send({ do: "chat", id: at.id, before: first.id }, a => { if (!a.error && a.id === open?.id) open = Object.assign({}, open, { messages: a.messages.concat(open.messages), more: a.more }) });
    }
    // Excalidraw boards: the link is long, so it's shown as a card
    function boards(text) { return text.match(/https:\/\/excalidraw\.com\/#(?:room=[0-9a-f]{20}|json=[\w-]{5,40}),[\w-]{22}(?![\w-])/g) ?? [] }
    function wordsOf(text) { let t = text; for (const b of boards(text)) t = t.replace(b, ""); return boards(text).length ? t.trim() : text }
    function openBoard(url) { if (boards(url)[0] === url) { Lumen.close(); Quickshell.execDetached(["xdg-open", url]) } }
    function say(text, done, board) {
        if (!(text.trim() || board) || sending || !at) return;
        sending = true; error = "";
        send({ do: at.what === "chat" ? "say" : "reply", id: at.id, text: text, board: board === true }, a => { sending = false; if (a.error) error = a.error; else { done(); load(); if (a.board) openBoard(a.board) } });
    }
    function remove(id) { send({ do: "delete", id: at.id, message: id }, a => { if (a.error) error = a.error; else load() }) }
    function findPeople() { send({ do: "people" }, a => { if (a.error) error = a.error; else people = a.people }) }
    function start(ids, name) { send({ do: "start", people: ids, name: name }, a => { if (a.error) error = a.error; else show("chat", a.id) }) }
    function openNew() { const c = chats.find(c => c.kind !== "all" && c.fresh > 0); if (c) show("chat", c.id); if (windowOpen) raise(); else Lumen.panel = "forum" }
    signal raise()
    function browse(path) { Lumen.close(); Quickshell.execDetached(["xdg-open", site + path]) }
    onSeenChanged: if (seen && at) load()

    // ---------- the line ----------
    property int count: 0
    property var waiting: ({})
    function send(what, then) {
        if (!line.running) { then({ error: "Lumen isn't connected" }); return }
        const n = ++count; waiting[n] = then;
        line.write(JSON.stringify(Object.assign({ n: n }, what)) + "\n");
    }
    Process {
        id: line
        running: true
        command: [root.tool, "run"]
        stdinEnabled: true
        stdout: SplitParser { onRead: text => { let j = null; try { j = JSON.parse(text) } catch (e) { return } root.hear(j) } }
        onExited: { const w = root.waiting; root.waiting = ({}); for (const n in w) w[n]({ error: "That didn't work. Try again" }); if (root.on) again.restart() }
    }
    Timer { id: again; interval: 5000; onTriggered: line.running = true }
    function hear(j) {
        if (j.off) { on = false; can = []; friends = []; pokes = []; mine = {}; soon = []; me = ""; chats = []; threads = []; at = null; open = null; known = null; return }
        if (j.down !== undefined) { down = j.down; return }
        if (j.faces) { faces = j.faces; return }
        if (j.answer) { const f = waiting[j.n]; delete waiting[j.n]; if (f) f(j.answer); return }
        if (!j.feed) return;
        const first = !on; on = true; down = false;
        const before = JSON.stringify(at?.what === "chat" ? chats.find(c => c.id === at.id) : threads.find(t => t.id === at?.id));
        can = j.feed.can ?? []; friends = j.feed.friends ?? []; pokes = j.feed.pokes ?? []; mine = j.feed.mine ?? {}; soon = j.feed.soon ?? [];
        me = j.feed.me; chats = j.feed.chats; threads = j.feed.threads; calls = j.feed.calls;
        news();
        if (first) match.restart();
        if (at && before !== JSON.stringify(at.what === "chat" ? chats.find(c => c.id === at.id) : threads.find(t => t.id === at.id))) load();
    }

    // something small, and then the open chat again
    function act(what) { send(what, a => { if (a.error) error = a.error; else load() }) }
    function setMine(o) { send(Object.assign({ do: "me" }, o, ...["online", "poke"].filter(k => k in o).map(k => ({ [k]: o[k] ? 1 : 0 }))), a => { if (a.error) console.warn("lumen: forum:", a.error); else mine = Object.assign({}, mine, o) }) }
    // a card of its own in the island: { title, text, icon, image, button, run }
    function tell(o) { const n = plainC.createObject(root, { id: "forum:" + (o.key ?? o.title), summary: o.title, appName: o.app ?? "Forum", body: o.text ?? "", image: o.image ?? "", symbol: o.icon ?? "forum", button: o.button ?? "", run: o.run ?? null }); told = [...told, n]; Notifs.pop(n); return n }
    property var told: []
    Component {
        id: plainC
        QtObject {
            id: one
            property string id
            property string summary
            property string body
            property string image
            property string symbol
            property string button
            property var run
            property string appName: "Forum"
            readonly property bool plain: true
            readonly property string appIcon: ""
            readonly property int urgency: NotificationUrgency.Normal
            readonly property real expireTimeout: 0
            readonly property var actions: button ? [{ text: button, invoke: () => one.open() }] : []
            function open() { const f = one.run; one.dismiss(); if (f) f() }
            function dismiss() { if (!root.told.includes(one)) return; root.told = root.told.filter(n => n !== one); Notifs.dismissPopup(one); one.destroy(1000) }
        }
    }

    // ---------- connecting ----------
    function connect() { if (!joining.running) { problem = ""; connecting = true; joining.running = true } }
    function cancel() { joining.running = false; connecting = false }
    function disconnect() { hear({ off: true }); line.running = false; leaving.running = true }
    Process {
        id: joining
        command: [root.tool, "connect"]
        stderr: StdioCollector { id: joinErr }
        onExited: code => {
            if (!root.connecting) return;
            root.connecting = false;
            if (code === 0) { line.running = false; Qt.callLater(() => line.running = true); if (!root.windowOpen) Lumen.panel = "forum" }
            else root.problem = joinErr.text.trim().split("\n").pop().replace(/^lumen-forum: /, "") || "That didn't work. Try again";
        }
    }
    Process { id: leaving; command: [root.tool, "disconnect"] }

    // ---------- the forum looks like this desktop ----------
    readonly property string look: {
        const t = Theme.last;
        if (!t) return "";
        const o = { name: t.name ?? "", corners: Prefs.corners, font: Prefs.font, barFont: Prefs.barFont, attach: Prefs.attach, bottom: Prefs.place === "bottom", black: Prefs.ink === "black", edge: Prefs.edge, opacity: Prefs.opacity };
        for (const k of ["bg", "surface", "surface2", "overlay", "text", "subtext", "accent", "red", "yellow"]) if (t[k]) o[k] = t[k];
        return JSON.stringify({ look: o, wall: Prefs.forumWall ? Lumen.wallpaper : "", from: Lumen.wallpaper });     // from: only a few of its colours are sent
    }
    onLookChanged: match.restart()
    // a scene changes several things one after the other: sent once it's quiet
    Timer { id: match; interval: 1500; onTriggered: if (root.on && root.look && !Theme.previewing) root.send(Object.assign({ do: "look" }, JSON.parse(root.look)), a => { if (a.error) console.warn("lumen: forum look:", a.error) }) }

    // ---------- new messages ----------
    property var known: null             // chat → its newest message that was looked at here
    property var notes: []
    function news() {
        const was = known, now = {};
        for (const c of chats) {
            now[c.id] = c.message?.id ?? 0;
            if (c.fresh === 0) for (const n of notes.filter(n => n.chat === c.id)) n.dismiss();
            if (!was || c.kind === "all" || !c.message || c.message.own || c.message.id <= (was[c.id] ?? 0) || c.fresh === 0) continue;
            if (!Prefs.forumNotes || (seen && at?.what === "chat" && at.id === c.id)) continue;
            for (const n of notes.filter(n => n.chat === c.id)) n.dismiss();
            const n = noteC.createObject(root, { chat: c.id, id: "forum:" + c.message.id, summary: c.kind === "dm" ? c.message.by : c.message.by + " in " + c.name, body: c.message.text, image: faces[c.message.by] ?? "" });
            notes = [...notes, n];
            Notifs.pop(n);
        }
        known = now;
    }
    Component {
        id: noteC
        QtObject {
            id: note
            property int chat
            property string id
            property string summary
            property string body
            property string image
            readonly property string appName: "Forum"
            readonly property string symbol: "forum"
            readonly property bool plain: true
            readonly property string appIcon: ""
            readonly property int urgency: NotificationUrgency.Normal
            readonly property real expireTimeout: 0
            readonly property var actions: [{ text: "Reply", invoke: () => note.open() }]
            function open() { root.show("chat", note.chat); if (root.windowOpen) root.raise(); else Lumen.panel = "forum"; note.dismiss() }
            function dismiss() { if (!root.notes.includes(note)) return; root.notes = root.notes.filter(n => n !== note); Notifs.dismissPopup(note); note.destroy(1000) }
        }
    }

    // a day has no hour: it's the same day everywhere, so it's kept as UTC
    function dayOf(at, day) { const d = new Date(at * 1000); return day ? new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()) : d }
    function left(at, day) {
        const now = new Date(), d = dayOf(at, day), days = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(now.getFullYear(), now.getMonth(), now.getDate())) / 86400000), m = Math.round((d - now) / 60000);
        if (days < 0 || (!day && m < -120)) return "over";
        if (day || days > 1) return days === 0 ? "today" : days === 1 ? "tomorrow" : "in " + days + " days";
        const h = Math.round(m / 60);
        return m < 1 ? "now" : m < 60 ? "in " + m + " min" : h < 24 ? "in " + h + (h === 1 ? " hour" : " hours") : "tomorrow";
    }
    function when(t) { const d = new Date(t * 1000), today = d.toDateString() === new Date().toDateString(); return (today ? "" : Qt.formatDate(d, "d MMM") + ", ") + Theme.time(d) }
    function command(what, arg) {
        if (what === "state") return JSON.stringify({ on: on, me: me, unread: unread, chats: chats, threads: threads.length, list: threads, at: at, open: open, error: error, notes: notes.map(n => n.summary + ": " + n.body), look: look, down: down, can: can, friends: friends, pokes: pokes, mine: mine, soon: soon, told: told.map(n => n.summary + ": " + n.body) });
        if (what === "chat" || what === "thread") show(what, Number(arg)); else if (what === "say") say(arg, () => {}); else if (what === "draw") say(arg, () => {}, true); else if (what === "connect") connect(); else if (what === "disconnect") disconnect();
        else if (what === "window") windowOpen = !windowOpen; else if (what === "tab") tab = arg; else return "what?";
        return "ok";
    }
}
