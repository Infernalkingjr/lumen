.pragma library
// The action button: one key, and what a tap and a hold of it do. Kept in the settings as "mute", "app:firefox", "scene:School" or "run:some command".
const KEY = /^(SUPER \+ )?(CTRL \+ )?(ALT \+ )?(SHIFT \+ )?code:(\d{1,3})$/;
const COPILOT = "SUPER + SHIFT + code:201";
const HOLD = 400;       // ms, from here on it's a hold
const LIST = [
    { id: "", name: "Nothing", icon: "block" },
    { id: "app", name: "Open an app", icon: "apps", more: true }, { id: "scene", name: "Scene", icon: "layers", more: true },
    { id: "shot", name: "Screenshot", icon: "screenshot_region" }, { id: "draw", name: "Screenshot to draw on", icon: "draw" }, { id: "record", name: "Record", icon: "screen_record" }, { id: "replay", name: "Save the last seconds", icon: "replay" },
    { id: "focus", name: "Focus timer", icon: "timer" }, { id: "mute", name: "Mute", icon: "volume_off" }, { id: "mic", name: "Mute microphone", icon: "mic_off" }, { id: "dnd", name: "Do not disturb", icon: "notifications_off" },
    { id: "ask", name: "Ask", icon: "auto_awesome" }, { id: "forum", name: "Forum chat", icon: "forum" }, { id: "board", name: "Drawing board", icon: "gesture" },
    { id: "run", name: "Own command", icon: "terminal", more: true },
    // only where an extra asks what to do, not on the action button's page
    { id: "launcher", name: "Launcher", icon: "search", own: true }, { id: "overview", name: "Overview", icon: "grid_view", own: true }, { id: "control", name: "Control centre", icon: "tune", own: true },
    { id: "scenes", name: "Pick a scene", icon: "layers", own: true }, { id: "lock", name: "Lock", icon: "lock", own: true }, { id: "hide", name: "Hide this window", icon: "visibility_off", own: true }, { id: "close", name: "Close this window", icon: "close", own: true },
    { id: "full", name: "Full screen", icon: "fullscreen", own: true }, { id: "next", name: "Next workspace", icon: "arrow_forward", own: true }, { id: "prev", name: "Previous workspace", icon: "arrow_back", own: true },
    // and these belong to an extra: they're there while it's on
    { id: "grid", name: "All apps", icon: "apps", own: true, extra: "appgrid" }, { id: "pin", name: "Pin this window on top", icon: "push_pin", own: true, extra: "pin" }, { id: "pip", name: "This window in the corner", icon: "picture_in_picture_alt", own: true, extra: "pip" },
    { id: "reopen", name: "Open the last closed window", icon: "undo", own: true, extra: "reopen" }, { id: "centre", name: "This window in the middle", icon: "center_focus_strong", own: true, extra: "centre" }, { id: "peek", name: "Show the desktop", icon: "desktop_windows", own: true, extra: "peek" },
    { id: "mark", name: "Mark this window", icon: "bookmark", own: true, extra: "mark" }, { id: "jump", name: "Go to the marked window", icon: "bookmark_star", own: true, extra: "mark" }, { id: "wheel", name: "Round menu", icon: "data_usage", own: true, extra: "wheel" }, { id: "sheet", name: "All shortcuts", icon: "keyboard", own: true, extra: "sheet" }
];
function part(v) { const i = v.indexOf(":"); return i < 0 ? { id: v, arg: "" } : { id: v.slice(0, i), arg: v.slice(i + 1) } }
function okKey(v) { if (v === "") return true; if (typeof v !== "string") return false; const m = KEY.exec(v); return !!m && +m[5] > 8 && +m[5] < 256 }
function okDo(v) {
    if (typeof v !== "string") return false;
    const p = part(v), a = LIST.find(x => x.id === p.id);
    if (!a) return false;
    if (!a.more) return v === a.id;
    if (v === a.id || p.arg.length > (p.id === "run" ? 400 : 100) || /[\x00-\x1f\x7f]/.test(p.arg)) return false;
    return p.id !== "app" || p.arg === "" || /^\w[\w.+ -]*$/.test(p.arg);
}
// A pressed key as Hyprland writes it. "" for one that can't be it: a modifier by itself, or a key that's needed for typing.
// mods: { meta, ctrl, alt, shift }, kind: "type" | "free" | "mod"
function key(code, mods, kind) {
    if (kind === "mod" || !(code > 8 && code < 256)) return "";
    if (kind === "type" && !mods.meta && !mods.ctrl && !mods.alt) return "";
    return (mods.meta ? "SUPER + " : "") + (mods.ctrl ? "CTRL + " : "") + (mods.alt ? "ALT + " : "") + (mods.shift ? "SHIFT + " : "") + "code:" + code;
}
const ROWS = [[10, "1234567890-="], [24, "QWERTYUIOP[]"], [38, "ASDFGHJKL;'`"], [51, "\\ZXCVBNM,./"]];
const NAMED = { 9: "Esc", 22: "Backspace", 23: "Tab", 36: "Enter", 65: "Space", 66: "Caps Lock", 77: "Num Lock", 78: "Scroll Lock", 95: "F11", 96: "F12", 107: "Print", 110: "Home", 111: "↑", 112: "Page Up", 113: "←", 114: "→", 115: "End",
                116: "↓", 117: "Page Down", 118: "Insert", 119: "Delete", 127: "Pause", 135: "Menu" };
function name(v) {
    if (v === COPILOT) return "Copilot key";
    const m = KEY.exec(v); if (!m) return "";
    const c = +m[5]; let k = NAMED[c] || (c >= 67 && c <= 76 ? "F" + (c - 66) : c >= 191 && c <= 202 ? "F" + (c - 178) : "");
    for (const [from, s] of ROWS) if (!k && c >= from && c < from + s.length) k = s[c - from];
    return (m[1] ? "Super + " : "") + (m[2] ? "Ctrl + " : "") + (m[3] ? "Alt + " : "") + (m[4] ? "Shift + " : "") + (k || "key " + c);
}
