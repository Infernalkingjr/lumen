.pragma library
// Sums for round3.js. Nothing in here reads or changes anything

const DAY = 86400000;
function day(at) { const d = new Date(at); return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0") }

// ---------- what was open (WinLog.qml) ----------
// [{ a: app, t: title, w: workspace, at: when, s: seconds in front }], oldest first
function cleanLog(l, now, days) {
    return (Array.isArray(l) ? l : []).filter(e => e && typeof e.a === "string" && e.a && typeof e.at === "number" && e.at <= now && now - e.at < days * DAY && typeof e.s === "number" && e.s >= 0)
        .map(e => ({ a: e.a.slice(0, 120), t: typeof e.t === "string" ? e.t.slice(0, 200) : "", w: typeof e.w === "number" ? e.w : 0, at: e.at, s: Math.round(e.s) })).slice(-6000);
}
function cleanOpens(l, now) { return (Array.isArray(l) ? l : []).filter(e => e && typeof e.a === "string" && e.a && typeof e.at === "number" && e.at <= now && now - e.at < 15 * DAY).map(e => ({ a: e.a.slice(0, 120), at: e.at })).slice(-3000) }
// a private window or a password manager is never written down
function hushed(app, title) { return /keepass|bitwarden|1password|proton-?pass|seahorse|enpass|polkit|pinentry/i.test(app) || /private browsing|incognito|inprivate|private window|\(private\)/i.test(title ?? "") }
// the last thing first, each only once
function had(l, words, from, to) {
    const out = [], seen = {}, w = String(words ?? "").toLowerCase().split(/\s+/).filter(x => x);
    for (let i = l.length - 1; i >= 0; i--) {
        const e = l[i], k = e.a + "\n" + e.t; if (e.at < from || e.at >= to || seen[k]) continue;
        if (!w.every(x => (e.t + " " + e.a).toLowerCase().includes(x))) continue;
        seen[k] = true; out.push(e);
    }
    return out;
}
// three apps that were opened within three minutes of each other, on three days or more: [[a, b, c]…], the most usual first
function trios(opens, now) {
    const days = {}, n = {};
    for (const o of opens) if (now - o.at < 14 * DAY) (days[day(o.at)] = days[day(o.at)] || []).push(o);
    for (const d of Object.keys(days)) {
        const l = days[d].sort((a, b) => a.at - b.at), today = {};
        for (let i = 0; i < l.length; i++) {
            const near = [...new Set(l.filter(o => o.at >= l[i].at && o.at - l[i].at < 180000).map(o => o.a))].filter(a => a !== l[i].a).slice(0, 6);
            for (let x = 0; x < near.length; x++) for (let y = x + 1; y < near.length; y++) today[JSON.stringify([l[i].a, near[x], near[y]].sort())] = true;
        }
        for (const k of Object.keys(today)) n[k] = (n[k] || 0) + 1;
    }
    return Object.keys(n).filter(k => n[k] >= 3).sort((a, b) => n[b] - n[a]).map(k => JSON.parse(k));
}
// apps opened at least twelve times on four days of the last fourteen: [{ a, times }]
function often(opens, now) {
    const c = {}; for (const o of opens) if (now - o.at < 14 * DAY) { const e = c[o.a] = c[o.a] || { a: o.a, times: 0, days: {} }; e.times++; e.days[day(o.at)] = true }
    return Object.values(c).filter(e => e.times >= 12 && Object.keys(e.days).length >= 4).sort((a, b) => b.times - a.times).map(e => ({ a: e.a, times: e.times }));
}
// a letter of the app's name whose key is still free: { key, name }
const CODES = { q: 24, w: 25, e: 26, r: 27, t: 28, y: 29, u: 30, i: 31, o: 32, p: 33, a: 38, s: 39, d: 40, f: 41, g: 42, h: 43, j: 44, k: 45, l: 46, z: 52, x: 53, c: 54, v: 55, b: 56, n: 57, m: 58 };
function freeKey(name, taken) {
    for (const c of String(name).toLowerCase()) { if (!CODES[c]) continue; const key = "SUPER + ALT + code:" + CODES[c]; if (!taken(key)) return { key: key, name: "Super + Alt + " + c.toUpperCase() } }
    return null;
}
// "friday", "last friday", "yesterday" → the start of that day, or 0
const NAMES = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"];
function dayOf(words, now) {
    const w = String(words).trim().toLowerCase().replace(/^last /, ""), d = new Date(now), start = n => new Date(d.getFullYear(), d.getMonth(), d.getDate() - n).getTime();
    if (w === "yesterday") return start(1);
    const i = NAMES.findIndex(n => w.length > 2 && n.startsWith(w)); return i < 0 ? 0 : start((d.getDay() - i + 7) % 7 || 7);
}
// the apps of that day that were in front for five minutes or more, and the workspace they were on longest: [{ a, w, s }]
function dayApps(l, start) {
    const c = {}; for (const e of l) if (e.at >= start && e.at < start + DAY) { const x = c[e.a] = c[e.a] || { a: e.a, s: 0, on: {} }; x.s += e.s; x.on[e.w] = (x.on[e.w] || 0) + e.s }
    return Object.values(c).filter(x => x.s >= 300).sort((a, b) => b.s - a.s).slice(0, 8).map(x => ({ a: x.a, s: x.s, w: Number(Object.keys(x.on).filter(k => Number(k) > 0).sort((a, b) => x.on[b] - x.on[a])[0] ?? 0) }));
}
function long(s) { return s < 60 ? "less than a minute" : s < 3600 ? Math.round(s / 60) + " min" : Math.floor(s / 3600) + " h " + Math.floor(s % 3600 / 60) + " min" }
function and(l) { return l.length < 2 ? l.join("") : l.slice(0, -1).join(", ") + " and " + l[l.length - 1] }

// ---------- colours that can be read ----------
function rgb(h) { return [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)) }
function hex(c) { return "#" + c.map(x => Math.max(0, Math.min(255, Math.round(x))).toString(16).padStart(2, "0")).join("") }
function lum(h) { const c = rgb(h).map(v => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }); return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2] }
function contrast(a, b) { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05) }
// the same colour, only as much lighter or darker as it takes on all of these
function readable(c, on, want) {
    const ok = x => on.every(b => contrast(x, b) >= want); if (ok(c)) return c;
    const way = lum(on[0]) < 0.18 ? 255 : 0, from = rgb(c);
    for (let f = 0.04; f <= 1.001; f += 0.04) { const x = hex(from.map(v => v + (way - v) * f)); if (ok(x)) return x }
    return way ? "#ffffff" : "#000000";
}
const NEEDS = [["text", 4.5, "Text"], ["subtext", 4.5, "Small text"], ["muted", 3, "Faint text"], ["accent", 3, "Accent"], ["accent2", 3, "Second accent"], ["red", 3, "Red"], ["green", 3, "Green"], ["yellow", 3, "Yellow"], ["blue", 3, "Blue"], ["magenta", 3, "Magenta"], ["cyan", 3, "Cyan"]];
// a theme → { theme, changes: [{ key, name, was, is, before, after }] }
function fixed(t) {
    const out = Object.assign({}, t), changes = [], good = k => /^#[0-9a-fA-F]{6}$/.test(t[k] ?? ""); if (!good("bg")) return { theme: out, changes: changes };
    const grounds = ["bg", "surface"].filter(good).map(k => t[k]), worst = c => Math.min(...grounds.map(g => contrast(c, g)));
    for (const [k, want, name] of NEEDS) { if (!good(k)) continue; const c = readable(t[k], grounds, want); if (c !== t[k]) { out[k] = c; changes.push({ key: k, name: name, was: t[k], is: c, before: worst(t[k]), after: worst(c) }) } }
    if (good("accent") && good("onAccent") && contrast(out.onAccent, out.accent) < 4.5) {
        const c = contrast("#111111", out.accent) >= contrast("#ffffff", out.accent) ? "#111111" : "#ffffff";
        if (c !== t.onAccent) { changes.push({ key: "onAccent", name: "Text on buttons", was: t.onAccent, is: c, before: contrast(t.onAccent, out.accent), after: contrast(c, out.accent) }); out.onAccent = c }
    }
    return { theme: out, changes: changes };
}

