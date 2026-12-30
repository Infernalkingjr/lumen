.pragma library
.import "ActionRules.js" as Action
// Hyprland's shortcuts: reading what `hyprctl binds` says, and telling whether two are the same key.
const KEY = /^(SUPER \+ )?(CTRL \+ )?(ALT \+ )?(SHIFT \+ )?(code:\d{1,3}|mouse_down|mouse_up|mouse:27\d)$/;
const BITS = [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]];
// the same key can be written as its name or as its number: all of them become the name on a US keyboard
const NAMES = { ESCAPE: "Esc", RETURN: "Enter", TAB: "Tab", SPACE: "Space", BACKSPACE: "Backspace", DELETE: "Delete", INSERT: "Insert", HOME: "Home", END: "End", PAGE_UP: "Page Up", PAGE_DOWN: "Page Down", PRIOR: "Page Up", NEXT: "Page Down",
                PRINT: "Print", PAUSE: "Pause", MENU: "Menu", LEFT: "←", RIGHT: "→", UP: "↑", DOWN: "↓", COMMA: ",", PERIOD: ".", SLASH: "/", MINUS: "-", EQUAL: "=", SEMICOLON: ";", APOSTROPHE: "'", GRAVE: "`", BACKSLASH: "\\", BRACKETLEFT: "[", BRACKETRIGHT: "]",
                CAPS_LOCK: "Caps Lock", MOUSE_DOWN: "Scroll ↓", MOUSE_UP: "Scroll ↑", "MOUSE:272": "Drag", "MOUSE:273": "Right-drag", "MOUSE:274": "Middle button", "MOUSE:275": "Back button", "MOUSE:276": "Forward button" };
