.pragma library
.import "PrefRules.js" as Prefs
.import "ThemeRules.js" as Colours
// Ask: what can be asked for, and nothing else. The short ones are understood right here. For the rest the AI answers
// with a list of these same actions, and each is checked here before anything happens.
const MOST = 12;
const SWITCHES = { dnd: "Do not disturb", night: "Night light", game: "Game mode", lowpower: "Low power", awake: "Stay awake", wifi: "Wi-Fi", bluetooth: "Bluetooth", widgets: "Widgets",
                   island: "The island", mute: "Mute", scrollPad: "Natural scrolling on the touchpad", scrollMouse: "Natural scrolling on the mouse" };
const ICONS = { dnd: "notifications_off", night: "nightlight", game: "sports_esports", lowpower: "energy_savings_leaf", awake: "coffee", wifi: "wifi", bluetooth: "bluetooth", widgets: "widgets", island: "visibility",
                mute: "volume_off", scrollPad: "swipe_vertical", scrollMouse: "mouse" };
const PAGES = ["themes", "walls", "scenes", "widgets", "discover", "apps", "settings", "keys", "overview", "control", "wifi", "bluetooth", "sound", "power", "clipboard", "emoji", "capture"];
const WAYS = ["fullscreen", "float", "tile", "hide"];
const NOT = ["scrollPad", "scrollMouse", "dockPins", "startHidden", "dayTheme", "nightTheme", "original", "pieces", "actionKey", "actionTap", "actionHold"];
const PREFS = Object.keys(Prefs.START).filter(k => !NOT.includes(k));

const NAMES = { animations: "Animations", textSize: "Text size", opacity: "Island background", clock12: "12-hour clock", date: "Date", workspaces: "Workspaces", music: "Music on the island", network: "Network on the island", battery: "Battery on the island",
    percent: "Battery percentage", popup: "Popup seconds", low: "Low battery at", last: "Last warning at", saveAt: "Low power at", checkUpdates: "Look for updates", autoTheme: "Light and dark by time", dayAt: "Day starts at", nightAt: "Night starts at",
    place: "Island", side: "Side", attach: "Attached", corners: "Corners", barSize: "Island height", ink: "Island colour", edge: "Outline", info: "What's on it", spaces: "Workspaces as", seconds: "Seconds", day: "Day of the week", layout: "Keyboard language",
    barFont: "Island font", font: "Font", bigFont: "Clock font", switcher: "Alt+Tab with pictures", draw: "Print key draws", dock: "Dock", dockHide: "Hide the dock", dockSize: "Dock size" };
const plain = s => String(s ?? "").toLowerCase().replace(/[^a-z0-9\u00c0-\uffff]+/g, " ").trim();
function pick(list, want, key) {      // by id, then by name, then by the start of a name if only one has it
    const w = plain(want); if (!w) return null;
    const id = list.find(x => String(x.id).toLowerCase() === String(want).trim().toLowerCase()); if (id) return id;
    const whole = list.find(x => plain(x.name) === w); if (whole) return whole;
    if (key === "exact" || w.length < 3) return null;
    const some = list.filter(x => plain(x.name).startsWith(w)); return some.length === 1 ? some[0] : null;
}
const named = l => l.map(n => ({ id: n, name: n }));
const words = (s, n) => String(s ?? "").replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]+/g, " ").trim().slice(0, n);
const onOff = v => v === true || /^(on|true|yes|1)$/i.test(v) ? true : v === false || /^(off|false|no|0)$/i.test(v) ? false : null;

