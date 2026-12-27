.pragma library
// What a saved layout may hold, and how it fits another screen. Only places, looks and on/off:
// never tasks, mail, the photo's path, the shortcuts or the weather's town.
const LOOKS = ["card", "bare", "glass", "tile", "board"], MOST = 50, LONGEST = 40;

function clean(s) { return typeof s === "string" ? s.replace(/[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff\s]+/g, " ").trim() : "" }
// a name that can be used, or an error that says why not
function name(s) {
    s = clean(s);
    if (!s) throw new Error("a layout needs a name");
    if (Array.from(s).length > LONGEST) throw new Error("a name is " + LONGEST + " letters at most");
    return s;
}
function find(list, n) { n = clean(n).toLowerCase(); return list.findIndex(l => l.name.toLowerCase() === n) }
function free(list, n) { let i = 1, s = n; while (find(list, s) >= 0) s = n + " " + ++i; return s }

const num = v => typeof v === "number" && isFinite(v) && Math.abs(v) < 100000;
const pair = v => Array.isArray(v) && v.length === 2 && v.every(n => num(n) && n > 0);
function widgets(o) {
    const out = {};
    for (const id of Object.keys(o && typeof o === "object" && !Array.isArray(o) ? o : {}).slice(0, 200)) {
        const w = o[id];
        if (!/^(app:)?[a-z0-9][a-z0-9._-]{0,47}$/.test(id) || !w || typeof w !== "object") continue;
        const c = { on: w.on === true };
        if (LOOKS.includes(w.look)) c.look = w.look;
        if (num(w.x) && num(w.y)) { c.x = w.x; c.y = w.y }
        if (pair(w.size)) c.size = w.size;                                       // how big it was, for the sketch and other screens
        if (Array.isArray(w.at) && w.at.length === 2 && w.at.every(num)) c.at = w.at;   // where it was, if it never was dragged
        out[id] = c;
    }
    return out;
}
function layout(o) {
    const l = { name: name(o.name), saved: clean(o.saved).slice(0, 30), widgets: widgets(o.widgets) };
    if (pair(o.screen)) l.screen = o.screen;
    if (typeof o.mailNames === "boolean") l.mailNames = o.mailNames;
    if (o.kept === true) l.kept = true;                                          // Lumen made it itself, before switching
    return l;
}
// the file: throws when it isn't one, leaves out single layouts that make no sense
function read(text) {
    const j = JSON.parse(text);
    if (!j || !Array.isArray(j.layouts)) throw new Error("no layouts in it");
    const out = [];
    for (const o of j.layouts) {
        let l;
        try { l = layout(o) } catch (e) { continue }
        if (find(out, l.name) >= 0) l.name = free(out, l.name);
        if (out.length < MOST) out.push(l);
    }
    return out;
}

// the same corner or edge on a screen of another size, and always on it
function fit(l, screen) {
    const out = {}, was = l.screen;
    for (const id in l.widgets) {
        const w = l.widgets[id], c = { on: w.on };
        if (w.look) c.look = w.look;
        if (w.x !== undefined) {
            c.x = w.x; c.y = w.y;
            if (was && (was[0] !== screen[0] || was[1] !== screen[1])) {
                const s = w.size ?? [320, 160];
                const move = (v, low, from, to) => Math.round(from <= low ? low : low + (Math.min(Math.max(v, low), from) - low) * (Math.max(to, low) - low) / (from - low));
                c.x = move(w.x, 8, was[0] - s[0] - 8, screen[0] - s[0] - 8);
                c.y = move(w.y, 44, was[1] - s[1] - 8, screen[1] - s[1] - 8);
            }
        }
        out[id] = c;
    }
    return out;
}
// do these two put the same things in the same places?
function same(a, b, ids) {
    return ids.every(id => {
        const p = a[id] ?? { on: false }, q = b[id] ?? { on: false };
        return p.on === q.on && (!p.on || ((p.look ?? "") === (q.look ?? "") && p.x === q.x && p.y === q.y));
    });
}
