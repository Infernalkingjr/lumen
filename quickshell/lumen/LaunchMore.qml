pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "extras" as All

// More that the launcher finds and does (extras/tools2.js). Each part only works while its extra is on, and only while the launcher is open.
Singleton {
    id: root
    readonly property string tool: Lumen.home + "/.local/bin/lumen-tools"
    readonly property bool any: ["appkeys", "snippets", "appfiles", "bookmarks", "notefind", "spell", "tellme", "hadit", "likeday", "trio"].some(e => Extras.on(e))
    property string query: ""
    readonly property string q: query.trim().toLowerCase()
    function row(name, comment, icon, run, more) { return { kind: "cmd", data: Object.assign({ name: name, comment: comment, icon: icon, run: run }, more) } }
    function open() { if (Extras.on("appfiles")) files.running = true; if (Extras.on("bookmarks")) marks.running = true; if (Extras.on("tellme")) jobs.running = true }
    function close() { query = ""; removing = null; noted = { q: "", list: [] } }
    // a program of ours that says one thing in JSON
    component Helper: Process { id: a; signal said(var j); property string give: ""; stdinEnabled: give !== ""; onStarted: if (give) { write(give + "\n"); stdinEnabled = false }
                             stdout: StdioCollector { id: o } onExited: { let j = null; try { j = JSON.parse(o.text) } catch (e) {} a.stdinEnabled = Qt.binding(() => a.give !== ""); a.said(j) } }

    // the list is only this: "done", "back …", "spell …", "snippets". null when it's a normal search
    readonly property var alone: {
        let m; const past = WinLog.wanted ? WinLog.rows(q) : null; if (past) return past;
        if (Extras.on("tellme") && (m = /^done(?: (.*))?$/.exec(q))) return doneRows(m[1] ?? "");
        if (Extras.on("tellme") && (m = /^back(?: (.*))?$/.exec(q))) return siteRows(m[1] ?? "");
        if (Extras.on("spell") && (m = /^spell (.+)$/.exec(q))) return spellRows(m[1].trim());
        if (Extras.on("snippets") && (m = /^snip(?:pets?)?(?: (.*))?$/.exec(q))) return snipRows(m[1] ?? "", true);
        return null;
    }

    // ---------- two letters for an app ----------
    property var keys: ({})          // letters → desktop id
    All.Kept { name: Extras.on("appkeys") ? "app-keys" : ""; id: keyFile; onRead: j => { const v = JSON.parse(j), o = {}; for (const k of Object.keys(v ?? {})) if (/^[a-z0-9]{1,4}$/.test(k) && typeof v[k] === "string") o[k] = v[k]; root.keys = o } }
    function setKey(id, k) { const o = {}; for (const x of Object.keys(keys)) if (keys[x] !== id && x !== k) o[x] = keys[x]; if (k) o[k] = id; keys = o; keyFile.keep(o) }
    function keyOf(id) { return Object.keys(keys).find(k => keys[k] === id) ?? "" }
    readonly property var keyed: Extras.on("appkeys") && Object.keys(keys).includes(q) ? DesktopEntries.applications.values.find(e => e.id === keys[q]) ?? null : null
    signal now(var entry)
    onKeyedChanged: if (keyed && Extras.opt("appkeys", "fast")) fast.restart(); else fast.stop()
    Timer { id: fast; interval: 260; onTriggered: if (root.keyed) root.now(root.keyed) }        // another letter may still come

    // ---------- snippets ----------
    property var snips: []           // [{ name, text }]
    All.Secret { name: Extras.on("snippets") ? "snippets" : ""; id: snipFile; onRead: j => { const v = JSON.parse(j); if (Array.isArray(v)) root.snips = v.filter(s => typeof s?.name === "string" && typeof s.text === "string").slice(0, 500) } }
    function setSnips(l) { snips = l; snipFile.keep(l) }
    function filled(t) { const d = new Date(); return t.replace(/\{date\}/g, Qt.formatDate(d, "d MMMM yyyy")).replace(/\{time\}/g, Theme.time(d)).replace(/\{copied\}/g, () => Quickshell.clipboardText) }
    // One line is typed, so what you copied stays. More than one is pasted: Enter would send it in a chat
    function paste(t) {
        t = filled(t); Lumen.close(); if (!t || typer.running) return;
        typer.text = t; typer.many = /[\n\t]/.test(t); typer.running = true;
    }
    Process {
        id: typer
        property string text
        property bool many
        command: ["sh", "-c", many ? 'umask 077; f=$(mktemp "$XDG_RUNTIME_DIR/lumen-snip-XXXXXX"); cat > "$f"; wl-copy < "$f"; wl-copy -p < "$f"; rm -f "$f"; sleep 0.25; exec wtype -M shift -k Insert -m shift' : "sleep 0.25; exec wtype -"]
        stdinEnabled: true; onStarted: { write(text); stdinEnabled = false } onExited: { text = ""; stdinEnabled = true }
    }
    function snipRows(w, all) {
        const words = w.split(/\s+/).filter(x => x);
        const l = snips.filter(s => (all || words.length) && words.every(x => (all ? s.name + " " + s.text : s.name).toLowerCase().includes(x))).slice(0, all ? 60 : 4).map((s, i) => row(s.name, s.text.replace(/\s+/g, " ").slice(0, 120), "short_text", other => { if (other) { Quickshell.clipboardText = filled(s.text); Lumen.close() } else paste(s.text) }, { id: "snip " + s.name }));
        return all && !w ? [...l, row(snips.length ? "Change your snippets" : "Write your first snippet", snips.length ? "Shift+Enter on one only copies it" : "Words you type often, to paste anywhere", "edit", () => { Lumen.close(); Extras.open("snippets") })] : l;
    }

    // ---------- recent files under their app ----------
    property var recent: []
    Helper { id: files; command: [root.tool, "recents"]; onSaid: j => root.recent = j?.list ?? [] }
    function filesOf(e) {
        if (!Extras.on("appfiles") || !e) return [];
        const run = (e.command?.[0] ?? "").split("/").pop(), real = DesktopEntries.applications.values.find(x => x.id === e.id)?.name ?? e.name;
        return recent.filter(r => r.apps.some(a => a.name === real || (a.exec && a.exec === run))).slice(0, 4).map(r => fileRow(r.path, e));
    }
    function fileRow(path, e) {
        const name = path.split("/").pop(), at = path.slice(0, -name.length - 1).replace(Lumen.home, "~");
        return row(name, at, "subdirectory_arrow_right", other => { Lumen.close(); Quickshell.execDetached(other ? ["xdg-open", path.slice(0, path.lastIndexOf("/"))] : ["sh", "-c", 'gtk-launch "$1" "$2" 2>/dev/null || exec xdg-open "$2"', "sh", e.id, path]) }, { path: path });
    }

    // ---------- bookmarks ----------
    property var bookmarks: []
    Helper { id: marks; command: [root.tool, "bookmarks"]; onSaid: j => root.bookmarks = (j?.list ?? []).map(b => Object.assign(b, { find: (b.name + " " + b.url.replace(/^https?:\/\/(www\.)?/, "") + " " + b.in).toLowerCase() })) }
    readonly property var markRows: {
        if (!Extras.on("bookmarks") || q.length < 2 || !bookmarks.length) return [];
        const w = q.split(/\s+/); return bookmarks.filter(b => w.every(x => b.find.includes(x))).sort((a, b) => b.name.toLowerCase().startsWith(q) - a.name.toLowerCase().startsWith(q)).slice(0, 5)
            .map(b => row(b.name, b.url.replace(/^https?:\/\/(www\.)?/, "").replace(/\/$/, ""), "bookmark", () => { Lumen.close(); Quickshell.execDetached(["xdg-open", b.url]) }, { id: b.url }));
    }

    // ---------- notes ----------
    property var noted: ({ q: "", list: [] })
    readonly property string noting: Extras.on("notefind") && q.length > 2 && !/^[=;:\/]/.test(q) ? q : ""
    onNotingChanged: if (noting) soon.restart(); else noted = { q: "", list: [] }
    Timer { id: soon; interval: 160; onTriggered: if (hunt.running) restart(); else if (root.noting) { hunt.give = root.noting; hunt.running = true } }
    Helper { id: hunt; command: [root.tool, "notes", Extras.opt("notefind", "folder")]; onSaid: j => root.noted = { q: give, list: j?.list ?? [] } }
    readonly property var noteRows: noted.q !== noting || !noting ? [] : noted.list.map(n => row(n.name, n.line || n.in || "Note", "sticky_note_2", () => { Lumen.close(); Quickshell.execDetached(["xdg-open", n.path]) }, { path: n.path }))

    // ---------- spelling ----------
    property var spelt: ({})         // word → what hunspell says
    readonly property string word: { const m = Extras.on("spell") && /^spell (\S.*)$/.exec(q); return m ? m[1].trim() : "" }
    onWordChanged: if (word && !(word in spelt)) spellSoon.restart()
    Timer { id: spellSoon; interval: 200; onTriggered: if (speller.running) restart(); else if (root.word) { speller.give = root.word; speller.running = true } }
    Helper { id: speller; command: [root.tool, "spell"]; onSaid: j => root.spelt = Object.assign({}, root.spelt, { [give]: j ?? { error: "That didn't work" } }) }
    function spellRows(w) {
        const s = spelt[w], copy = t => () => { Quickshell.clipboardText = t; Lumen.close() };
        if (!s) return [row("Looking at " + w, "", "spellcheck", () => {}, { id: "spell" })];
        if (s.error) { const at = s.error.indexOf(". "); return [row(at < 0 ? s.error : s.error.slice(0, at), at < 0 ? "" : s.error.slice(at + 2), "spellcheck", () => {}, { id: "spell" })] }
        if (s.ok) return [row(w, "That's right. Enter copies it", "check", copy(w), { id: "spell" })];
        return s.list.length ? s.list.map((x, i) => row(x, i ? "" : w + " isn't a word it knows. Enter copies this one", "spellcheck", copy(x), { id: "spell" + i })) : [row(w + " isn't a word it knows", "And nothing looks like it", "spellcheck", () => {}, { id: "spell" })];
    }

    // ---------- tell me when it's done, or back ----------
    property var running: []         // commands in terminals
    property var waits: []           // what's waited for: { id, kind: "job" | "site", name, since, text }. Tell.qml does it
    signal wait(var what)
    signal unwait(string id)
    Helper { id: jobs; command: [root.tool, "jobs"]; onSaid: j => root.running = j?.list ?? [] }
    function span(s) { return s < 60 ? s + " s" : s < 3600 ? Math.floor(s / 60) + " min" : Math.floor(s / 3600) + " h " + Math.floor(s % 3600 / 60) + " min" }
    function waitRows(kind) { return waits.filter(w => w.kind === kind).map(w => row(w.name, "Waiting since " + Theme.time(new Date(w.since)) + ". Enter stops that", "hourglass_top", () => unwait(w.id), { id: "wait " + w.id })) }
    function doneRows(w) {
        const l = running.filter(j => !waits.some(x => x.id === "job" + j.pid) && (j.name + " " + j.in).toLowerCase().includes(w)).map(j => row(j.name, "In " + j.in + ", for " + span(j.secs) + ". Enter tells you when it's done", "terminal", () => { wait({ id: "job" + j.pid, kind: "job", name: j.name, pid: j.pid, start: j.start }); Lumen.close() }, { id: "job " + j.pid }));
        const all = [...waitRows("job"), ...l]; return all.length ? all : [row(jobs.running ? "Looking" : w ? "No command like that" : "Nothing runs in a terminal now", "", "terminal", () => {}, { id: "none" })];
    }
    function siteRows(w) {
        w = w.trim().replace(/\/$/, ""); const ok = /^(https?:\/\/)?[a-z0-9.-]*[a-z0-9](\.[a-z0-9-]+|:\d+)[^\s@]*$/.test(w);
        return [...(ok ? [row("Tell me when " + w.replace(/^https?:\/\//, "") + " is back", "Asks that address once a minute, for a day at most", "language", () => { wait({ id: "site" + w, kind: "site", name: w.replace(/^https?:\/\//, ""), url: w }); Lumen.close() }, { id: "site" })] : [row(w ? "Go on, that isn't an address yet" : "Which website?", "Like: back example.com", "language", () => {}, { id: "site" })]), ...waitRows("site")];
    }

    // ---------- what you open at this hour ----------
    readonly property bool learns: Extras.on("learnhour")
    property var opened: ({})        // desktop id → how often in each hour, 24 numbers
    All.Secret { name: root.learns ? "launches" : ""; id: openFile; onRead: j => { const v = JSON.parse(j), o = {}; for (const k of Object.keys(v ?? {})) if (Array.isArray(v[k]) && v[k].length === 24 && v[k].every(n => typeof n === "number" && n >= 0)) o[k] = v[k]; root.opened = o } }
    function learn(id) {
        if (!learns || !id) return;
        const o = {}, h = new Date().getHours();
        for (const k of Object.keys(opened)) { const l = opened[k].map(n => Math.round(n * 0.995 * 1000) / 1000); if (l.some(n => n > 0.05)) o[k] = l }        // old habits fade
        const l = o[id] ?? Array(24).fill(0); l[h] += 1; o[id] = l; opened = o; openFile.keep(o);
    }
    function forgetOpened() { opened = {}; openFile.keep({}) }
    function weight(id, h) { const l = opened[id]; return !l ? 0 : l[h] * 3 + (l[(h + 1) % 24] + l[(h + 23) % 24]) * 1.5 + l.reduce((a, b) => a + b, 0) * 0.08 }
    // the six you open most around now come first, the rest stays by name
    function byHour(list) {
        if (!learns) return list;
        const h = new Date().getHours(), top = list.filter(e => weight(e.id, h) > 0.4).sort((a, b) => weight(b.id, h) - weight(a.id, h)).slice(0, 6);
        return [...top, ...list.filter(e => !top.includes(e))];
    }

    // ---------- taking an app away ----------
    property var removing: null      // the app that's asked about
    property var owner: null         // { kind, pkg, … } or { error }
    function remove(e) { if (!Extras.on("uninstall") || asker.running) return; removing = e; owner = null; asker.command = [tool, "owner", e.id]; asker.running = true }
    Helper { id: asker; onSaid: j => root.owner = j ?? { error: "That didn't work" } }
    readonly property var removeRows: {
        const e = removing, o = owner, no = row("No", "It stays", "close", () => { root.removing = null }, { id: "no" }); if (!e) return [];
        if (!o) return [row("Looking where " + e.name + " is from", "", "search", () => {}, { id: "look" }), no];
        if (o.error) return [row("It can't be taken away here", o.error, "block", () => { root.removing = null }, { id: "no" })];
        if (o.need?.length) return [row(o.need.length === 1 ? o.need[0] + " needs it" : "Other things need it", "So " + o.pkg + " stays: " + o.need.join(", "), "block", () => { root.removing = null }, { id: "no" })];
        const yes = o.kind === "own" ? row("Take " + e.name + " out of the launcher?", "Its entry goes to the trash. The program itself stays", "delete", () => { Lumen.close(); away.command = [root.tool, "unlaunch", o.file]; away.running = true }, { id: "yes" })
            : row("Uninstall " + e.name + "?", "Opens a terminal that shows what goes, and asks again", "delete", () => { Lumen.close(); Quickshell.execDetached(["foot", "-e", "sh", "-c", o.kind === "flatpak" ? 'flatpak uninstall "$2" "$1"; echo; printf "Enter closes this "; read x' : 'sudo pacman -Rs -- "$1"; echo; printf "Enter closes this "; read x', "sh", o.pkg, o.user ? "--user" : "--system"]) }, { id: "yes" });
        return [no, yes];
    }
    Helper { id: away; onSaid: j => Action.show(j?.ok ? "delete" : "block", j?.ok ? "In the trash" : j?.error ?? "That didn't work") }
}
