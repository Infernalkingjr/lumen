pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// The three widgets that are lists: news and mail from Pigeon, birthdays from the life notes.
// Each gives { icon, title, count, note, button, big, label, rows: [{ title, sub, when, url }] }.
// All of the text was written by other people, so it's cleaned here and only shown as plain text.
Singleton {
    id: w
    function of(wid) { return wid === "news" ? news : wid === "mail" ? mail : birthdays }
    function clean(s) { return String(s ?? "").replace(/[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff]+/g, " ").replace(/\s+/g, " ").trim().slice(0, 200) }
    function ago(date) {
        const t = date instanceof Date ? date : new Date(date), m = Math.floor((clock.date - t) / 60000);
        return isNaN(m) ? "" : m < 1 ? "now" : m < 60 ? m + "m" : m < 1440 ? Math.floor(m / 60) + "h" : m < 7 * 1440 ? Math.floor(m / 1440) + "d" : Qt.formatDate(t, "d MMM");
    }
    function open(wid, row) {
        if (wid === "news" && row) { if (/^https?:\/\//i.test(row.url)) Quickshell.execDetached(["xdg-open", row.url]) }
        else if (wid === "mail" && row && /^[\w-]{1,80}$/.test(row.thread)) pigeon(["mail", row.thread]);
        else if (wid !== "birthdays") pigeon([wid]);
    }
    function pigeon(page) {   // on this page, email or task; in the window that's open already, or a new one
        Quickshell.execDetached(["pigeon", "open"].concat(page));
        const t = Hyprland.toplevels.values.find(t => t.wayland?.appId === "pigeon" || t.lastIpcObject?.class === "pigeon");
        if (t) Hyprland.dispatch("hl.dsp.focus({ window = \"address:0x" + t.address + "\" })");
    }

    // ---------- news ----------
    property var posts: null         // null until there's an answer
    property bool newsFailed: false
    readonly property var news: ({
        icon: "newspaper", title: "News", count: "",
        note: posts === null ? (newsFailed ? "Couldn't get the news" : "Loading") : posts.length ? "" : "You don't follow any feeds yet",
        button: posts !== null && posts.length === 0 ? "Pick some in Pigeon" : "",
        big: "", label: "",
        rows: (posts ?? []).map(p => ({ title: p.title, sub: p.feed, when: ago(p.date), url: p.url }))
    })
    Poll {
        wid: "news"; every: 30; command: ["timeout", "60", "pigeon", "news", "--json"]
        onGot: text => {
            try {
                w.posts = JSON.parse(text).slice(0, 12).map(p => ({ title: w.clean(p.title) || "No title", feed: w.clean(p.feed), date: String(p.date), url: String(p.url ?? "") }));
                w.newsFailed = false;
            } catch (e) { w.newsFailed = true }
        }
        onFailed: w.newsFailed = true
    }

    // ---------- mail: what Pigeon shows in the inbox, and how many it keeps out of it ----------
    property var letters: null       // unread ones: { thread, from, subject, date }
    property int unread: 0
    property int hidden: 0
    property bool mailFailed: false
    readonly property var mail: ({
        icon: "mail", title: "Mail", count: letters === null ? "" : unread ? unread + " unread" : "",
        note: letters === null ? (mailFailed ? "Couldn't reach your mail" : "Loading")
            : (letters.length ? "" : "Nothing new in your inbox") + (hidden ? (letters.length ? "" : ". ") + hidden.toLocaleString(Qt.locale("en_US"), "f", 0) + " unread under tags you hide" : ""),
        button: "", big: letters === null ? "–" : unread > 999 ? "999+" : String(unread), label: "unread",
        rows: (letters ?? []).map(m => ({ title: m.from, sub: Desktop.mailNames ? "" : m.subject, when: ago(m.date), url: "", thread: m.thread }))
    })
    // A login code in a subject isn't shown. Broader than Pigeon's own check, on purpose.
    function subject(s) {
        s = clean(s);
        return /\d/.test(s) && /\bcode\b|passcode|\botp\b|\bpin\b|one[- ]time|single[- ]use|verif|security|log[- ]?in|sign[- ]?(in|up)|authenti|confirm|2fa|two[- ]factor|인증|보안|로그인|확인|코드/i.test(s) ? "Login or security email" : s || "No subject";
    }
    Poll {
        wid: "mail"; every: 5; wanted: Prefs.pieces.includes("x.unread") && !Lumen.islandHidden
        command: ["sh", "-c", "timeout 45 pigeon mail list --json --limit 100 && echo @@@ && timeout 45 pigeon mail tags --json"]
        onGot: text => {
            try {
                const [list, tags] = text.split("\n@@@\n").map(t => JSON.parse(t)), fresh = list.filter(m => m.unread === true);
                w.unread = fresh.length;
                w.hidden = tags.filter(t => t.shown === false).reduce((n, t) => n + (Number(t.unread) || 0), 0);
                w.letters = fresh.slice(0, 8).map(m => ({ thread: String(m.thread ?? ""), from: w.clean((m.people ?? []).join(", ")) || "Unknown", subject: w.subject(m.subject), date: String(m.date) }));
                w.mailFailed = false;
            } catch (e) { w.mailFailed = true }
        }
        onFailed: w.mailFailed = true
    }

    // ---------- birthdays ----------
    property var people: null
    readonly property var birthdays: {
        const day = d => Math.round((new Date(d + "T12:00") - new Date(Qt.formatDate(clock.date, "yyyy-MM-dd") + "T12:00")) / 86400000);
        const rows = (people ?? []).map(p => Object.assign({ left: day(p.date) }, p)).filter(p => p.left >= 0);
        const next = rows[0];
        return {
            icon: "cake", title: "Birthdays", count: "",
            note: people === null ? "Loading" : rows.length ? "" : "None in your life notes yet",
            button: "", big: next ? (next.left === 0 ? "Today" : String(next.left)) : "–", label: next ? (next.left === 0 ? "" : next.left === 1 ? "day" : "days") : "",
            rows: rows.map(p => ({ title: p.name, sub: Qt.formatDate(new Date(p.date + "T12:00"), "d MMMM") + (p.text ? ", " + p.text : ""), url: "",
                                   when: p.left === 0 ? "Today" : p.left === 1 ? "Tomorrow" : p.left + " days" }))
        };
    }
    Poll {
        wid: "birthdays"; every: 60; command: ["timeout", "20", "life", "soon", "366", "--json"]
        onGot: text => {
            try {   // `life soon` also lists plans; only yearly days belong here
                w.people = JSON.parse(text).filter(p => /^(\S+ )?(birthday|anniversary|name day)\b/.test(p.text) && /^\d{4}-\d\d-\d\d$/.test(p.date)).slice(0, 8)
                    .map(p => ({ name: w.clean(p.name), date: p.date, text: w.clean(p.text).replace(/^birthday(, )?/, "") }));
            } catch (e) { w.people = w.people ?? [] }
        }
        onFailed: w.people = w.people ?? []
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