// One action {do, to, value} as {kind, ..., say, icon}, or null when it isn't one, or names something that isn't here
function action(a, c) {
    if (!a || typeof a !== "object") return null;
    const to = a.to ?? "", v = a.value ?? "";
    let x;
    switch (a.do) {
    case "theme": x = pick(c.themes, to); return x && { kind: "theme", id: x.id, say: x.name, icon: "palette" };
    case "colours": {
        const k = {}; for (const n of ["bg", "text", "accent", "accent2", "red", "yellow", "green", "cyan", "blue", "magenta"]) { const h = Colours.hex(a.colours?.[n] ?? ""); if (h) k[n] = h; }
        if (!k.bg || !k.text || !k.accent || Colours.contrast(k.text, k.bg) < 4.5) return null;
        let t = {}; for (const n of Colours.ALL) t[n] = "#808080";
        const dark = Colours.lum(k.bg) < Colours.lum(k.text);
        Object.assign(t, dark ? { red: "#f07178", yellow: "#ffcb6b", green: "#a5d17a", cyan: "#7fd1cb", blue: "#7aa7ec", magenta: "#c792ea" } : { red: "#c4384b", yellow: "#a06a00", green: "#3f8f3a", cyan: "#1b8a8a", blue: "#2f6fc4", magenta: "#9145b6" }, { accent2: k.accent });
        for (const n in k) t = Colours.change(t, n, k[n]);
        t.name = words(to, 40) || "My theme";
        return { kind: "colours", theme: t, say: "A new theme, " + t.name, icon: "format_paint" };
    }
    case "wallpaper":
        if (/^random$/i.test(to)) return c.walls.length ? { kind: "wall", file: c.walls[Math.floor(c.random * c.walls.length) % c.walls.length], say: "Another wallpaper", icon: "wallpaper" } : null;
        x = c.walls.find(w => w === to) ?? pick(c.walls.map(w => ({ id: w, name: w.replace(/\.\w+$/, "") })), to)?.id; return x ? { kind: "wall", file: x, say: "Wallpaper: " + x.replace(/(\.live)?\.\w+$/, ""), icon: "wallpaper" } : null;
    case "style": x = pick(Prefs.STYLES, to); return x && { kind: "style", id: x.id, say: x.name + " style", icon: "style" };
    case "setting": {
        if (!PREFS.includes(to)) return null;
        let val = v; const start = Prefs.START[to];
        if (typeof start === "boolean") val = onOff(v); else if (typeof start === "number") val = Number(v); else val = String(v);
        if (/font$/i.test(to)) { x = pick(named(c.fonts), val); if (!x) return null; val = x.id }
        return val !== null && Prefs.ok(to, val) ? { kind: "pref", key: to, value: val, say: (NAMES[to] ?? to) + ": " + (val === true ? "on" : val === false ? "off" : to === "opacity" || to === "textSize" ? Math.round(val * 100) + "%" : val), icon: "tune" } : null;
    }
    case "switch": x = onOff(v); return Object.keys(SWITCHES).includes(to) && x !== null ? { kind: "switch", key: to, on: x, say: to === "mute" ? (x ? "Muted" : "Sound on") : SWITCHES[to] + (x ? " on" : " off"), icon: ICONS[to] } : null;
    case "level": {
        if (!["volume", "brightness"].includes(to) || (to === "brightness" && !c.hasBrightness)) return null;
        const s = String(v).trim(), now = to === "volume" ? c.volume : c.brightness; if (!/^[+-]?\d{1,3}(\.\d+)?%?$/.test(s)) return null;
        const n = Math.max(to === "volume" ? 0 : 1, Math.min(100, Math.round(/^[+-]/.test(s) ? now + parseFloat(s) : parseFloat(s))));
        return { kind: "level", key: to, value: n, say: (to === "volume" ? "Volume " : "Brightness ") + n + "%", icon: to === "volume" ? "volume_up" : "brightness_medium" };
    }
    case "widget": {
        x = pick(c.widgets, to); if (!x) return null;
        const look = c.looks.includes(v) ? v : "", on = look ? true : onOff(v); if (on === null) return null;
        return { kind: "widget", id: x.id, on: on, look: look, say: x.name + (look ? ": " + look : on ? " widget on" : " widget off"), icon: "widgets" };
    }
    case "looks": return c.looks.includes(to) ? { kind: "looks", look: to, say: "Widgets: " + to, icon: "widgets" } : null;
    case "layout": x = pick(named(c.layouts), to); return x && { kind: "layout", name: x.id, say: "Widget layout " + x.id, icon: "dashboard" };
    case "scene": x = pick(named(c.scenes), to); return x && { kind: "scene", name: x.id, say: "Scene " + x.id, icon: "layers" };
    case "save scene": x = words(to, 40); return x ? { kind: "saveScene", name: x, say: "Saved as " + x, icon: "save" } : null;
    case "open": x = pick(c.apps, to); return x && { kind: "open", id: x.id, say: "Opened " + x.name, icon: "open_in_new", ws: /^([1-9]|10)$/.test(v) ? Number(v) : 0 };
    case "window": {   // to: an open app, or "this". value: fullscreen, float, tile, hide or a workspace
        const all = /^this$/i.test(to) ? c.windows.filter(w => w.active) : c.windows.filter(w => plain(w.name) === plain(to) || plain(w.app) === plain(to)), ws = /^([1-9]|10)$/.test(v) ? Number(v) : 0;
        if (!all.length || !(ws || WAYS.includes(v))) return null;
        return { kind: "window", windows: all.slice(0, 8), way: ws ? "move" : v, ws: ws, say: all[0].name + (ws ? " to workspace " + ws : v === "hide" ? " hidden" : v === "float" ? " floating" : v === "tile" ? " tiled" : " full screen"), icon: "select_window" };
    }
    case "show": x = c.windows.find(w => plain(w.name) === plain(to) || plain(w.app) === plain(to)); return x ? { kind: "show", window: x, say: x.name, icon: "select_window" } : null;
    case "workspace": return /^([1-9]|10)$/.test(String(to)) ? { kind: "workspace", ws: Number(to), say: "Workspace " + to, icon: "space_dashboard" } : null;
    case "find": x = words(to, 100); return plain(x).length > 1 ? { kind: "find", words: x, say: "Files: " + x, icon: "search" } : null;
    case "focus": x = Math.round(Number(to)); return x >= 1 && x <= 180 ? { kind: "focus", minutes: x, say: "Focus for " + x + (x === 1 ? " minute" : " minutes"), icon: "timer" } : null;
    case "remind": x = Math.round(Number(to)); return x >= 1 && x <= 10080 && words(v, 120) ? { kind: "remind", minutes: x, text: words(v, 120), say: "Reminder: " + words(v, 120), icon: "alarm" } : null;
    case "task": x = words(to, 300); return x ? { kind: "task", text: x, say: "On your list: " + x, icon: "add_task" } : null;
    case "music": return ["play", "pause", "next", "previous"].includes(to) && c.player ? { kind: "music", what: to, say: { play: "Playing", pause: "Paused", next: "Next song", previous: "Last song" }[to], icon: { play: "play_arrow", pause: "pause", next: "skip_next", previous: "skip_previous" }[to] } : null;
    case "page": return PAGES.includes(to) ? { kind: "page", id: to, say: "", icon: "open_in_new" } : null;
    case "lock": return { kind: "lock", say: "Locked", icon: "lock" };
    }
    return null;
}
function plan(list, c) {
    const out = [];
    for (const a of (Array.isArray(list) ? list : []).slice(0, MOST)) { let x = null; try { x = action(a, c) } catch (e) {} if (x) out.push(x) }
    return out;
}

