.pragma library
// Checks everything apps send to Lumen. Whatever comes in, only plain, short,
// known fields come out; anything else throws an Error with a readable reason.

const MAX_JSON = 16384;
const TONES = ["accent", "accent2", "red", "green", "yellow", "blue", "magenta", "cyan", "text"];

// ("constructor" would look registered: every JS object has one)
function validId(s) { return typeof s === "string" && s !== "constructor" && /^[a-z0-9][a-z0-9._-]{0,47}$/.test(s) }

// Plain text: no control or direction-changing characters, cut to length.
function str(v, max, lines) {
    if (typeof v === "number" && isFinite(v)) v = String(v);
    if (typeof v !== "string") return "";
    v = v.slice(0, max * 4).replace(lines ? /[\u0000-\u0009\u000b-\u001f\u007f-\u009f\u061c\u200b\u200e\u200f\u202a-\u202e\u2060-\u2069\ufeff]/g
                                          : /[\u0000-\u001f\u007f-\u009f\u061c\u200b\u200e\u200f\u2028-\u202e\u2060-\u2069\ufeff]/g, " ").trim();
    const c = Array.from(v);
    return c.length > max ? c.slice(0, max - 1).join("") + "…" : v;
}
function icon(v, def) { return typeof v === "string" && /^[a-z0-9_]{1,40}$/.test(v) ? v : (def || "") }
function tone(v) { return TONES.indexOf(v) >= 0 ? v : "accent" }
function num(v, lo, hi, def) { return typeof v === "number" && isFinite(v) ? Math.max(lo, Math.min(hi, v)) : def }
// Normal notifications may use a little markup. Everything else stays text, above all
// <img>, which would make the shell fetch a web address chosen by the sender.
function markup(s) { return String(s).replace(/<(?!\/?(?:b|i|u|a|br)(?:\s[^<>]*|\/)?>)/gi, "&lt;") }
// Pictures: local files only, never a web address.
function image(v) {
    if (typeof v !== "string" || v.length > 512 || v[0] !== "/") return "";
    if (/\/\.\.?(\/|$)|^\/(dev|proc|sys)\/|[\u0000-\u001f]/.test(v) || !/\.(png|jpe?g|webp|svg)$/i.test(v)) return "";
    return "file://" + v.split("/").map(encodeURIComponent).join("/");
}
function buttons(v) {
    if (!Array.isArray(v)) return [];
    const out = [];
    for (const b of v.slice(0, 8)) {
        if (!b || typeof b !== "object" || !validId(b.id)) continue;
        const label = str(b.label, 24);
        if ((label || icon(b.icon)) && !out.some(o => o.id === b.id)) out.push({ id: b.id, label: label, icon: icon(b.icon) });
        if (out.length === 3) break;
    }
    return out;
}

function parse(json) {
    if (typeof json !== "string" || json.length > MAX_JSON) throw new Error("too big, the limit is 16 KB");
    let j;
    try { j = JSON.parse(json) } catch (e) { throw new Error("not valid JSON") }
    if (!j || typeof j !== "object" || Array.isArray(j)) throw new Error("expected a JSON object");
    return j;
}

function activity(json) {
    const j = parse(json);
    const a = {
        title: str(j.title, 60), text: str(j.text, 160), icon: icon(j.icon), image: image(j.image), tone: tone(j.tone),
        progress: j.progress < 0 ? -1 : num(j.progress, 0, 1, -1),              // -1 = none
        until: num(j.until, 0, 4102444800, 0),            // unix time to count down to
        seconds: num(j.seconds, 5, 86400, 900),           // gone after this long without an update
        actions: buttons(j.actions)
    };
    if (!a.title) throw new Error("title is missing");
    return a;
}

function widget(json) {
    const j = parse(json);
    const w = {
        title: str(j.title, 40), value: str(j.value, 24), text: str(j.text, 400, true), icon: icon(j.icon), image: image(j.image),
        tone: tone(j.tone), progress: j.progress < 0 ? -1 : num(j.progress, 0, 1, -1), rows: [], actions: buttons(j.actions)
    };
    if (Array.isArray(j.rows))
        for (const r of j.rows.slice(0, 8))
            if (r && typeof r === "object") {
                const row = { icon: icon(r.icon), text: str(r.text, 80), value: str(r.value, 24), tone: tone(r.tone) };
                if (row.text || row.value) w.rows.push(row);
            }
    if (!w.title && !w.value && !w.text && !w.rows.length) throw new Error("nothing to show: give it a title, value, text or rows");
    return w;
}

function notification(json) {
    const j = parse(json);
    const n = {
        id: validId(j.id) ? j.id : "", title: str(j.title, 80), text: str(j.text, 400, true), icon: icon(j.icon), image: image(j.image),
        urgent: j.urgent === true, seconds: num(j.seconds, 2, 30, 6), actions: buttons(j.actions)
    };
    if (!n.title) throw new Error("title is missing");
    return n;
}

// A command in a manifest is a list of words. It is never handed to a shell.
function command(v, home) {
    if (!Array.isArray(v) || !v.length || v.length > 16) return null;
    if (!v.every(s => typeof s === "string" && s.length <= 512 && !/\u0000/.test(s)) || !v[0]) return null;
    return [v[0].replace(/^~\//, home + "/")].concat(v.slice(1));
}

function manifest(json, id, home) {
    const j = parse(json);
    if (!validId(id)) throw new Error("bad file name");
    if (j.id !== undefined && j.id !== id) throw new Error("id doesn't match the file name");
    const m = { id: id, name: str(j.name, 40), about: str(j.about, 100), icon: icon(j.icon, "extension"), open: command(j.open, home), actions: {} };
    if (!m.name) throw new Error("name is missing");
    if (j.actions && typeof j.actions === "object" && !Array.isArray(j.actions))
        for (const k of Object.keys(j.actions).slice(0, 24)) {
            const c = command(j.actions[k], home);
            if (validId(k) && c) m.actions[k] = c;
        }
    return m;
}
