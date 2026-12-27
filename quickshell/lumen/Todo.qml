pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The to-do list. It's read straight from ~/.config/lumen/todo.json, and Pigeon makes every change
// (`pigeon todo`), so repeating tasks work and nothing in the file is lost. Without Pigeon it's a
// simple list, which still leaves the fields it doesn't know alone.
Singleton {
    id: root
    property var raw: []             // the file, as it is
    property bool broken: false
    property bool pigeon: false      // it's installed
    readonly property var tasks: raw.map((t, i) => ({ t: t, i: i })).filter(x => x.t && typeof x.t.text === "string")
    readonly property int left: tasks.filter(x => x.t.done !== true).length
    readonly property int done: tasks.length - left

    // ---------- what the looks show: late first, then today, then your own order, finished ones last ----------
    readonly property var rows: {
        const now = clock.date, stamp = Qt.formatDateTime(now, "yyyy-MM-ddTHH:mm"), today = stamp.slice(0, 10);
        const tomorrow = Qt.formatDate(new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1), "yyyy-MM-dd");
        return tasks.map(x => {
            const done = x.t.done === true, due = /^\d{4}-\d\d-\d\d(T\d\d:\d\d)?/.exec(x.t.due ?? "")?.[0] ?? "", day = due.slice(0, 10), time = due.slice(11);
            const late = !done && due !== "" && (day < today || (day === today && time !== "" && due < stamp));
            const date = new Date(day + "T12:00"), away = (date - now) / 86400000;
            const when = done || !due ? "" : day === today ? time || "Today" : [day === tomorrow && !time ? "Tomorrow" : away > 0 && away < 6 ? Qt.formatDate(date, "ddd") : Qt.formatDate(date, "d MMM"), late ? "" : time].join(" ").trim();
            return { text: root.clean(x.t.text), raw: x.t.text, done: done, late: late, when: when, id: typeof x.t.id === "string" ? x.t.id : "", at: x.i,
                     rank: done ? 3 : late ? 0 : day === today ? 1 : 2, sort: day + (time || "~") };
        }).sort((a, b) => a.rank - b.rank || (a.rank < 2 && a.sort !== b.sort ? (a.sort < b.sort ? -1 : 1) : a.at - b.at));
    }
    function clean(s) { return s.replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]+/g, " ").slice(0, 300) }
    SystemClock { id: clock; precision: SystemClock.Minutes; onDateChanged: root.remind() }

    // ---------- changes ----------
    function add(text) { text = text.trim().slice(0, 500); if (text) push(null, () => ["add", "--json", "--", text], l => [...l, { text: text, done: false }]) }
    function toggle(row) { if (row.done) undone(row); else finish(row) }
    function finish(row) { push(row, id => ["done", "--json", "--", id], (l, i) => l.map((t, n) => n === i ? Object.assign({}, t, { done: true }) : t)) }
    function undone(row) { push(row, id => ["undone", "--json", "--", id], (l, i) => l.map((t, n) => n === i ? Object.assign({}, t, { done: false }) : t)) }
    function clearDone() { push(null, () => ["clear", "--json"], l => l.filter(t => t?.done !== true)) }
    function open(row) {
        if (!pigeon) { if (row) toggle(row); return }
        Feeds.pigeon(row && /^\w[\w-]{0,79}$/.test(row.id) ? ["todo", row.id] : ["todo"]);
    }

    property var queue: []           // one at a time: { row, args(id), plain(list, index) }
    function push(row, args, plain) { queue = [...queue, { row: row, args: args, plain: plain }]; next() }
    function next() {
        if (!queue.length || proc.running) return;
        const job = queue[0];
        proc.asking = job.row !== null && !job.row.id;   // only Pigeon knows the id of a task the file has none for
        proc.command = ["sh", "-c", "command -v pigeon >/dev/null || exit 127; exec timeout 20 pigeon todo \"$@\"", "sh"].concat(proc.asking ? ["--all", "--json"] : job.args(job.row?.id));
        proc.running = true;
    }
    Process {
        id: proc
        property bool asking
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { id: err }
        onExited: code => {
            const job = root.queue[0];
            root.pigeon = code !== 127 && code !== 2;
            if (code === 0 && asking) {
                let id = "";
                try { id = JSON.parse(out.text)[root.tasks.findIndex(x => x.i === job.row.at && x.t.text === job.row.raw)]?.id ?? "" } catch (e) {}
                if (id) { job.row = Object.assign({}, job.row, { id: id }); Qt.callLater(root.next); return }
                root.problem("The list changed. Try again");
            } else if (code === 127 || code === 2) root.simple(job);   // no Pigeon, or one from before it had a to-do list
            else if (code !== 0) root.problem(err.text.trim().split("\n").pop().replace(/^pigeon: /, "").slice(0, 200) || "Pigeon didn't answer");
            root.queue = root.queue.slice(1);
            Qt.callLater(root.next);
        }
    }
    function simple(job) {
        if (broken) { problem("todo.json can't be read, so nothing was changed"); return }
        let i = -1;
        if (job.row) {
            i = job.row.id ? raw.findIndex(t => t?.id === job.row.id) : raw[job.row.at]?.text === job.row.raw ? job.row.at : raw.findIndex(t => t?.text === job.row.raw);
            if (i < 0) return;
        }
        raw = job.plain(raw, i);
        file.setText(JSON.stringify(raw, null, 2) + "\n");
    }
    function problem(text) { Quickshell.execDetached(["notify-send", "-a", "To-do", "--", "That didn't work", text]) }
    Process { running: true; command: ["sh", "-c", "command -v pigeon"]; onExited: code => root.pigeon = code === 0 }
    FileView {
        id: file
        path: Lumen.home + "/.config/lumen/todo.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const l = JSON.parse(text());
                if (!Array.isArray(l)) throw new Error("not a list");
                root.raw = l; root.broken = false;
            } catch (e) { root.broken = true; console.warn("lumen: bad todo.json", e) }
            root.remind();
        }
    }

    // ---------- reminders ----------
    // At a task's time, or `remind` minutes before. Each is shown once: what was shown is kept in
    // reminded.json, so a restart neither repeats one nor loses one from while Lumen was away.
    property var shown: null         // "id due" → when it was shown
    property var later: ({})         // "id due" → when to show it again
    property var notes: []
    FileView {
        id: memory
        path: Lumen.home + "/.config/lumen/reminded.json"
        printErrors: false
        onLoaded: {
            let j = null;
            try { j = JSON.parse(text()) } catch (e) {}
            root.later = j?.later ?? ({}); root.shown = j?.shown ?? ({}); root.remind();
        }
        onLoadFailed: { if (!root.shown) root.shown = ({}); root.remind() }
    }
    function time(t) {               // when to say it, or 0
        const m = /^(\d{4}-\d\d-\d\d)(T\d\d:\d\d)?/.exec(t.due ?? "");
        if (!m || t.done === true || t.remind === false || (!m[2] && typeof t.remind !== "number")) return 0;
        return new Date(m[1] + (m[2] ?? "T00:00")).getTime() - (typeof t.remind === "number" ? Math.max(0, t.remind) : 0) * 60000 || 0;
    }
    function remind() {           // (a second early is on time: the clock may tick just before the minute)
        if (!shown || broken) return;
        const now = Date.now() + 1000, s = Object.assign({}, shown), l = Object.assign({}, later), keys = [];
        let changed = false;
        for (const x of tasks) {
            const t = x.t, at = time(t), key = (t.id || t.text.slice(0, 80)) + " " + t.due;
            if (!at) continue;
            keys.push(key);
            if (l[key] ? now < l[key] : s[key] || now < at) continue;
            const old = now - (l[key] || at) > 86400000;   // from more than a day ago: too late to be of use
            s[key] = now; delete l[key]; changed = true;
            if (!old) say(t, key, x.i);
        }
        for (const k in s) if (now - s[k] > 30 * 86400000 && !keys.includes(k)) { delete s[k]; changed = true }
        for (const k in l) if (now - l[k] > 7 * 86400000) { delete l[k]; changed = true }
        // the task was finished or moved: its reminder has nothing left to say
        for (const n of notes.slice()) if (!keys.includes(n.key)) n.dismiss();
        if (changed) { shown = s; later = l; keep() }
    }
    function keep() { memory.setText(JSON.stringify({ shown: shown, later: later }) + "\n") }
    function say(t, key, i) {
        for (const n of notes.filter(n => n.key === key)) n.dismiss();
        const time = String(t.due).slice(11, 16), day = String(t.due).slice(0, 10), today = Qt.formatDate(new Date(), "yyyy-MM-dd");
        const n = noteC.createObject(root, { key: key, id: "todo:" + key + ":" + Date.now(), row: { id: t.id ?? "", raw: t.text, at: i, done: false }, summary: clean(t.text),
            body: "Due " + [day === today ? (time ? "" : "today") : Qt.formatDate(new Date(day + "T12:00"), "dddd d MMMM"), time ? "at " + time : ""].join(" ").trim() });
        notes = [...notes, n];
        Notifs.pop(n);
    }
    function snooze(key) { later = Object.assign({}, later, { [key]: Date.now() + 10 * 60000 - 5000 }); keep() }
    // looks like a normal notification to the cards, as Apps.AppNotif does
    Component {
        id: noteC
        QtObject {
            id: note
            property string key
            property string id
            property var row
            property string summary
            property string body
            readonly property string appName: "To-do"
            readonly property string symbol: "task_alt"
            readonly property bool plain: true
            readonly property string image: ""
            readonly property string appIcon: ""
            readonly property int urgency: NotificationUrgency.Normal
            readonly property real expireTimeout: 30000
            readonly property var actions: [{ text: "Done", invoke: () => { root.finish(note.row); note.dismiss() } },
                                            { text: "In 10 minutes", invoke: () => { root.snooze(note.key); note.dismiss() } }]
            function open() { if (root.pigeon) root.open(note.row); note.dismiss() }
            function dismiss() { root.notes = root.notes.filter(n => n !== note); Notifs.dismissPopup(note); note.destroy(1000) }
        }
    }
}