// ---------- without AI ----------
const SAID = [["dnd", "do not disturb|dnd|silence|quiet mode"], ["night", "night ?light|night mode"], ["game", "game mode|gaming mode"], ["lowpower", "low power( mode)?|power sav(er|ing)( mode)?|battery saver"], ["awake", "stay awake|awake|caffeine"],
              ["wifi", "wi ?fi"], ["bluetooth", "bluetooth"], ["widgets", "(the |my )?widgets"], ["island", "(the )?island"], ["scrollPad", "natural scroll(ing)?"], ["mute", "mute"]].map(s => [s[0], new RegExp("^(" + s[1] + ")$")]);
function which(s) { s = plain(s); return SAID.find(x => x[1].test(s))?.[0] ?? "" }
function one(s, c) {
    const p = plain(s).replace(/^(please|can you|could you) /, "").replace(/ (please|now)$/, ""); let m, x;
    if (!p) return [];
    if (p === "mute" || p === "unmute") return [{ do: "switch", to: "mute", value: p === "mute" }];
    if ((m = /^(?:turn |switch |put )?(on|off) (.+)$/.exec(p) ?? /^(?:turn |switch |put )?(.+) (on|off)$/.exec(p) ?? /^(enable|disable) (.+)$/.exec(p))) {
        const on = ["on", "enable"].includes(m[1]) || m[2] === "on", what = ["on", "off", "enable", "disable"].includes(m[1]) ? m[2] : m[1];
        if ((x = which(what))) return [{ do: "switch", to: x, value: on }];
        if (/^(the )?dock$/.test(what)) return [{ do: "setting", to: "dock", value: on }];
        if (/^animations?$/.test(what)) return [{ do: "setting", to: "animations", value: on }];
        if ((x = pick(c.widgets, what.replace(/^(the|my) /, "").replace(/ widget$/, ""), "exact"))) return [{ do: "widget", to: x.id, value: on }];
        return null;
    }
    if ((x = which(p)) && x !== "widgets" && x !== "island") return [{ do: "switch", to: x, value: true }];
    if ((m = /^(?:set |turn )?(?:the )?(volume|sound|brightness)(?: to| at)? (\d{1,3})(?: percent)?$/.exec(p))) return [{ do: "level", to: m[1] === "brightness" ? "brightness" : "volume", value: m[2] }];
    if ((m = /^(?:turn )?(?:the )?(volume|sound|brightness) (up|down)$/.exec(p) ?? /^turn (?:the )?()(up|down)(?: the)? (volume|sound|brightness)$/.exec(p))) return [{ do: "level", to: (m[1] || m[3]) === "brightness" ? "brightness" : "volume", value: m[2] === "up" ? "+15" : "-15" }];
    if (p === "louder" || p === "quieter") return [{ do: "level", to: "volume", value: p === "louder" ? "+15" : "-15" }];
    if (p === "brighter" || p === "dimmer") return [{ do: "level", to: "brightness", value: p === "brighter" ? "+15" : "-15" }];
    if (/^(play|pause|next|previous|skip|resume)( (the )?(music|song|track))?$/.test(p)) return [{ do: "music", to: { skip: "next", resume: "play" }[p.split(" ")[0]] ?? p.split(" ")[0] }];
    if (/^(a )?(random|new|another|next) wallpaper$/.test(p) || p === "change the wallpaper") return [{ do: "wallpaper", to: "random" }];
    if ((m = /^(?:go to )?workspace (\d+)$/.exec(p))) return [{ do: "workspace", to: m[1] }];
    if ((m = /^(?:focus|timer|focus timer)(?: for)? (\d{1,3})(?: ?m(in(ute)?s?)?)?$/.exec(p))) return [{ do: "focus", to: m[1] }];
    if (/^lock( (the|my))?( (screen|computer|pc|laptop))?$/.test(p)) return [{ do: "lock" }];
    if ((m = /^(dark|light)( mode| theme)?$/.exec(p))) {
        const dark = m[1] === "dark", now = c.themes.find(t => t.id === c.theme); if (now && now.dark === dark) return [{ do: "theme", to: now.id }];
        const t = c.themes.find(t => t.id === (dark ? c.nightTheme : c.dayTheme) && t.dark === dark) ?? c.themes.find(t => t.dark === dark && !t.dynamic); return t ? [{ do: "theme", to: t.id }] : null;
    }
    if ((m = /^(?:open|start|launch|run) (.+)$/.exec(p)) && (x = pick(c.apps, m[1], "exact"))) return [{ do: "open", to: x.id }];
    if ((m = /^(?:find|search for|look for) (?:my |the )?(.+)$/.exec(p))) return [{ do: "find", to: m[1] }];
    const n = p.replace(/^(?:use|switch to|change to|go to|set|put on)(?: the| my)? /, ""), kind = /^(scene|style|theme) | (scene|style|theme)$/.exec(n), bare = n.replace(/^(scene|style|theme) | (scene|style|theme)$/, "").replace(/^to /, ""), k = kind ? kind[1] || kind[2] : "";
    if ((!k || k === "scene") && (x = pick(named(c.scenes), bare, "exact"))) return [{ do: "scene", to: x.id }];
    if ((!k || k === "theme") && (x = pick(c.themes, bare, "exact"))) return [{ do: "theme", to: x.id }];
    if (k === "style" && (x = pick(Prefs.STYLES, bare, "exact"))) return [{ do: "style", to: x.id }];
    return null;
}
// every part has to be understood, or none of it is
function simple(text, c) {
    const whole = one(text, c); if (whole && whole.length) { const p = plan(whole, c); if (p.length === whole.length) return p }
    const parts = text.split(/,|;|\s+and\s+|\s+then\s+|\s*\+\s+/i).map(s => s.trim()).filter(s => s), out = [];
    if (parts.length < 2) return null;
    for (const s of parts) { const l = one(s, c); if (!l) return null; const p = plan(l, c); if (p.length !== l.length) return null; out.push(...p) }
    return out.length ? out : null;
}

