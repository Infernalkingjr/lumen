.pragma library
.import "PrefRules.js" as Prefs
.import "LayoutRules.js" as Layout
// What a scene may hold: the look, the widgets and which apps are open where. Never a window's title or
// what's in it, and nothing a widget shows. Used for our own file and for scenes from friends alike.
const MOST = 30, APPS = 24;
const PREFS = Prefs.LOOK.concat(["textSize", "opacity", "dock", "dockHide", "dockSize", "dockPins"]);
const PARTS = ["look", "widgets", "apps"];

function name(s) {
    s = Layout.clean(s);
    if (!s) throw new Error("a scene needs a name");
    if (Array.from(s).length > Layout.LONGEST) throw new Error("a name is " + Layout.LONGEST + " letters at most");
    return s;
}
const word = v => typeof v === "string" && /^[A-Za-z0-9_][\w.+ -]{0,99}$/.test(v);
const part = v => typeof v === "number" && isFinite(v) && v >= -1 && v <= 2;
function prefs(j) { const c = Prefs.clean(j), out = {}; for (const k of PREFS) if (k in c) out[k] = c[k]; return out }
function apps(l) {
    return (Array.isArray(l) ? l : []).filter(a => a && word(a.app) && Number.isInteger(a.ws) && a.ws >= 1 && a.ws <= 99).slice(0, APPS).map(a => {
        const c = { app: a.app, ws: a.ws };
        if (Array.isArray(a.box) && a.box.length === 4 && a.box.every(part) && a.box[2] > 0.02 && a.box[3] > 0.02) c.box = a.box;   // floating, in parts of the screen
        if (a.full === true) c.full = true;
        return c;
    });
}
function scene(o) {
    const s = { name: name(o.name), saved: Layout.clean(o.saved).slice(0, 30) };
    if (typeof o.theme === "string" && /^[a-z0-9-]{1,48}$/.test(o.theme)) s.theme = o.theme;
    if (typeof o.wallpaper === "string" && /^\/[^\x00-\x1f]{1,1000}$/.test(o.wallpaper)) s.wallpaper = o.wallpaper;
    if (["lumen", "system"].includes(o.cursor) || word(o.cursor)) s.cursor = o.cursor;
    if (["simple", "clock"].includes(o.lock)) s.lock = o.lock;
    if (o.prefs && typeof o.prefs === "object") s.prefs = prefs(o.prefs);
    if (o.colours && typeof o.colours === "object") {     // for the sketch: they may not be the theme's any more
        const c = {}; for (const k of ["bg", "surface", "accent", "text"]) if (/^#[0-9a-fA-F]{6}$/.test(o.colours[k])) c[k] = o.colours[k];
        s.colours = c;
    }
    if (o.layout && typeof o.layout === "object") { s.layout = Layout.layout(Object.assign({}, o.layout, { name: "x", kept: false })); s.widgetsOn = o.widgetsOn !== false }
    s.apps = apps(o.apps);
    if (Number.isInteger(o.focus) && o.focus >= 1 && o.focus <= 99) s.focus = o.focus;
    if (typeof o.dnd === "boolean") s.dnd = o.dnd;
    s.others = o.others === "stay" ? "stay" : "hide";
    s.off = PARTS.filter(p => Array.isArray(o.off) && o.off.includes(p));
    return s;
}
function read(text) {
    const j = JSON.parse(text);
    if (!j || !Array.isArray(j.scenes)) throw new Error("no scenes in it");
    const out = [];
    for (const o of j.scenes) {
        let s;
        try { s = scene(o) } catch (e) { continue }
        if (Layout.find(out, s.name) >= 0) s.name = Layout.free(out, s.name);
        if (out.length < MOST) out.push(s);
    }
    return out;
}
// the desktop someone had before a scene that comes with Lumen
function mine(text) { try { const m = JSON.parse(text).mine; return m ? scene(Object.assign({}, m, { apps: [], off: [] })) : null } catch (e) { return null } }
const has = (s, p) => !s.off.includes(p) && (p === "look" ? s.theme !== undefined : p === "widgets" ? s.layout !== undefined : s.apps.length > 0);

// ---------- windows ----------
// clients: hyprctl's list. monitors: by id. What's open, app by app, left to right
function open(clients, monitors) {
    return clients.filter(c => c.mapped !== false && c.workspace && c.workspace.id > 0 && word(c.class)).sort((a, b) => a.workspace.id - b.workspace.id || a.at[0] - b.at[0] || a.at[1] - b.at[1]).slice(0, APPS).map(c => {
        const a = { app: c.class, ws: c.workspace.id }, m = monitors[c.monitor];
        if (c.fullscreen > 0) a.full = true;
        if (c.floating && m) {
            const w = m.width / m.scale, h = m.height / m.scale, r = n => Math.round(n * 10000) / 10000;
            a.box = [r((c.at[0] - m.x) / w), r((c.at[1] - m.y) / h), r(c.size[0] / w), r(c.size[1] / h)];
        }
        return a;
    });
}
// Which windows go where, which apps have to be started, and which windows are left over.
// A window that's in the right place already is taken first, so nothing moves that doesn't have to.
function plan(scene, clients, hidden) {
    const free = clients.filter(c => c.mapped !== false && c.workspace && (c.workspace.id > 0 || c.workspace.name === hidden));
    const move = [], start = [], left = [];
    for (const a of scene.apps) {
        const same = free.filter(c => c.class === a.app), c = same.find(c => c.workspace.id === a.ws) ?? same.find(c => c.workspace.id > 0) ?? same[0];
        if (!c) { left.push(a); start.push(a); continue }
        free.splice(free.indexOf(c), 1);
        move.push({ window: c, to: a });
    }
    return { move: move, start: start, others: free.filter(c => c.workspace.id > 0) };
}
