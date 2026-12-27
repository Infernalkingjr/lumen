.pragma library
// Every setting: what it starts as, and what it can be (true/false if there's no list).
const START = { animations: true, textSize: 1, opacity: 1, clock12: false, date: false, workspaces: true, music: true, network: true,
                battery: true, percent: false, popup: 6, low: 15, last: 5, checkUpdates: true,
                autoTheme: false, dayTheme: "catppuccin-latte", nightTheme: "tokyo-night", dayAt: 7, nightAt: 19 };
const LISTS = { textSize: [0.92, 1, 1.12], opacity: [1, 0.85, 0.7], popup: [3, 6, 10, 20], low: [10, 15, 20, 30], last: [3, 5, 8],
                dayAt: [5, 6, 7, 8, 9], nightAt: [17, 18, 19, 20, 21, 22] };
const THEMES = ["dayTheme", "nightTheme"];

function ok(key, v) {
    if (!Object.keys(START).includes(key)) return false;
    if (THEMES.includes(key)) return typeof v === "string" && /^[a-z0-9-]{1,48}$/.test(v);
    return LISTS[key] ? LISTS[key].includes(v) : typeof v === "boolean";
}
// only known settings with a value they can have
function clean(j) {
    const out = {};
    if (j && typeof j === "object") for (const k of Object.keys(START)) if (Object.keys(j).includes(k) && ok(k, j[k]) && j[k] !== START[k]) out[k] = j[k];
    return out;
}
// which of the two themes belongs to this hour
function period(hour, dayAt, nightAt) { return hour >= dayAt && hour < nightAt ? "day" : "night" }
function all(saved) { return Object.assign({}, START, clean(saved)) }
function changed(saved, key, v) { return ok(key, v) ? clean(Object.assign({}, saved, { [key]: v })) : saved }
