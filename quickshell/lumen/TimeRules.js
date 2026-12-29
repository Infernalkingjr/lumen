.pragma library
// Counting: how long each app was used on a day, songs that were played, and a line and a mood for each day. All kept here only.
const KEEP = 60, SONGS = 5000, DAY = /^\d{4}-\d\d-\d\d$/;
function pad(n) { return String(n).padStart(2, "0") }
function day(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }
function date(s) { const p = s.split("-"); return new Date(+p[0], p[1] - 1, +p[2], 12) }
function back(d, n) { const x = new Date(d.getFullYear(), d.getMonth(), d.getDate() - n, 12); return x }
// the seven days that end with this one
function week(now) { return [6, 5, 4, 3, 2, 1, 0].map(n => day(back(now, n))) }
function long(s) { const m = Math.round(s / 60); return m < 60 ? m + " min" : Math.floor(m / 60) + " h" + (m % 60 ? " " + m % 60 + " min" : "") }
function total(d) { return Object.values(d || {}).reduce((a, b) => a + b, 0) }
function top(d) { return Object.keys(d || {}).sort((a, b) => d[b] - d[a]).map(id => ({ id: id, seconds: d[id] })) }
function own(o, k) { return Object.prototype.hasOwnProperty.call(o, k) }
function cleanTimes(j) {
    const out = { days: {}, limits: {} };
    const ok = id => id.length > 0 && id.length <= 120 && id !== "__proto__";
    for (const d of Object.keys(j?.days ?? {}).filter(k => DAY.test(k)).sort().slice(-KEEP)) {
        const to = {}; for (const id of Object.keys(j.days[d] ?? {})) if (ok(id) && j.days[d][id] > 0 && j.days[d][id] <= 90000) to[id] = Math.round(j.days[d][id]);
        out.days[d] = to;
    }
    for (const id of Object.keys(j?.limits ?? {})) if (ok(id) && j.limits[id] >= 5 && j.limits[id] <= 1440) out.limits[id] = Math.round(j.limits[id]);
    return out;
}
function add(all, d, id, seconds) {
    if (!id || id.length > 120 || id === "__proto__") return all;
    const days = Object.assign({}, all.days); days[d] = Object.assign({}, days[d]); days[d][id] = (own(days[d], id) ? days[d][id] : 0) + seconds;
    for (const old of Object.keys(days).sort().slice(0, -KEEP)) delete days[old];
    return { days: days, limits: all.limits };
}
const LIMITS = [0, 15, 30, 45, 60, 90, 120, 180, 240];
function limitName(m) { return !m ? "No limit" : m < 60 ? m + " min" : m / 60 + " h" }

// ---------- songs ----------
function cleanSongs(l) { return (Array.isArray(l) ? l : []).filter(s => s && typeof s.t === "string" && s.t && typeof s.a === "string" && s.at > 0).map(s => ({ t: s.t.slice(0, 200), a: s.a.slice(0, 200), at: Math.round(s.at) })).slice(-SONGS) }
// the songs of a month, most played first. month is "2026-12"
function topSongs(list, month) {
    const n = {};
    for (const s of list) if (day(new Date(s.at)).startsWith(month)) { const k = s.t + "\n" + s.a; n[k] = n[k] || { t: s.t, a: s.a, times: 0, last: 0 }; n[k].times++; n[k].last = Math.max(n[k].last, s.at) }
    return Object.values(n).sort((a, b) => b.times - a.times || b.last - a.last);
}
function topArtists(list, month) {
    const n = Object.create(null);
    for (const s of list) if (s.a && day(new Date(s.at)).startsWith(month)) n[s.a] = (n[s.a] || 0) + 1;
    return Object.keys(n).sort((a, b) => n[b] - n[a]).map(a => ({ a: a, times: n[a] }));
}

// ---------- a line a day ----------
const MOODS = 5;            // 1 is bad, 5 is great
function cleanDays(j) {
    const out = {};
    for (const d of Object.keys(j ?? {}).filter(k => DAY.test(k))) { const e = {}; if (j[d]?.mood >= 1 && j[d].mood <= MOODS) e.mood = Math.round(j[d].mood); if (typeof j[d]?.line === "string" && j[d].line.trim()) e.line = j[d].line.replace(/[\x00-\x1f]/g, " ").slice(0, 300); if (Object.keys(e).length) out[d] = e }
    return out;
}

// is an hour between two others, also over midnight
function between(now, from, to) { return from === to ? false : from < to ? now >= from && now < to : now >= from || now < to }
