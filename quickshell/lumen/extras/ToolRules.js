.pragma library
// Small sums for tools2.js

// "Copying 3 of 10" and "Copying 4 of 10" are the same thing
function bare(s) { return String(s ?? "").replace(/[\d.,:%/]+/g, "#").trim() }
function list(s) { return String(s ?? "").split(",").map(x => x.trim().toLowerCase()).filter(x => x) }
// Talk in a group that isn't about you: then it needn't pop up. apps and names as "One, Two"
function chatter(app, title, body, apps, names, all) {
    const a = String(app ?? "").toLowerCase(), me = list(names); body = String(body ?? "").replace(/<[^>]*>/g, "");
    if (!me.length || !list(apps).some(x => a.includes(x))) return false;
    // Discord writes "Name (#room, Group)", others put the group in the title and "Name: words" under it
    if (!/\(.*\)\s*$|(^|\s)#\S/.test(title ?? "") && !/^[^:\n]{1,40}: /.test(body)) return false;
    const low = " " + body.replace(/^[^:\n]{1,40}: /, "").toLowerCase() + " ";
    if (all && /@(everyone|here|all)\b/.test(low)) return false;
    return !me.some(n => { const i = low.indexOf(n); if (i < 0) return false; let at = i; while (at >= 0) { if (!/[\w]/.test(low[at - 1]) && !/[\w]/.test(low[at + n.length])) return true; at = low.indexOf(n, at + 1) } return false });
}
function clock(s) { const m = /^\s*(\d{1,2})[:.](\d\d)\s*$/.exec(s ?? ""); return m && +m[1] < 24 && +m[2] < 60 ? +m[1] * 60 + +m[2] : -1 }
const DAYS = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"];
// "mon-fri" or "mon, wed": is it one of them? date.getDay() starts at Sunday
function onDay(s, day) {
    const d = (day + 6) % 7, l = list(s); if (!l.length) return true;
    return l.some(x => { const p = x.split("-").map(w => DAYS.indexOf(w.trim().slice(0, 3))); return p.length === 2 ? p[0] >= 0 && p[1] >= 0 && (p[0] <= p[1] ? d >= p[0] && d <= p[1] : d >= p[0] || d <= p[1]) : p[0] === d });
}
function size(n) { return n >= 1e9 ? (n / 1e9).toFixed(1) + " GB" : n >= 1e6 ? (n / 1e6).toFixed(n < 1e7 ? 1 : 0) + " MB" : n >= 1e3 ? Math.round(n / 1e3) + " kB" : n + " B" }
// how long ago, in days that a person counts
function ago(at, now) {
    const a = new Date(at), b = new Date(now), d = Math.round((new Date(b.getFullYear(), b.getMonth(), b.getDate()) - new Date(a.getFullYear(), a.getMonth(), a.getDate())) / 86400000);
    return d <= 0 ? "today" : d === 1 ? "yesterday" : d < 14 ? d + " days ago" : d < 60 ? Math.round(d / 7) + " weeks ago" : Math.round(d / 30) + " months ago";
}
// what to take along: the day's forecast from Pigeon's weather → a few words, or "" when it's nothing special
function leaving(d) {
    if (!d) return ""; const out = [];
    if (/thunder/.test(d.sky)) out.push("Thunderstorms"); else if (/snow/.test(d.sky)) out.push("Snow"); else if (/freezing/.test(d.sky)) out.push("Freezing rain"); else if (/rain|drizzle|shower/.test(d.sky) || d.rain_chance >= 50) out.push("Rain" + (d.rain_chance > 0 ? ", " + Math.round(d.rain_chance) + "%" : "")); else if (/fog/.test(d.sky)) out.push("Fog");
    if (typeof d.low === "number" && d.low <= 0) out.push("Down to " + Math.round(d.low) + "°"); else if (typeof d.high === "number" && d.high >= 32) out.push("Up to " + Math.round(d.high) + "°");
    return out.join(". ");
}

// ---------- letters drawn with the mouse ----------
// Each as the corners of how it's written, in a box of 0 to 1. More than one way where people differ
const LETTERS = {
    C: [[[1, .15], [.6, 0], [.2, .15], [0, .5], [.2, .85], [.6, 1], [1, .85]]], L: [[[0, 0], [0, 1], [.7, 1]]], M: [[[0, 1], [.15, 0], [.5, .7], [.85, 0], [1, 1]], [[0, 1], [0, 0], [.5, .6], [1, 0], [1, 1]]], N: [[[0, 1], [0, 0], [1, 1], [1, 0]]],
    O: [[[.5, 0], [.15, .15], [0, .5], [.15, .85], [.5, 1], [.85, .85], [1, .5], [.85, .15], [.5, 0]], [[.5, 0], [.85, .15], [1, .5], [.85, .85], [.5, 1], [.15, .85], [0, .5], [.15, .15], [.5, 0]]], S: [[[.95, .12], [.5, 0], [.1, .2], [.3, .45], [.7, .55], [.9, .8], [.5, 1], [.05, .88]]],
    V: [[[0, 0], [.5, 1], [1, 0]]], W: [[[0, 0], [.25, 1], [.5, .3], [.75, 1], [1, 0]]], Z: [[[0, 0], [1, 0], [0, 1], [1, 1]]]
};
function even(p, n) {        // n points, the same way apart
    let len = 0; for (let i = 1; i < p.length; i++) len += Math.hypot(p[i][0] - p[i - 1][0], p[i][1] - p[i - 1][1]);
    const step = len / (n - 1), out = [p[0]]; let d = 0, a = p[0];
    for (let i = 1; i < p.length; i++) { let s = Math.hypot(p[i][0] - a[0], p[i][1] - a[1]); while (d + s >= step && s > 0 && out.length < n) { const t = (step - d) / s; a = [a[0] + t * (p[i][0] - a[0]), a[1] + t * (p[i][1] - a[1])]; out.push(a); d = 0; s = Math.hypot(p[i][0] - a[0], p[i][1] - a[1]) } d += s; a = p[i] }
    while (out.length < n) out.push(p[p.length - 1]);
    return out;
}
function boxed(p) {
    const x = p.map(q => q[0]), y = p.map(q => q[1]), l = Math.min(...x), t = Math.min(...y), w = Math.max(...x) - l, h = Math.max(...y) - t, big = Math.max(w, h) || 1;
    // a letter may be narrow or wide, but a straight line isn't one
    return p.map(q => [(q[0] - l) / Math.max(w, big * .35), (q[1] - t) / Math.max(h, big * .35)]);
}
// [[x, y]…] → a letter, or "" when it looks like none or like two
function letter(points) {
    if (points.length < 6) return "";
    const p = boxed(even(points, 48)), all = [];
    for (const k in LETTERS) all.push({ k, d: Math.min(...LETTERS[k].map(l => { const t = boxed(even(l, 48)); return t.reduce((s, q, i) => s + Math.hypot(q[0] - p[i][0], q[1] - p[i][1]), 0) / 48 })) });
    all.sort((a, b) => a.d - b.d); return all[0].d < 0.24 && all[1].d - all[0].d > 0.02 ? all[0].k : "";
}
