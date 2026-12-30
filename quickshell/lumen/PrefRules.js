.pragma library
.import "ActionRules.js" as Action
.import "PieceRules.js" as Pieces
// Every setting: what it starts as, and what it can be (true/false if there's no list).
const START = { animations: true, motion: "classic", textSize: 1, opacity: 1, clock12: false, date: false, workspaces: true, music: true, network: true,
                battery: true, percent: false, popup: 6, low: 15, last: 5, saveAt: 0, scrollPad: "", scrollMouse: "", checkUpdates: true,
                autoTheme: false, dayTheme: "catppuccin-latte", nightTheme: "tokyo-night", dayAt: 7, nightAt: 19,
                // the island's look. original: everything the way it was before there were styles
                original: true, place: "top", side: "center", attach: true, corners: "round", barSize: 36, barWidth: "auto", ink: "theme", edge: false,
                info: "icons", spaces: "dots", seconds: false, day: false, layout: false,
                pieces: [],       // a bar built by hand: its pieces in order. Empty: what the settings above say
                barFont: "Inter", font: "Inter", bigFont: "Inter",
                // Alt+Tab with pictures, and the Print key for drawing on it
                switcher: false, draw: false,
                // the forum: a card for new messages, and the wallpaper on its pages (nobody else sees it)
                forumNotes: true, forumWall: false,
                // the action button: its key, and what a tap and a hold do. Only you set these: not a scene, not the AI
                actionKey: "", actionTap: "", actionHold: "",
                // the dock, and hidden windows
                dock: false, dockHide: false, dockSize: 44, dockPins: [], startHidden: [] };
const LISTS = { motion: ["classic", "smooth"], textSize: [0.92, 1, 1.12], opacity: [1, 0.85, 0.7], popup: [3, 6, 10, 20], low: [10, 15, 20, 30], last: [3, 5, 8], saveAt: [0, 10, 20, 30, 50],
                scrollPad: ["", "on", "off"], scrollMouse: ["", "on", "off"],     // "": what Hyprland's config says
                dayAt: [5, 6, 7, 8, 9], nightAt: [17, 18, 19, 20, 21, 22],
                place: ["top", "bottom"], side: ["left", "center", "right"], corners: ["round", "soft", "square"], barSize: [26, 30, 36, 42], barWidth: ["auto", "fit", "steady"],
                ink: ["theme", "black"], info: ["text", "icons", "full"], spaces: ["dots", "numbers"], dockSize: [36, 44, 54] };
const THEMES = ["dayTheme", "nightTheme"], FONTS = ["barFont", "font", "bigFont"], APPS = ["dockPins", "startHidden"];

// A style is everything about the look at once. Each says only what is different from the start.
const LOOK = ["original", "place", "side", "attach", "corners", "barSize", "ink", "edge", "info", "spaces", "seconds", "day", "date", "layout", "workspaces",
              "network", "percent", "pieces", "barFont", "font", "bigFont"];
const PILL = { original: false, attach: false, barSize: 30, barFont: "Monocraft", info: "text", seconds: true, day: true, layout: true, percent: true, workspaces: false, network: false };
const CHILL = { original: false, attach: false, ink: "black", info: "full", spaces: "numbers", barFont: "Monocraft", font: "Monocraft", bigFont: "Monocraft" };
const STYLES = [
    { id: "original", name: "Original", about: "The way it has always been", set: {} },
    { id: "notch", name: "Notch", about: "The same shape, with the new things", set: { original: false } },
    { id: "pill", name: "Pill", about: "Small and floating", set: PILL },
    { id: "chill", name: "Chill", about: "Black, blocky, everything on it", set: CHILL },
    { id: "chillnotch", name: "Chill notch", about: "The same, on the edge", set: Object.assign({}, CHILL, { attach: true }) },
    { id: "block", name: "Block", about: "A square at the bottom", set: { original: false, place: "bottom", attach: false, corners: "square", edge: true, spaces: "numbers", info: "text", percent: true, network: false,
        barFont: "Silkscreen", font: "Pixelify Sans", bigFont: "Silkscreen" } },
    { id: "terminal", name: "Terminal", about: "In the corner, code font", set: { original: false, side: "left", attach: false, barSize: 30, corners: "soft", edge: true, info: "full", spaces: "numbers", seconds: true, day: true,
        barFont: "JetBrainsMono Nerd Font", font: "JetBrainsMono Nerd Font", bigFont: "JetBrainsMono Nerd Font" } }
];

function ok(key, v) {
    if (!Object.keys(START).includes(key)) return false;
    if (key === "actionKey") return Action.okKey(v);
    if (key === "actionTap" || key === "actionHold") return Action.okDo(v);
    if (key === "pieces") return Pieces.ok(v);
    if (THEMES.includes(key)) return typeof v === "string" && /^[a-z0-9-]{1,48}$/.test(v);
    if (FONTS.includes(key)) return typeof v === "string" && /^[^\s\x00-\x1f"<>\\/;][^\x00-\x1f"<>\\/;]{0,63}$/.test(v);
    if (APPS.includes(key)) return Array.isArray(v) && v.length <= 40 && v.every(a => typeof a === "string" && /^[\w][\w.+ -]{0,99}$/.test(a));
    return LISTS[key] ? LISTS[key].includes(v) : typeof v === "boolean";
}
function same(a, b) { return JSON.stringify(a) === JSON.stringify(b) }
// only known settings with a value they can have
function clean(j) {
    const out = {};
    if (j && typeof j === "object") for (const k of Object.keys(START)) if (Object.keys(j).includes(k) && ok(k, j[k]) && !same(j[k], START[k])) out[k] = j[k];
    return out;
}
function restyle(saved, id) {
    const s = STYLES.find(x => x.id === id);
    if (!s) return saved;
    const out = Object.assign({}, saved);
    for (const k of LOOK) out[k] = k in s.set ? s.set[k] : START[k];
    return clean(out);
}
// the style these settings are, or "" when something was changed by hand
function styleOf(saved) {
    const a = all(saved);
    return (STYLES.find(s => LOOK.every(k => same(a[k], k in s.set ? s.set[k] : START[k]))) || { id: "" }).id;
}
function flip(list, app) { return list.includes(app) ? list.filter(a => a !== app) : [...list, app] }
// which of the two themes belongs to this hour
function period(hour, dayAt, nightAt) { return hour >= dayAt && hour < nightAt ? "day" : "night" }
function all(saved) { return Object.assign({}, START, clean(saved)) }
function changed(saved, key, v) { return ok(key, v) ? clean(Object.assign({}, saved, { [key]: v })) : saved }
