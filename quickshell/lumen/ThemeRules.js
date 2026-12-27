.pragma library
// Colours for the theme maker: you pick ten, the in-between ones are worked out.
const PICKED = [["bg", "Background"], ["text", "Text"], ["accent", "Accent"], ["accent2", "Second accent"], ["red", "Red"],
                ["yellow", "Yellow"], ["green", "Green"], ["cyan", "Cyan"], ["blue", "Blue"], ["magenta", "Magenta"]];
const ALL = ["bg", "surface", "surface2", "overlay", "text", "subtext", "muted", "accent", "accent2", "red", "green", "yellow", "blue", "magenta", "cyan"];

function hex(s) {   // "#abc", "AABBCC" → "#aabbcc", or ""
    let m = /^#?([0-9a-f]{6}|[0-9a-f]{3})$/i.exec(String(s).trim());
    if (!m) return "";
    m = m[1].toLowerCase();
    return "#" + (m.length === 3 ? m.replace(/./g, c => c + c) : m);
}
function rgb(h) { return [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)) }
function mix(a, b, f) { const x = rgb(a), y = rgb(b); return "#" + x.map((c, i) => Math.round(c + (y[i] - c) * f).toString(16).padStart(2, "0")).join("") }
function lum(h) {
    const [r, g, b] = rgb(h).map(c => (c /= 255) <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4));
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}
function contrast(a, b) { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05) }

// what a new one starts from: a theme from the list, without what makes it that theme
function start(t) { const out = {}; for (const k of ALL) out[k] = hex(t[k]) || "#808080"; return finish(out) }
function finish(t) { t.dark = lum(t.bg) < lum(t.text); t.onAccent = lum(t.accent) > 0.4 ? "#111111" : "#ffffff"; return t }
function change(t, key, value) {
    const out = Object.assign({}, t, { [key]: value });
    if (key === "bg" || key === "text") {
        out.surface = mix(out.bg, out.text, 0.06); out.surface2 = mix(out.bg, out.text, 0.12); out.overlay = mix(out.bg, out.text, 0.24);
        out.subtext = mix(out.text, out.bg, 0.22); out.muted = mix(out.text, out.bg, 0.5);
    }
    return finish(out);
}
function warning(t) {
    return contrast(t.text, t.bg) < 4.5 ? "The text is hard to read on this background" : contrast(t.accent, t.bg) < 2 ? "The accent is hard to see on this background" : "";
}
