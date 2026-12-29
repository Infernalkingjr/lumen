pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The computer's own settings: keyboard, mouse, screens. Until something is changed here Hyprland's config decides, and
// nothing is touched. What was changed is kept in ~/.config/lumen/computer.json and said again whenever Hyprland reloads.
Singleton {
    id: root
    property bool loaded: false
    property var saved: ({})         // { layouts: "us,kr", ..., screens: { "eDP-1": { mode, scale, turn, where } } }
    property var now: ({})           // what Hyprland does at the moment
    property var screens: []         // from hyprctl monitors
    readonly property bool changed: Object.keys(saved).length > 0
    // name here: [Hyprland's name, where it is in its config, kind]
    readonly property var keys: ({
        layouts: ["input:kb_layout", ["kb_layout"], "text"], options: ["input:kb_options", ["kb_options"], "text"], rate: ["input:repeat_rate", ["repeat_rate"], "number"], delay: ["input:repeat_delay", ["repeat_delay"], "number"],
        numlock: ["input:numlock_by_default", ["numlock_by_default"], "bool"], speed: ["input:sensitivity", ["sensitivity"], "number"], accel: ["input:accel_profile", ["accel_profile"], "text"], left: ["input:left_handed", ["left_handed"], "bool"],
        tap: ["input:touchpad:tap-to-click", ["touchpad", "tap_to_click"], "bool"], typing: ["input:touchpad:disable_while_typing", ["touchpad", "disable_while_typing"], "bool"], glide: ["input:touchpad:scroll_factor", ["touchpad", "scroll_factor"], "number"]
    })
    readonly property var limits: ({ rate: [10, 100], delay: [150, 1000], speed: [-1, 1], glide: [0.1, 3] })
    function ok(k, v) {
        const t = keys[k]?.[2];
        if (t === "bool") return typeof v === "boolean";
        if (t === "number") return typeof v === "number" && v >= limits[k][0] && v <= limits[k][1];
        if (k === "accel") return ["", "flat", "adaptive"].includes(v);
        return t === "text" && typeof v === "string" && /^[a-z0-9_:,()-]{0,200}$/i.test(v) && (k !== "layouts" || v !== "");
    }
    function screenOk(n, s) { return /^[\w.-]{1,40}$/.test(n) && s && /^\d{3,5}x\d{3,5}@\d{1,3}(\.\d{1,3})?$/.test(s.mode) && s.scale >= 0.5 && s.scale <= 4 && [0, 1, 2, 3].includes(s.turn) && ["", "left", "right", "up", "down"].includes(s.where ?? "") }
    function clean(j) {
        const o = {}; for (const k in keys) if (ok(k, j?.[k])) o[k] = j[k];
        const s = {}; for (const n in j?.screens ?? {}) if (screenOk(n, j.screens[n])) s[n] = { mode: j.screens[n].mode, scale: j.screens[n].scale, turn: j.screens[n].turn, where: j.screens[n].where ?? "" };
        if (Object.keys(s).length) o.screens = s;
        return o;
    }
    function value(k) { return saved[k] ?? now[k] }
    function set(k, v) { if (!loaded || !ok(k, v)) return; saved = Object.assign({}, saved, { [k]: v }); say.restart(); keep.restart() }

    // ---------- to Hyprland ----------
    function lua() {
        const word = v => typeof v === "string" ? JSON.stringify(v) : String(v); let input = "", pad = "", out = "";
        for (const k in keys) if (k in saved) { const p = keys[k][1], t = p[p.length - 1] + " = " + word(saved[k]) + ", "; if (p.length > 1) pad += t; else input += t }
        if (input || pad) out = `hl.config({ input = { ${input}${pad ? "touchpad = { " + pad + "}" : ""} } }) `;
        for (const n in saved.screens ?? {}) if (screens.some(m => m.name === n)) out += monitor(n, saved.screens[n]);
        return out;
    }
    function monitor(n, s) { return `hl.monitor({ output = "${n}", mode = "${s.mode}", position = "${s.where ? "auto-" + s.where : "auto"}", scale = ${s.scale}, transform = ${s.turn} }) ` }
    Timer { id: say; interval: 120; onTriggered: root.apply() }
    function apply() { const l = lua(); run(l ? ["hyprctl", "eval", l] : null) }
    function run(cmd) { sender.next = [...sender.next, cmd]; sender.step() }
    Process {
        id: sender
        property var next: []
        function step() { if (running || !next.length) return; const c = next[0]; next = next.slice(1); if (!c) { root.read(); step(); return } command = c; running = true }
        onExited: { root.read(); Qt.callLater(step) }
    }
    function read() { if (reader.running) reader.again = true; else reader.running = true }
    Process {
        id: reader
        property bool again: false
        command: ["sh", "-c", "hyprctl monitors -j; echo @@@; for o in \"$@\"; do hyprctl getoption -j $o | tr -d '\\n'; echo; done", "sh", ...Object.values(root.keys).map(k => k[0])]
        stdout: StdioCollector { id: read_ }
        onExited: {
            try {
                const [m, o] = read_.text.split("\n@@@\n"), rows = o.split("\n"), v = {};
                root.screens = JSON.parse(m).filter(x => !x.disabled);
                Object.keys(root.keys).forEach((k, i) => { let r = {}; try { r = JSON.parse(rows[i]) } catch (e) {} const t = root.keys[k][2], x = r.bool ?? r.int ?? r.float ?? r.str; v[k] = t === "bool" ? !!x : t === "number" ? Number(x ?? 0) : String(x ?? "").replace("[[EMPTY]]", "") });
                root.now = v;
            } catch (e) { console.warn("lumen: couldn't read the settings", e) }
            const k = {}, near = (a, b) => Math.abs(a.scale - b.scale) < 0.01 && a.turn === b.turn && a.mode.split("@")[0] === b.mode.split("@")[0];
            for (const n in root.known) { const m = root.screens.find(x => x.name === n); if (m && !near(root.shape(m), root.known[n])) k[n] = root.known[n] }
            root.known = k;
            if (again) { again = false; Qt.callLater(() => reader.running = true) }
            if (root.starting) { root.starting = false; if (root.changed) root.apply() }
        }
    }
    property bool starting: true
    // reloading reads the config again, which knows nothing of this
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded") { root.run(["hyprctl", "eval", root.rule]); if (root.changed) say.restart(); else root.read() } else if (e.name === "monitoraddedv2") { root.starting = true; root.read() } } }
    // its own window floats in the middle instead of taking a tile
    readonly property string rule: 'hl.window_rule({ name = "lumen-settings", match = { title = "^Lumen Settings$" }, float = true, center = true, size = "980 680" })'
    Component.onCompleted: run(["hyprctl", "eval", rule])
    // back to the config: what it doesn't mention keeps its last value, so Hyprland's own start values go first
    function reset() {
        const had = saved; saved = {}; keep.restart(); trying = null; tryLeft = 0;
        const first = { options: "", rate: 25, delay: 600, numlock: false, speed: 0, accel: "", left: false, tap: true, typing: true, glide: 1 }; let i = "", p = "";
        for (const k in first) if (k in had) { const at = keys[k][1], t = at[at.length - 1] + " = " + (typeof first[k] === "string" ? `"${first[k]}"` : first[k]) + ", "; if (at.length > 1) p += t; else i += t }
        if (i || p) run(["hyprctl", "eval", `hl.config({ input = { ${i}${p ? "touchpad = { " + p + "}" : ""} } })`]);
        run(["hyprctl", "reload"]);
    }

    // ---------- screens: a change goes back by itself unless someone says it's fine ----------
    property var trying: null        // { name, back }
    property int tryLeft: 0
    property var known: ({})         // what a screen was told to be, until Hyprland has said so itself: its answer can be a moment old
    function shape(m) { return { mode: `${m.width}x${m.height}@${Math.round(m.refreshRate * 100) / 100}`, scale: m.scale, turn: m.transform, where: saved.screens?.[m.name]?.where ?? "" } }
    function tryScreen(name, change) {
        const m = screens.find(x => x.name === name); if (!m) return;
        const is = known[name] ?? shape(m), to = Object.assign({}, trying?.to ?? is, change); if (!screenOk(name, to)) return;
        if (trying && trying.name !== name) return;
        if (!trying) trying = { name: name, back: is };
        trying = Object.assign({}, trying, { to: to }); tryLeft = 12; run(["hyprctl", "eval", monitor(name, to)]); soon();
    }
    // it changes a moment after it was told to, so look again
    Timer { id: later; property int left: 0; interval: 400; repeat: true; onTriggered: { root.read(); if (--left <= 0) { stop(); if (!root.trying) root.known = {} } } }
    function soon() { later.left = 6; later.restart() }
    function keepScreen() { if (!trying) return; saved = Object.assign({}, saved, { screens: Object.assign({}, saved.screens, { [trying.name]: trying.to }) }); known = Object.assign({}, known, { [trying.name]: trying.to }); trying = null; tryLeft = 0; keep.restart() }
    function backScreen() { if (!trying) return; const t = trying; known = Object.assign({}, known, { [t.name]: t.back }); trying = null; tryLeft = 0; run(["hyprctl", "eval", monitor(t.name, t.back)]); soon() }
    Timer { interval: 1000; repeat: true; running: root.trying !== null; onTriggered: if (--root.tryLeft <= 0) root.backScreen() }
    // the sizes that come out in whole pixels
    function scales(m) {
        const w = m.width, h = m.height, whole = n => Math.abs(n - Math.round(n)) < 0.01;
        const l = [1, 1.2, 1.25, 4 / 3, 1.5, 1.6, 5 / 3, 1.75, 1.875, 2, 2.25, 2.4, 2.5, 8 / 3, 3].filter(s => whole(w / s) && whole(h / s) && Math.min(w, h) / s >= 600);
        if (!l.some(s => Math.abs(s - m.scale) < 0.01)) l.push(m.scale);
        return l.sort((a, b) => a - b);
    }

    // ---------- about, apps, layouts ----------
    property var about: ({ rows: [], health: 0 })
    property var apps: []
    property var allLayouts: []
    readonly property string tool: Lumen.home + "/.local/bin/lumen-settings"
    component Ask_: Process { id: a; property string into; stdout: StdioCollector { id: o } onExited: code => { if (code === 0) try { root[a.into] = JSON.parse(o.text) } catch (e) {} } }
    Ask_ { id: aboutAsk; into: "about"; command: [root.tool, "about"] }
    Ask_ { id: appsAsk; into: "apps"; command: [root.tool, "apps"] }
    Ask_ { id: layoutsAsk; into: "allLayouts"; command: [root.tool, "layouts"] }
    function look() { read(); aboutAsk.running = true; if (!appsAsk.running) { appsAsk.command = [tool, "apps"]; appsAsk.running = true } if (!allLayouts.length) layoutsAsk.running = true; profileAsk.running = true }
    function setApp(kind, id) { if (appsAsk.running) return; appsAsk.command = [tool, "app", kind, id]; appsAsk.running = true }
    property string profile: ""      // how hard the computer works
    Process { id: profileAsk; command: ["powerprofilesctl", "get"]; stdout: StdioCollector { onStreamFinished: root.profile = text.trim() } }
    function setProfile(p) { profile = p; Quickshell.execDetached(["powerprofilesctl", "set", p]) }

    // ---------- the extra "Brightness of outside screens": ddcutil talks to them, which takes a second ----------
    property var outside: []         // { bus, name, port, value, max }
    readonly property string sys: Lumen.home + "/.local/bin/lumen-sys"
    function lookOutside() { if (Extras.on("outbright") && !outAsk.running) outAsk.running = true }
    Process { id: outAsk; command: [root.sys, "screens"]; stdout: StdioCollector { onStreamFinished: { try { root.outside = JSON.parse(text).list ?? [] } catch (e) {} } } }
    function setOutside(bus, v) { outside = outside.map(s => s.bus === bus ? Object.assign({}, s, { value: v }) : s); outNext = Object.assign({}, outNext, { [bus]: Math.round(v * outside.find(s => s.bus === bus).max) }); if (!outSet.running) outWait.restart() }
    property var outNext: ({})
    Timer { id: outWait; interval: 150; onTriggered: { const b = Object.keys(root.outNext)[0]; if (b === undefined || outSet.running) return; const n = Object.assign({}, root.outNext), v = n[b]; delete n[b]; root.outNext = n; outSet.command = [root.sys, "screen", b, String(v)]; outSet.running = true } }
    Process { id: outSet; onExited: outWait.restart() }

    Timer { id: keep; interval: 300; onTriggered: file.setText(JSON.stringify(root.saved, null, 2) + "\n") }
    FileView {
        id: file
        path: Lumen.home + "/.config/lumen/computer.json"
        printErrors: false; atomicWrites: true
        onLoadFailed: { root.loaded = true; root.read() }
        onLoaded: { if (root.loaded) return; try { root.saved = root.clean(JSON.parse(text())) } catch (e) { console.warn("lumen: bad computer.json", e) } root.loaded = true; root.read() }
    }
}
