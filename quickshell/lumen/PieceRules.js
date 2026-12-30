.pragma library
// The pieces of the closed island. The setting is a list of these, in order; an empty list is the island as it has always been.
const LIST = [
    { id: "workspaces", name: "Workspaces", icon: "more_horiz" },
    { id: "clock", name: "Clock", icon: "schedule" },
    { id: "day", name: "Day", icon: "today" },
    { id: "date", name: "Date", icon: "calendar_today" },
    { id: "cover", name: "Cover", icon: "album" },
    { id: "title", name: "Song", icon: "music_note" },
    { id: "wave", name: "Music bars", icon: "graphic_eq" },
    { id: "network", name: "Network", icon: "wifi" },
    { id: "wifi", name: "Wi-Fi name", icon: "wifi_find" },
    { id: "speed", name: "Net speed", icon: "swap_vert" },
    { id: "volume", name: "Volume", icon: "volume_up" },
    { id: "brightness", name: "Brightness", icon: "light_mode" },
    { id: "battery", name: "Battery", icon: "battery_full" },
    { id: "percent", name: "Battery %", icon: "percent" },
    { id: "gear", name: "Mouse and headphones", icon: "headphones" },
    { id: "weather", name: "Weather", icon: "partly_cloudy_day" },
    { id: "notifs", name: "Notifications", icon: "notifications" },
    { id: "keyboard", name: "Keyboard language", icon: "keyboard" },
    { id: "cpu", name: "Processor", icon: "memory" },
    { id: "mem", name: "Memory", icon: "memory_alt" },
    { id: "temp", name: "Temperature", icon: "thermostat" },
    { id: "gap", name: "Space", icon: "space_bar" }       // the only one that can be there twice
];
const MOST = 20;
function get(id) { return LIST.find(p => p.id === id) || null }
// an extra's piece is "x." and its id. One that isn't in this Lumen just doesn't show
const EXTRA = /^x\.[a-z][a-z0-9]{0,23}$/;
function ok(l) { return Array.isArray(l) && l.length <= MOST && l.every((p, i) => typeof p === "string" && (get(p) !== null || EXTRA.test(p)) && (p === "gap" || l.indexOf(p) === i)) }
// what the settings put on the island, as a list: where changing it starts from
function now(a) {
    if (a.pieces.length) return a.pieces;
    const full = a.info === "full", l = [];
    if (a.workspaces) l.push("workspaces");
    if (a.music) l.push("cover");
    if (a.day && !a.date) l.push("day");
    l.push("clock");
    if (a.date) l.push("date");
    if (a.music) l.push("wave");
    if (a.network && !full) l.push("network");
    if (a.layout) l.push("keyboard");
    if (a.battery && (full || a.info !== "text")) l.push("battery");
    if (a.battery && (full || a.percent)) l.push("percent");
    if (full) { l.push("volume"); if (a.network) l.push("wifi"); l.push("weather", "notifs", "brightness") }
    return l;
}
// put a piece at a place; one that's already there moves
function put(l, id, at, from) {
    const out = l.slice(); let to = Math.max(0, Math.min(at, out.length));
    const was = from >= 0 ? from : id === "gap" ? -1 : out.indexOf(id);
    if (was >= 0) { out.splice(was, 1); if (was < to) to-- }
    out.splice(to, 0, id);
    return ok(out) ? out : l;
}
// the last one stays: an empty list means something else
function take(l, i) { return l.length > 1 ? l.filter((p, n) => n !== i) : l }
// about how wide a piece is, next to the others
function size(id) { return { workspaces: 4, title: 8, date: 3, wifi: 4, speed: 4, cover: 1, network: 1, battery: 1 }[id] ?? 2 }
function long(l) { return l.reduce((n, p) => n + size(p), 0) }
// a camera in the screen: what goes left and right of it. The first space says where, or else both sides get about the same
function sides(l) {
    let i = l.indexOf("gap");
    if (i >= 0) return [l.slice(0, i), l.slice(i + 1)];
    const off = n => Math.abs(long(l.slice(0, n)) - long(l.slice(n)));
    i = 0; for (let n = 1; n <= l.length; n++) if (off(n) <= off(i)) i = n;
    return [l.slice(0, i), l.slice(i)];
}
// MacBooks with a camera in the screen, by their exact size in pixels: [its height, its width with a little room]
const CAMERAS = { "3024x1964": [74, 410], "3456x2234": [74, 410], "2560x1664": [64, 366], "2880x1864": [64, 366] };
function camera(w, h) { return CAMERAS[w + "x" + h] || null }
// the same bar with the camera in the list: the first space is where it is
function around(l) { return l.includes("gap") || l.length >= MOST ? l : [...sides(l)[0], "gap", ...sides(l)[1]] }
// a click adds it at the end. Around a camera: on the side with less on it
function add(l, id, cam) {
    if (!cam || id === "gap") return put(l, id, l.length, -1);
    const all = around(l), [a, b] = sides(all);
    return put(all, id, long(a) < long(b) ? a.length : all.length, -1);
}
function rate(n) { return n < 1000 ? "0K" : n < 1e6 ? Math.round(n / 1000) + "K" : n < 1e7 ? (n / 1e6).toFixed(1) + "M" : n < 1e9 ? Math.round(n / 1e6) + "M" : (n / 1e9).toFixed(1) + "G" }
// all bytes in and out in /proc/net/dev, without what goes through another one anyway (VPNs, containers)
function bytes(text) {
    let down = 0, up = 0;
    for (const line of text.split("\n")) {
        const m = /^\s*([^:\s]+):\s*(.*)$/.exec(line);
        if (!m || /^(lo|docker|veth|br-|virbr|vnet|tun|tap|wg|tailscale|zt|proton|dummy|ifb)/.test(m[1])) continue;
        const n = m[2].trim().split(/\s+/).map(Number); down += n[0] || 0; up += n[8] || 0;
    }
    return [down, up];
}
