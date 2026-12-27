.pragma library
const LONGEST = 240;
// "25", "25 min", "1h", "1h30" → minutes, or 0
function minutes(s) {
    const m = /^(?:(\d{1,2})\s*h(?:ours?)?\s*(\d{1,2})?|(\d{1,3}))\s*(?:m|min|mins|minutes?)?$/i.exec(String(s).trim());
    const n = m ? (m[3] !== undefined ? +m[3] : m[1] * 60 + +(m[2] || 0)) : 0;
    return n <= LONGEST ? n : 0;
}
// "focus 40" in the launcher → 40
function typed(s) { const m = /^(?:focus|timer)\s+(.+)$/i.exec(String(s).trim()); return m ? minutes(m[1]) : 0 }
function clock(sec) {
    const s = Math.max(0, Math.ceil(sec)), p = n => String(n).padStart(2, "0"), h = Math.floor(s / 3600);
    return (h ? h + ":" + p(Math.floor(s / 60) % 60) : String(Math.floor(s / 60))) + ":" + p(s % 60);
}
// what was saved, if it still makes sense
function saved(j, now) {
    if (!j || typeof j !== "object" || !(j.total > 0 && j.total <= (LONGEST + 60) * 60)) return null;
    if (j.paused === true) return j.left > 0 && j.left <= j.total ? { total: j.total, left: j.left, paused: true, end: 0 } : null;
    return typeof j.end === "number" && j.end > now && j.end - now <= j.total * 1000 + 1000 ? { total: j.total, left: (j.end - now) / 1000, paused: false, end: j.end } : null;
}
