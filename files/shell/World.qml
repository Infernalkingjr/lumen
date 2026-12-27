import QtQuick
import Quickshell
import Quickshell.Io
import "Flight.js" as Flight

// The map. A folder's inside is drawn in the folder, so there's no limit to how deep it goes. Positions are always
// worked out from the folder you're in (`anchor`) and not from the top: numbers would run out of digits down there.
Item {
    id: world
    focus: true
    clip: true

    readonly property real shape: 1.6        // every folder and file is this much wider than it's high
    property var root: null
    property var anchor: null                // the smallest folder that fills the window
    property real ax: 0                      // where it is now
    property real ay: 0
    property real aw: 0
    property var sel: null
    property bool hidden: false
    property bool ready: false
    property int files: 0
    property string status: "Looking around"
    property var trail: []                   // the way here, for going back
    readonly property bool flying: flight !== null
    property var flight: null
    property bool dirty: true
    property var by: ({})                    // path → folder
    property int stamp: 0
    property var live: []
    property int shownCount: 0
    property real worst: 0
    signal found(string text, var hits)

    // ---------- what the AI found, and where it's looking ----------
    property var marks: null                 // path → true
    property var markLit: ({})               // and every folder on the way there
    property string spark: ""                // the path it's reading now
    function say(text) { status = text; note.restart() }
    function mark(paths) {
        if (!paths.length) { if (marks) { marks = null; dirty = true } return }
        const m = {}, l = {};
        for (const p of paths) { m[p] = true; for (let d = p; d.length >= root.path.length; d = d.slice(0, d.lastIndexOf("/"))) { l[d] = 1; if (d === root.path || !d) break } }
        if (ago >= 0) day(-1);
        marks = m; markLit = l; dirty = true;
        // one: go to it. More: to the smallest folder they're all in
        let top = paths[0].split("/"); for (const p of paths) { const q = p.split("/"); let i = 0; while (i < top.length && i < q.length && top[i] === q[i]) i++; top = top.slice(0, i) }
        const t = top.join("/"); if (t.length <= root.path.length) go(root); else goPath(t.slice(0, t.lastIndexOf("/")) || "/", t.slice(t.lastIndexOf("/") + 1));
    }
    function found_(n) { for (; n; n = n.parent) if (marks[n.path]) return true; return false }
    function glow() {   // on the thing itself, or on the smallest folder around it that can be seen
        if (!spark || !root || spark.indexOf(root.path) !== 0) { light.on = false; return }
        let n = root, best = root; for (const p of spark.slice(root.path.length).split("/").filter(Boolean)) { n = n.names?.[p]; if (!n) break; if (n.seen === stamp && n.w > 8) best = n }
        light.on = true; light.x = Math.max(20, Math.min(width - 20, best.x + best.w / 2)); light.y = Math.max(20, Math.min(height - 20, best.y + best.w / shape / 2));
    }
    onSparkChanged: glow()

    // ---------- one day ----------
    property int ago: -1                     // the day that's lit, 0 is today, -1 is no day
    property var lit: ({})                   // folder → how many files from that day are in it
    property var bars: []
    property var busy: []
    property real from: 0                    // that day's midnights
    property real until: 0
    function day(d) {
        if (d === ago) return;
        ago = d; busy = [];
        if (d < 0) lit = {};
        else { const a = new Date(); a.setHours(0, 0, 0, 0); a.setDate(a.getDate() - d); from = a / 1000; a.setDate(a.getDate() + 1); until = a / 1000; ask({ q: "day", ago: d }) }
        dirty = true;
    }

    // ---------- the reader ----------
    function ask(j) { reader.write(JSON.stringify(j) + "\n") }
    Process {
        id: reader
        running: true; stdinEnabled: true
        command: [Quickshell.env("MAP_READER")].concat(Quickshell.env("MAP_ROOT") ? [Quickshell.env("MAP_ROOT")] : [])
        stdout: SplitParser { onRead: line => { const t = Date.now(); try { world.heard(JSON.parse(line)); world.heardMs += Date.now() - t } catch (e) { console.warn("map:", e, line.slice(0, 200)) } } }
        onExited: code => { world.status = "The part that reads your folders stopped. Close this window and open it again" }
    }
    signal raw(var j)
    function heard(j) {
        raw(j);
        if (j.r === "root") {
            root = make(j.dir.split("/").pop() || "/", "d", null); root.path = j.dir; root.hue = Look.subtext; root.name = "Home"; by[j.dir] = root;
            if (j.dir !== Quickshell.env("HOME")) root.name = j.dir.split("/").pop() || "/";
            anchor = root; home(); need(root);
        } else if (j.r === "ready") { files = j.files; root.count = j.files + j.folders - 1; dirty = true }
        else if (j.r === "list") listed(j);
        else if (j.r === "thumb") { const n = waiting[j.path]; delete waiting[j.path]; if (n) { n.thumb = j.src || "-"; if (n.item) n.item.thumb = j.src } }
        else if (j.r === "text") { const n = waiting[j.path]; delete waiting[j.path]; if (n) { n.words = j.text || "-"; if (n.item) n.item.words = j.text } }
        else if (j.r === "find") found(j.s, j.hits);
        else if (j.r === "days") bars = j.bars;
        else if (j.r === "day" && j.ago === ago) { lit = j.lit; busy = j.top; dirty = true }
    }
    property var waiting: ({})

    function make(name, kind, parent) {
        return { name: name, kind: kind, parent: parent, path: parent ? (parent.path === "/" ? "/" : parent.path + "/") + name : name, depth: parent ? parent.depth + 1 : 0, hue: parent ? parent.hue : "",
                 gx: 0, gy: 0, span: 1, mt: 0, size: 0, count: -1, kids: null, names: null, n: 1, more: 0, error: "", asked: false, full: false, item: null, seen: 0, x: 0, y: 0, w: 0, age: 1, thumb: "", words: "", fresh: 0 };
    }
    function need(node, must, full) {   // from far away only the first few hundred
        if (node.asked && !must && (!full || node.full)) return;
        node.asked = true; node.full = node.full || !!full || !!must;
        ask({ q: "list", dir: node.path, hidden: hidden, must: must || null, full: node.full });
    }
    // Everything kept here is gone through by QML's garbage collector, and that stops the picture. So what's far
    // behind is forgotten (it's read again on the way back) and the collecting is done while nothing moves.
    property int kept: 0
    function tidy() {
        const keep = new Set();
        for (const n of [anchor, sel, focusNode, clip_.node, ...trail.slice(-8), ...live]) for (let m = n; m && !keep.has(m); m = m.parent) keep.add(m);
        const all = Object.values(by).filter(f => f.kids), count = () => all.reduce((s, f) => s + (f.kids ? f.kids.length : 0), 0);
        kept = count();
        if (kept > 6000) {
            const drop = f => { for (const k of f.kids) if (k.kind === "d") { if (k.kids) drop(k); delete by[k.path] } f.kids = null; f.names = null; f.asked = false; f.full = false };
            for (const f of all.sort((a, b) => a.seen - b.seen)) { if (kept < 4000) break; if (f.kids && !keep.has(f)) { kept -= f.kids.length; drop(f) } }
            kept = count();
        }
        gc();
    }
    function hash(s) { let h = 7; for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 1000003; return h }
    function listed(j) {
        const f = by[j.dir];
        if (!f) return;
        const eye = flight || !anchor ? null : here(), held = anchor, was = eye && eye !== anchor ? placeIn(anchor, eye) : null;   // things may move, what you look at stays
        const old = f.names || {}, names = {}, now = Date.now() / 1000, fresh = new Set(j.new || []);
        f.kids = j.items.map(i => {
            const n = old[i[0]] && old[i[0]].kind === i[1] ? old[i[0]] : make(i[0], i[1], f);
            n.gx = i[2]; n.gy = i[3]; n.span = i[4];
            if (n.mt !== i[5]) { n.mt = i[5]; if (n.thumb || n.words) { n.thumb = ""; n.words = ""; if (n.item) { n.item.thumb = ""; n.item.words = "" } } }
            n.size = i[6]; if (i[7] >= 0 || !n.kids) n.count = i[7];
            n.age = Math.exp(-Math.max(0, now - n.mt) / 86400 / 45);
            if (fresh.has(n.name)) n.fresh = Date.now();
            if (f === root) n.hue = Look.hues[hash(n.name) % Look.hues.length];
            if (n.kind === "d") by[n.path] = n;
            names[n.name] = n;
            return n;
        });
        f.names = names; f.n = j.n; f.more = j.more; f.error = j.error || "";
        if (f.count < 0 || f.error) f.count = f.kids.length;
        // where you were is gone: stay in the folder it was in
        for (let a = anchor; a && a.parent; a = a.parent) if (a.parent === f && !names[a.name]) { const r = inside(f, a); aw = aw / r[2]; ax -= r[0] * aw; ay -= r[1] * aw; anchor = f; flight = null }
        if (was && anchor === held) { const now_ = placeIn(anchor, eye), x = ax + was[0] * aw, y = ay + was[1] * aw; aw = aw * was[2] / now_[2]; ax = x - now_[0] * aw; ay = y - now_[1] * aw }
        if (sel && sel.parent === f && !names[sel.name]) sel = null;
        if (f === root) ready = true;
        dirty = true;
        const w = after; after = null; if (w) w();
    }
    property var after: null
    Connections { target: Look; function onChanged() { if (world.root?.kids) { world.root.hue = Look.subtext; if (world.root.item) world.root.item.hue = Look.subtext;  for (const n of world.root.kids) world.paint(n, Look.hues[world.hash(n.name) % Look.hues.length]); world.dirty = true } } }
    function paint(n, hue) { n.hue = hue; if (n.item) n.item.hue = hue; if (n.kids) for (const k of n.kids) paint(k, hue) }

    // ---------- where things are ----------
    // a child in its folder: [x, y, w] when the folder is 1 wide
    function inside(f, c) {
        const cell = 0.88 / f.n, gap = cell * (c.kind === "d" ? 0.05 : 0.035);
        return [0.06 + c.gx * cell + gap, 0.062 + (c.gy * cell + gap) / shape, c.span * cell - 2 * gap];
    }
    function covers(x, y, w) { return x <= 0 && y <= 0 && x + w >= width && y + w / shape >= height }
    function settle() {   // keep `anchor` the smallest folder around the window
        for (let i = 0; i < 40 && anchor.parent && !covers(ax, ay, aw); i++) {
            const r = inside(anchor.parent, anchor), w = aw / r[2];
            ax -= r[0] * w; ay -= r[1] * w; aw = w; anchor = anchor.parent;
        }
        for (let i = 0; i < 40; i++) {
            let next = null;
            if (anchor.kids) for (const k of anchor.kids) {
                if (k.kind !== "d") continue;
                const r = inside(anchor, k);
                if (covers(ax + r[0] * aw, ay + r[1] * aw, r[2] * aw)) { next = k; ax += r[0] * aw; ay += r[1] * aw; aw = r[2] * aw; break }
            }
            if (!next) break;
            anchor = next;
        }
    }

    // ---------- drawing ----------
    Component { id: folderC; Folder {} }
    Component { id: tileC; Tile {} }
    property var spareFolders: []
    property var spareTiles: []
    property real began: 0
    property int crumbs: 0                // how wide the pill in the corner is
    property var late: []
    property int frames: 0
    property real lastMs: 0
    property real heardMs: 0
    property real slowest: 0             // ms spent on one frame, for tests
    function show(n, x, y, w) {
        n.x = x; n.y = y; n.w = w; n.seen = stamp;
        let it = n.item;
        if (!it) {
            const pool = n.kind === "d" ? spareFolders : spareTiles;
            it = pool.pop();
            if (!it) { if (Date.now() - began > 5) { dirty = true; return } it = (n.kind === "d" ? folderC : tileC).createObject(land) }   // a few a frame, so it never stutters
            n.item = it; it.node = n; it.hue = n.hue || Look.accent; it.age = n.age; it.sel = n === sel; it.z = n.depth;
            if (n.kind === "d") it.depth = n.depth; else { it.thumb = n.thumb === "-" ? "" : n.thumb; it.words = n.words === "-" ? "" : n.words }
            it.visible = true;
            live.push(n);
        }
        it.x = x; it.y = y; it.width = w; it.height = w / shape;
        if (n.kind === "d") it.crumbs = crumbs;
        else { const l = w > 430 ? 4 : w > 170 ? 3 : w > 74 ? 2 : w > 22 ? 1 : 0; if (it.level !== l) it.level = l }
        const some = marks !== null, dim = some ? !(markLit[n.path] || found_(n)) : ago >= 0 && !(n.kind === "d" ? lit[n.path] > 0 : n.mt >= from && n.mt < until);
        if (it.dim !== dim) it.dim = dim;
        const hot = some && marks[n.path] === true; if (it.hot !== hot) it.hot = hot;
        const age = (some || ago >= 0) && !dim ? 1 : n.age; if (it.age !== age) it.age = age;
        if (n.fresh) { it.fresh = Date.now() - n.fresh < 6000; if (!it.fresh) n.fresh = 0 }
        if (n.kind !== "d" && !flying) {
            if (!n.thumb && w > 34 && "ivapjz".includes(n.kind) && !waiting[n.path]) { waiting[n.path] = n; ask({ q: "thumb", path: n.path, kind: n.kind, mt: n.mt }) }
            if (!n.words && w > 170 && n.kind === "t" && !waiting[n.path]) { waiting[n.path] = n; ask({ q: "text", path: n.path }) }
        }
    }
    function draw(f, x, y, w) {
        if (x > width || y > height || x + w < 0 || y + w / shape < 0) return;
        show(f, x, y, w);
        if (w < 230) return;
        if (!f.kids) { need(f); return }
        if (f.more && !f.full && w > 800 && !flying) need(f, null, true);
        const cell = 0.88 / f.n * w, x0 = x + 0.06 * w, y0 = y + 0.062 * w;
        if (cell < 5) return;
        for (const c of f.kids) {
            const gap = cell * (c.kind === "d" ? 0.05 : 0.035), cx = x0 + c.gx * cell + gap, cw = c.span * cell - 2 * gap;
            if (cx > width || cx + cw < 0) continue;
            const cy = y0 + (c.gy * cell + gap) / shape;
            if (cy > height || cy + cw / shape < 0) continue;
            if (c.kind === "d") draw(c, cx, cy, cw); else show(c, cx, cy, cw);
        }
    }
    function render() {
        if (!root || width < 10) return;
        dirty = false; stamp++; began = Date.now();
        settle();
        // the folders around this one are behind everything, and only their colour would show
        draw(anchor, ax, ay, aw);
        // the neighbours, when the edge of the anchor is in the window
        const keep = [];
        for (const n of live) {
            if (n.seen === stamp) { keep.push(n); continue }
            const it = n.item; n.item = null;
            it.visible = false; it.sel = false; it.fresh = false;
            if (n.kind === "d") spareFolders.push(it); else { it.thumb = ""; it.words = ""; spareTiles.push(it) }
            it.node = null;
        }
        live = keep; shownCount = keep.length; lastMs = Date.now() - began; slowest = Math.max(slowest, lastMs);
        look();
        if (spark) glow();
    }

    // ---------- the camera ----------
    property real zq: 0                      // zoom still to do, as a logarithm
    property point zp: Qt.point(0, 0)
    property real vx: 0
    property real vy: 0
    property bool held: false
    property real calm: 0                    // how long it has been still
    function zoomBy(f, px, py) {
        const w = aw * f;
        ax = px - (px - ax) * f; ay = py - (py - ay) * f; aw = w; dirty = true;
    }
    // not past the whole map, and not into nothing
    function limit(f) {
        if (f < 1 && anchor === root) return Math.max(f, Math.min(1, fit(true) * 0.62 / aw));
        if (f > 1) {
            const n = under(zp.x, zp.y), most = n && n.kind !== "d" ? Math.min(width, height * shape) * 1.5 / n.w : Math.max(width, height * shape) * 1.25 * Math.max(1.4, n && n.kids && n.kids.length ? n.n : 1.4) / (n ? n.w : aw);
            return Math.max(1, Math.min(f, most));
        }
        return f;
    }
    function fit(folder) { return Math.min(width * 0.94, (height - 130) * shape) * (folder ? 1 : 0.8) }
    FrameAnimation {
        running: world.visible
        onTriggered: {
            const dt = Math.min(0.05, frameTime);
            if (world.dirty || world.flight || Math.abs(world.zq) > 0.001 || Math.abs(world.vx) + Math.abs(world.vy) > 4) { world.calm = 0; if (frameTime > world.worst && frameTime < 1) world.worst = frameTime; if (frameTime > 0.034) world.late.push([Math.round(world.flight ? world.flight.t * 100 : -1), Math.round(frameTime * 1000), world.lastMs, world.heardMs]); world.frames++; world.heardMs = 0 }
            else world.calm += frameTime;
            if (world.flight) world.fly(dt);
            else {
                if (Math.abs(world.zq) > 0.001) {
                    const s = world.zq * (1 - Math.exp(-dt * 15)); world.zq -= s;
                    const want = Math.exp(s), f = world.limit(want);
                    if (Math.abs(f - want) > 1e-6) world.zq = 0;
                    world.zoomBy(f, world.zp.x, world.zp.y);
                }
                if (!world.held && Math.abs(world.vx) + Math.abs(world.vy) > 4) {
                    world.ax += world.vx * dt; world.ay += world.vy * dt; const k = Math.exp(-dt * 5); world.vx *= k; world.vy *= k; world.dirty = true;
                }
                if (world.dirty) world.keepNear();
            }
            if (world.dirty) world.render();
            else if (world.calm > 0.25 && world.calm - frameTime <= 0.25) world.rest();
        }
    }
    function keepNear() {   // some of the map stays in the window
        if (anchor !== root) return;
        const m = 0.35, h = aw / shape;
        ax = Math.max(width * m - aw, Math.min(width * (1 - m), ax)); ay = Math.max(height * m - h, Math.min(height * (1 - m), ay));
    }
    function home() { if (!root) return; if (root.kids && aw > 0) { fly_(root); return } anchor = root; aw = fit(true); ax = (width - aw) / 2; ay = (height - aw / shape) / 2; dirty = true }
    onWidthChanged: resized()
    onHeightChanged: resized()
    function resized() { if (root && anchor === root && !flight && calm >= 0 && trail.length === 0) { aw = 0; home() } dirty = true }

    // folder and everything around it, from the top
    function chain(n) { const c = []; for (; n; n = n.parent) c.unshift(n); return c }
    function placeIn(top, n) { let x = 0, y = 0, w = 1; const c = []; for (let m = n; m !== top; m = m.parent) c.unshift(m); for (const m of c) { const r = inside(m.parent, m); x += r[0] * w; y += r[1] * w; w *= r[2] } return [x, y, w] }
    function fly_(n) {
        const a = chain(anchor), b = chain(n);
        let top = root;
        for (let i = 0; i < Math.min(a.length, b.length) && a[i] === b[i]; i++) top = a[i];
        // the window and the goal, both in `top`
        const h = placeIn(top, anchor), W = aw / h[2], X = ax - h[0] * W, Y = ay - h[1] * W, g = placeIn(top, n), want = fit(n.kind === "d") / g[2];
        const lift = 0;
        flight = { top: top, t: 0, goal: n, at: g, p: Flight.path([(width / 2 - X) / W, (height / 2 - Y) / W, width / W], [g[0] + g[2] / 2, g[1] + g[2] / shape / 2 - lift / want, width / want]) };
        flight.time = Math.max(0.28, Math.min(1.9, 0.22 + flight.p.length * 0.17));
        zq = 0; vx = vy = 0;
    }
    function fly(dt) {
        const f = flight;
        f.t = Math.min(1, f.t + dt / f.time);
        const v = f.p.at(Flight.ease(f.t));
        anchor = f.top; aw = width / v[2]; ax = width / 2 - v[0] * aw; ay = height / 2 - v[1] * aw;
        dirty = true;
        if (f.t >= 1) { flight = null; const g = placeIn(f.top, f.goal); if (Math.abs(g[0] - f.at[0]) + Math.abs(g[1] - f.at[1]) > g[2] * 0.02 || Math.abs(g[2] / f.at[2] - 1) > 0.02) fly_(f.goal) }   // it moved while we were on our way
    }
    function go(n, quiet) {
        if (!n) return;
        if (!quiet && here() !== n) trail = trail.concat([here()]).slice(-50);
        pick(n); if (n.kind === "d") need(n); fly_(n);
    }
    function pick(n) { if (sel && sel.item) sel.item.sel = false; sel = n; if (n && n.item) n.item.sel = true; dirty = true }
    function back() { const t = trail.slice(); let n = t.pop(); trail = t; if (n) go(n, true) }
    function up() { const h = sel && sel.kind !== "d" && near(sel) ? sel : here(); if (h && h.parent) go(h.parent); else go(root) }
    // what fills most of the window: a file you're close to, or the folder in the middle
    function near(n) { return n && n.seen === stamp && n.w > fit(n.kind === "d") * (n.kind === "d" ? 0.88 : 0.7) && n.x < width / 2 && n.x + n.w > width / 2 && n.y < height / 2 && n.y + n.w / shape > height / 2 }
    function here() {
        let n = anchor;
        for (let i = 0; i < 40; i++) { const k = (n.kids || []).find(c => near(c)); if (!k) break; n = k; if (k.kind !== "d") break }
        return n;
    }
    function under(px, py) {
        let n = anchor;
        for (let i = 0; i < 40; i++) { const k = (n.kids || []).find(c => c.seen === stamp && px >= c.x && py >= c.y && px <= c.x + c.w && py <= c.y + c.w / shape); if (!k) break; n = k; if (k.kind !== "d" || k.w < 230) break }
        return n;
    }
    // to a file or folder anywhere: every folder on the way has to be read first
    function goPath(dir, name) {
        const rest = (dir + "/" + name).slice(root.path === "/" ? 1 : root.path.length + 1).split("/");
        let n = root;
        const step = () => {
            while (rest.length) {
                const k = n.names ? n.names[rest[0]] : null;
                if (k) { n = k; rest.shift(); continue }
                if (n.tried === rest[0]) { delete n.tried; status = rest[0] + " isn't there any more"; note.restart(); return }
                n.tried = rest[0]; const f = n, r = rest[0]; after = () => { if (f.kids && f.names[r]) delete f.tried; step() }; need(n, r); return;
            }
            go(n);
        };
        step();
    }
    function openIt(n) { if (n) Quickshell.execDetached(["xdg-open", n.path]) }
    function enter() {
        const n = sel || here();
        if (n.kind === "d" ? here() === n : near(n)) openIt(n); else go(n);
    }
    function move(dx, dy) {
        const s = sel && sel.parent && sel.seen === stamp ? sel : null, close = s && s.kind !== "d" && near(s);
        const list = (s ? s.parent : here()).kids || [];
        const cx = s ? s.x + s.w / 2 : width / 2, cy = s ? s.y + s.w / shape / 2 : height / 2;
        let best = null, score = 1e18;
        // by place in the folder, since most of it can be outside the window
        const u = s ? s.gx + s.span / 2 : 0, v = s ? s.gy + s.span / 2 : 0;
        for (const k of list) {
            if (k === s) continue;
            let a, b;
            if (s) { a = k.gx + k.span / 2 - u; b = k.gy + k.span / 2 - v } else { a = (k.x + k.w / 2 - cx) / k.w; b = (k.y + k.w / shape / 2 - cy) / k.w; if (k.seen !== stamp) continue }
            const along = a * dx + b * dy, side = Math.abs(a * dy) + Math.abs(b * dx);
            if (s && along <= 0.2) continue;
            const c = s ? along + side * 2.2 : a * a + b * b;
            if (c < score) { score = c; best = k }
        }
        if (!best) return;
        if (close || best.seen !== stamp || best.x < 0 || best.y < 60 || best.x + best.w > width || best.y + best.w / shape > height - 60) {
            if (close) go(best, true); else { pick(best); slide(best) }
        } else pick(best);
    }
    function slide(n) {   // same zoom, just enough to see it
        const r = inside(n.parent, n), p = n.parent, h = p === anchor ? [ax, ay, aw] : [p.x, p.y, p.w];
        const x = h[0] + r[0] * h[2], y = h[1] + r[1] * h[2], w = r[2] * h[2];
        vx = (x < 20 ? 60 - x : x + w > width - 20 ? width - 60 - x - w : 0) * 5; vy = (y < 70 ? 110 - y : y + w / shape > height - 70 ? height - 110 - y - w / shape : 0) * 5;
    }
    function setHidden(on) {
        hidden = on;
        const again = f => { f.asked = false; if (f.kids) { need(f, null, f.full); for (const k of f.kids) if (k.kind === "d" && k.asked) again(k) } };
        again(root);
    }

    // ---------- what the rest of the window shows ----------
    readonly property bool playing: clip_.ready
    property var where: []                   // folders from the top to here
    property var focusNode: null
    function look() {
        const h = here(), c = chain(h);
        if (c.length !== where.length || c[c.length - 1] !== where[where.length - 1]) where = c;
        const f = sel && sel.seen === stamp ? sel : h;
        if (f !== focusNode) focusNode = f;
        if (clip_.path) seat();
    }
    function rest() {
        tidy();
        // spare ones for the next flight, while nothing moves
        if (!stocked.running && spareTiles.length < 500) stocked.start();
        ask({ q: "watch", dirs: live.filter(n => n.kind === "d" && n.kids).map(n => n.path) });
        const h = here();
        clip_.node = h.kind === "v" && h.w > 430 ? h : null; clip_.path = clip_.node ? h.path : ""; seat();
        // pictures that weren't asked for during a flight
        dirty = live.some(n => n.kind !== "d" && !n.thumb && !waiting[n.path] && n.w > 34 && "ivapjz".includes(n.kind)) || live.some(n => n.kind === "t" && !n.words && !waiting[n.path] && n.w > 170);
    }
    function seat() { const n = clip_.node; if (!n) return; if (n.seen !== stamp || n.w < 380) { clip_.node = null; clip_.path = ""; return } clip_.x = n.x; clip_.y = n.y; clip_.width = n.w; clip_.height = n.w / shape }
    Timer { id: stocked; interval: 16; repeat: true; onTriggered: {
        if (world.calm < 0.2 || (world.spareTiles.length >= 500 && world.spareFolders.length >= 150)) { stop(); return }
        for (let i = 0; i < 4; i++) { const f = world.spareFolders.length < 150 && i === 0, it = (f ? folderC : tileC).createObject(land, { visible: false }); (f ? world.spareFolders : world.spareTiles).push(it) }
    } }
    Timer { id: note; interval: 4000; onTriggered: world.status = "" }
    onReadyChanged: status = ""
    Timer { interval: 700; repeat: true; running: world.live.some(n => n.fresh); onTriggered: world.dirty = true }

    // ---------- mouse and touchpad ----------
    Item { id: land; anchors.fill: parent }
    MouseArea {
        id: hand
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton | Qt.BackButton
        cursorShape: moved && pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
        property real lx; property real ly; property real sx; property real sy; property bool moved: false; property real lt
        onPressed: e => {
            world.forceActiveFocus(); lx = sx = e.x; ly = sy = e.y; moved = false; lt = Date.now();
            world.flight = null; world.zq = 0; world.vx = world.vy = 0; world.held = true;
        }
        onPositionChanged: e => {
            if (!pressed || (pressedButtons & Qt.RightButton)) return;
            if (!moved && Math.hypot(e.x - sx, e.y - sy) < 6) return;
            moved = true;
            const t = Date.now(), dt = Math.max(4, t - lt) / 1000, k = 0.5;
            world.ax += e.x - lx; world.ay += e.y - ly; world.vx = world.vx * k + (e.x - lx) / dt * (1 - k); world.vy = world.vy * k + (e.y - ly) / dt * (1 - k);
            lx = e.x; ly = e.y; lt = t; world.dirty = true;
        }
        onReleased: e => {
            world.held = false;
            if (moved) { if (Date.now() - lt > 60) world.vx = world.vy = 0; return }
            if (e.button === Qt.RightButton) { world.up(); return }
            if (e.button === Qt.BackButton) { world.back(); return }
            const n = world.under(e.x, e.y);
            if (e.button === Qt.LeftButton && n && !(n === world.here() && n.kind === "d")) world.go(n);
        }
        onDoubleClicked: e => { const n = world.under(e.x, e.y); if (n && n.kind !== "d" && world.near(n)) world.openIt(n) }
        onWheel: e => {
            if (world.flight) world.flight = null;
            // two fingers move the map, a wheel zooms. Ctrl always zooms
            if ((e.pixelDelta.x || e.pixelDelta.y) && !(e.modifiers & Qt.ControlModifier)) { world.ax += e.pixelDelta.x; world.ay += e.pixelDelta.y; world.dirty = true; return }
            const d = (e.pixelDelta.y || e.angleDelta.y / 2.2) / 100;
            world.zp = Qt.point(e.x, e.y); world.zq = Math.max(-2.5, Math.min(2.5, world.zq + d));
        }
    }
    PinchHandler {
        target: null
        property real was: 1
        onActiveChanged: { was = 1; if (active) world.flight = null }
        onActiveScaleChanged: { if (!active) return; world.zp = centroid.position; const f = world.limit(activeScale / was); was = activeScale; world.zoomBy(f, centroid.position.x, centroid.position.y) }
    }
    Item {   // a small light where the AI is looking
        id: light
        property bool on: false
        z: 9500; opacity: on ? 1 : 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on x { enabled: light.visible; SpringAnimation { spring: 3; damping: 0.42 } }
        Behavior on y { enabled: light.visible; SpringAnimation { spring: 3; damping: 0.42 } }
        Rectangle { id: halo; anchors.centerIn: parent; width: 54; height: 54; radius: 27; color: Look.alpha(Look.accent, 0.22)
                    SequentialAnimation on scale { running: light.on; loops: Animation.Infinite; NumberAnimation { from: 0.7; to: 1.15; duration: 700; easing.type: Easing.InOutSine } NumberAnimation { to: 0.7; duration: 700; easing.type: Easing.InOutSine } } }
        Rectangle { anchors.centerIn: parent; width: 16; height: 16; radius: 8; color: Look.accent; border.width: 2; border.color: Look.bg }
    }
    Clip { id: clip_; property var node: null; z: 9000 }
}