// ---------- the year in music ----------
function year(songs, y) {
    const l = songs.filter(s => new Date(s.at).getFullYear() === y), count = key => { const c = {}; for (const s of l) { const k = key(s); if (k) (c[k] = c[k] || { n: 0, s: s }).n++ } return Object.keys(c).map(k => ({ name: k, n: c[k].n, s: c[k].s })).sort((a, b) => b.n - a.n) };
    const months = Array(12).fill(0), hours = Array(24).fill(0); for (const s of l) { const d = new Date(s.at); months[d.getMonth()]++; hours[d.getHours()]++ }
    return { plays: l.length, songs: count(s => s.t + "\n" + s.a).map(x => ({ t: x.s.t, a: x.s.a, n: x.n })), artists: count(s => s.a).map(x => ({ a: x.name, n: x.n })), months: months, hour: l.length ? hours.indexOf(Math.max(...hours)) : -1 };
}

// ---------- people to keep in touch with ----------
// "Grandma 7, Alex 30" → [{ who, days }]
function people(s) { return String(s ?? "").split(",").map(x => { const m = /^\s*(.+?)\s+(\d{1,3})\s*$/.exec(x); return m && +m[2] > 0 ? { who: m[1].slice(0, 40), days: +m[2] } : null }).filter(x => x).slice(0, 12) }

// ---------- a game's window ----------
function isGame(app, cats) { return /^steam_app_|minecraft|gamescope|^net\.lutris|heroic|retroarch|\.exe$/i.test(app ?? "") || (cats ?? []).includes("Game") }
// [appName…] → "Discord 3, Mail 1"
function summary(apps) { const c = {}; for (const a of apps) c[a || "Something"] = (c[a || "Something"] || 0) + 1; return Object.keys(c).sort((a, b) => c[b] - c[a]).map(a => c[a] > 1 ? a + " " + c[a] : a).join(", ") }
function short(n) { return n >= 1e6 ? (n / 1e6).toFixed(1).replace(/\.0$/, "") + "M" : n >= 1e4 ? Math.round(n / 1e3) + "k" : n >= 1e3 ? (n / 1e3).toFixed(1).replace(/\.0$/, "") + "k" : String(n) }
function money(n, cur) { const s = { usd: "$", eur: "€", gbp: "£", krw: "₩" }[cur] ?? ""; return s + (n >= 1000 ? Math.round(n).toString().replace(/\B(?=(\d{3})+$)/g, ",") : n >= 1 ? n.toFixed(2) : n.toPrecision(3)) }