// ---------- what the AI gets to know: names and settings. No window titles, no file names but the wallpapers' ----------
function facts(c) {
    const l = (name, x) => name + ": " + (x.length ? x.join(" | ") : "none");
    return [l("Themes (id, name, dark or light)", c.themes.slice(0, 80).map(t => t.id + ", " + t.name + ", " + (t.dark ? "dark" : "light"))), "Theme now: " + c.theme, l("Wallpapers", c.walls.slice(0, 120)), "Wallpaper now: " + c.wall,
        l("Styles of the island", Prefs.STYLES.map(s => s.id + ", " + s.about)), "Style now: " + (c.style || "their own mix"), l("Fonts", c.fonts.slice(0, 60)),
        l("Widgets (id, name, now)", c.widgets.map(w => w.id + ", " + w.name + ", " + (w.on ? "on, " + w.look : "off"))), l("Widget looks", c.looks), l("Widget layouts", c.layouts), l("Scenes", c.scenes),
        "Settings (name = now, can be): " + PREFS.map(k => k + " = " + JSON.stringify(c.prefs[k]) + (Prefs.LISTS[k] ? " (" + Prefs.LISTS[k].map(v => JSON.stringify(v)).join(", ") + ")" : typeof Prefs.START[k] === "boolean" ? " (on, off)" : "")).join(" | "),
        "Switches: " + Object.keys(SWITCHES).map(k => k + " (" + SWITCHES[k] + ") is " + (c.on[k] ? "on" : "off")).join(" | "), "Volume " + c.volume + (c.hasBrightness ? ", brightness " + c.brightness : ""),
        l("Apps", [...new Set(c.apps.map(a => a.name))].slice(0, 250)), l("Open now", c.windows.map(w => w.name + " on workspace " + w.ws + (w.active ? " (this one)" : ""))), "Music player: " + (c.player ? "there" : "none open")].join("\n");
}