function key(k) {
    const m = /^code:(\d+)$/i.exec(k);
    if (m) return Action.name("code:" + m[1]) || "key " + m[1];
    return NAMES[k.toUpperCase()] || (k.length === 1 ? k.toUpperCase() : /^XF86/i.test(k) ? k.slice(4).replace(/([a-z])([A-Z])/g, "$1 $2") : /^F\d+$/i.test(k) ? k.toUpperCase() : k);
}
// "SUPER + code:39" or "SUPER+S" → { mods: 64, key: "S" }
function split(s) {
    const l = String(s).split(/\s*\+\s*/).filter(x => x), k = l.pop() ?? ""; let mods = 0;
    for (const w of l) mods |= (BITS.find(b => b[1] === ({ CONTROL: "CTRL", MOD4: "SUPER", WIN: "SUPER", LOGO: "SUPER", MOD1: "ALT" }[w.toUpperCase()] ?? w.toUpperCase())) ?? [0])[0];
    return { mods, key: key(k) };
}
function id(s) { const k = split(s); return k.mods + " " + k.key }
function name(s) { const k = split(s); return [...BITS.filter(b => k.mods & b[0]).map(b => ({ SUPER: "Super", CTRL: "Ctrl", ALT: "Alt", SHIFT: "Shift" })[b[1]]), k.key].join(" + ") }
function parts(s) { return name(s).split(" + ") }
function ok(s) { return s === "" || (typeof s === "string" && KEY.test(s)) }
// what `hyprctl binds` prints. The JSON it can give leaves the key out when it was bound by its number.
function read(text) {
    const out = [];
    for (const block of ("\n" + text).split(/\n(?=bind\w*\n\t)/)) {
        const v = n => { const m = new RegExp("^\\t" + n + ": ?(.*)$", "m").exec(block); return m ? m[1] : "" };
        if (!/^bind/.test(block.trim())) continue;
        const flags = block.trim().split("\n")[0].slice(4), k = v("key").split(" + ").pop(), mods = +v("modmask");
        if (v("submap") || !k) continue;
        const lua = BITS.filter(b => mods & b[0]).map(b => b[1] + " + ").join("") + k;      // as hl.unbind wants it
        out.push({ key: lua, id: id(lua), desc: v("description"), release: flags.includes("r"), code: v("arg") });
    }
    return out;
}
// What a shortcut can be moved for: Hyprland doesn't say what somebody's own ones do, only what they're called, so it has to be something
// Lumen knows how to do itself. `was` is what it can be called in the list of shortcuts.
const q = s => 'hl.dsp.exec_cmd("qs -c lumen ipc call lumen ' + s + '")', go = d => 'hl.dsp.focus({ direction = "' + d + '" })', swap = d => 'hl.dsp.window.swap({ direction = "' + d + '" })';
const CAN = [
    ["launcher", "Launcher", q("launcher"), []], ["clipboard", "Clipboard history", q("clipboard"), []], ["emoji", "Emoji", q("emoji"), []], ["overview", "Overview", q("overview"), ["overview of every workspace"]], ["scenes", "Scenes", q("scenes"), []], ["ask", "Ask", q("ask"), []],
    ["forum", "Forum and chat", q("forum"), []], ["control", "Control centre", q("control"), ["notification history"]], ["power", "Power menu", q("power"), []], ["apps", "App store", q("studio apps"), []], ["themes", "Themes", q("studio themes"), []], ["walls", "Wallpapers", q("studio walls"), []],
    ["discover", "Discover wallpapers", q("studio discover"), []], ["keylist", "Keybindings", q("studio keys"), []], ["settings", "Settings", q("settings look"), []], ["island", "Hide / show the island", q("island"), []], ["awake", "Toggle stay awake", q("caffeine"), ["toggle stay awake (no idle lock)"]],
    ["capture", "Capture menu", q("menu capture"), []], ["record", "Start / stop screen recording", q("menu record"), []], ["share", "Share", q("menu share"), []], ["remind", "Reminders", q("menu reminder"), ["set reminder"]], ["task", "Add a task", q("menu task"), []], ["focus", "Focus timer", q("menu focus"), []],
    ["notifact", "Open newest notification", q("notifAct"), ["open newest notification's action"]], ["notifoff", "Dismiss newest notification", q("notifDismiss"), []], ["notifclear", "Dismiss all notifications", q("notifClear"), []], ["dnd", "Do not disturb", q("dnd"), []],
    ["hide", "Hide this window", q("hide"), []], ["unhide", "Bring back a hidden window", q("unhide"), []], ["lock", "Lock", 'hl.dsp.exec_cmd("~/.local/bin/lumen-lock || pidof hyprlock || hyprlock")', []],
    ["close", "Close window", "hl.dsp.window.close()", []], ["float", "Float / tile", 'hl.dsp.window.float({ action = "toggle" })', ["toggle window floating/tiling"]], ["full", "Full screen", 'hl.dsp.window.fullscreen({ mode = "fullscreen" })', []], ["wide", "Full width", 'hl.dsp.window.fullscreen({ mode = "maximized" })', []],
    ["split", "Toggle split", 'hl.dsp.layout("togglesplit")', ["toggle window split"]], ["pseudo", "Pseudo-tile", "hl.dsp.window.pseudo()", ["pseudo window"]], ["group", "Group / ungroup", "hl.dsp.group.toggle()", ["toggle window grouping"]],
    ["left", "Focus left", go("l"), ["focus on left window"]], ["right", "Focus right", go("r"), ["focus on right window"]], ["up", "Focus up", go("u"), ["focus on above window"]], ["down", "Focus down", go("d"), ["focus on below window"]],
    ["sleft", "Swap left", swap("l"), ["swap window to the left"]], ["sright", "Swap right", swap("r"), ["swap window to the right"]], ["sup", "Swap up", swap("u"), ["swap window up"]], ["sdown", "Swap down", swap("d"), ["swap window down"]],
    ["next", "Next workspace", 'hl.dsp.focus({ workspace = "m+1" })', []], ["prev", "Previous workspace", 'hl.dsp.focus({ workspace = "m-1" })', []], ["last", "Last workspace", 'hl.dsp.focus({ workspace = "previous_per_monitor" })', ["former workspace"]],
    ["scratch", "Scratchpad", 'hl.dsp.workspace.toggle_special("scratchpad")', ["toggle scratchpad"]]
].map(a => ({ id: a[0], name: a[1], lua: a[2], was: [a[1].toLowerCase()].concat(a[3]) }));
function can(desc) { const d = String(desc).toLowerCase(); return CAN.find(a => a.was.includes(d)) || null }
// what's kept: [{ do, was, key, over }]. was: the key it had, "" for one that's extra. key: "" switches it off. over: the one that had the new key gives it up
function moves(j) {
    const okWas = s => s === "" || (typeof s === "string" && /^((SUPER|CTRL|ALT|SHIFT) \+ )*[\w:]{1,40}$/.test(s));
    return (Array.isArray(j) ? j : []).filter(m => m && CAN.some(a => a.id === m.do) && okWas(m.was) && ok(m.key) && (m.was || m.key)).slice(0, 80).map(m => ({ do: m.do, was: m.was, key: m.key, over: m.over === true }));
}
// two different things on one key
function clashes(all, what) {
    const by = {}; for (const b of all) if (!b.release && what(b) !== "something else" && !/^reveal active window/i.test(what(b))) (by[b.id] = by[b.id] || []).push(what(b));
    return Object.keys(by).map(i => ({ id: i, names: [...new Set(by[i])] })).filter(c => c.names.length > 1);
}
