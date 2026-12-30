.pragma library
.import "../ThemeRules.js" as Rules
// Whole styles: what each one changes besides its drawings (Skin<Name>.qml around the island, Edge<Name>.qml on buttons and cards).
//   font, big   instead of the chosen ones         corners, r   the kind of corners, and how round at most
//   attach      hang from the screen's edge or not  head         room for a title over an open panel
//   hollow      buttons and tiles have no fill      tilt         how crooked the desktop's cards lie
// colours(j): the theme's colours in, the style's out. Only the terminal and the drawing follow the theme.
const STYLES = {
    terminal: { edge: "EdgeTerminal.qml", font: "JetBrainsMono Nerd Font", corners: "square", r: 0, head: 26, hollow: true },
    newspaper: { edge: "EdgeNews.qml", font: "PT Serif", big: "Abril Fatface", corners: "square", r: 0, attach: true, head: 50, hollow: true },
    paper: { edge: "EdgePaper.qml", font: "Google Sans Flex Freeze", big: "Young Serif", corners: "square", r: 3, attach: true, head: 0, tilt: 0.5 },
    drawn: { edge: "EdgeDrawn.qml", font: "Patrick Hand", corners: "square", r: 9, head: 0, hollow: "all" },
    sticker: { edge: "EdgeSticker.qml", font: "Fredoka", corners: "round", attach: false, head: 0, tilt: 1.6 }
};
const ORDER = Object.keys(STYLES);
const SETS = {
    newspaper: { dark: false, bg: "#f1ede2", surface: "#f1ede2", surface2: "#e4dfd1", overlay: "#a8a294", text: "#171512", subtext: "#45413a", muted: "#6f695e", accent: "#171512", accent2: "#8f1d14", onAccent: "#f6f3ea",
        red: "#8f1d14", green: "#2f5a35", yellow: "#7a5a10", blue: "#274b73", magenta: "#6d3560", cyan: "#23606a" },
    paper: { dark: false, bg: "#efe5cf", surface: "#f8f1e1", surface2: "#e5d8bd", overlay: "#bfae8e", text: "#38302a", subtext: "#665a4d", muted: "#8c7e6c", accent: "#bf4f36", accent2: "#2f6d62", onAccent: "#fff8ea",
        red: "#b03426", green: "#4c7a45", yellow: "#b07c1c", blue: "#356a94", magenta: "#8d4a70", cyan: "#2f6d62" },
    sticker: { dark: false, bg: "#ffd84a", surface: "#ffffff", surface2: "#fff3c2", overlay: "#c9a416", text: "#1f1b2d", subtext: "#574f2f", muted: "#85783a", accent: "#e8432e", accent2: "#1f6fe0", onAccent: "#ffffff",
        red: "#d92b2b", green: "#12844f", yellow: "#a86400", blue: "#1f6fe0", magenta: "#c2318c", cyan: "#0b8296" } };
function colours(style, j) {
    if (SETS[style]) return Object.assign({}, j, SETS[style]);
    const dark = j.dark ?? true;
    if (style === "terminal") {
        const bg = dark ? Rules.mix(j.bg, "#000000", 0.62) : Rules.mix(j.bg, "#ffffff", 0.45);
        return Object.assign({}, j, { bg: bg, surface: bg, surface2: Rules.mix(bg, j.text, 0.14), overlay: Rules.mix(bg, j.text, 0.34) });
    }
    if (style === "drawn") {
        // chalk on a board in a dark theme, a pen on paper in a light one
        const base = dark ? { bg: "#25332d", surface: "#25332d", surface2: "#33443c", overlay: "#6f8078", text: "#f0efe4", subtext: "#c3cbc0", muted: "#92a097" }
                          : { bg: "#fbfaf4", surface: "#fbfaf4", surface2: "#eceae0", overlay: "#a9b0c6", text: "#26336f", subtext: "#4c5788", muted: "#7f87a8" };
        const pens = dark ? { accent: "#f6dc83", accent2: "#f2a7ad", onAccent: "#25332d", red: "#f2938f", green: "#a9dba0", yellow: "#f6dc83", blue: "#9fcdea", magenta: "#e0b2e0", cyan: "#9fded6" }
                          : { accent: "#c8372d", accent2: "#26336f", onAccent: "#ffffff", red: "#c8372d", green: "#2f7a43", yellow: "#a06a00", blue: "#2458b8", magenta: "#8d3b8f", cyan: "#1b7480" };
        return Object.assign({}, j, base, pens);
    }
    return j;
}

// ---------- lines that aren't quite straight ----------
// The same place is always the same amount off, so a shape that grows doesn't shiver
function off(i, seed) { const x = Math.sin((i + 1) * 127.1 + seed * 311.7) * 43758.5453; return (x - Math.floor(x)) * 2 - 1 }
const f = n => n.toFixed(1);
// a box by hand: four strokes that miss each other a little at the corners
function box(w, h, seed, much, over) {
    const m = much ?? 1.4, o = over ?? 3, at = (k, s) => off(k, seed + s) * m; let d = "";
    const line = (x0, y0, x1, y1, k) => {
        const flat = Math.abs(x1 - x0) > Math.abs(y1 - y0), long = Math.hypot(x1 - x0, y1 - y0), n = Math.max(1, Math.round(long / 90));
        let px = x0 + at(k, 1), py = y0 + at(k, 2); d += "M" + f(px) + " " + f(py);
        for (let i = 1; i <= n; i++) { const t = i / n, x = x0 + (x1 - x0) * t + (flat ? 0 : at(k * 9 + i, 3)), y = y0 + (y1 - y0) * t + (flat ? at(k * 9 + i, 3) : 0); d += "Q" + f((px + x) / 2 + (flat ? 0 : at(k * 7 + i, 4) * 1.3)) + " " + f((py + y) / 2 + (flat ? at(k * 7 + i, 4) * 1.3 : 0)) + " " + f(x) + " " + f(y); px = x; py = y }
    };
    line(-o, 0, w + o * 0.6, 0, 1); line(w, -o * 0.6, w, h + o, 2); line(w + o * 0.7, h, -o * 0.6, h, 3); line(0, h + o * 0.8, 0, -o * 0.4, 4);
    return d;
}
// strokes that fill it in
function hatch(w, h, seed, gap) {
    let d = ""; const g = gap ?? 6;
    for (let x = g * 0.6, i = 0; x < w + h * 0.6; x += g, i++) {
        const x0 = x + off(i, seed), x1 = x0 - h * 0.6; let a = [x0, 0], b = [x1, h];
        if (x0 > w) a = [w, (x0 - w) / 0.6]; if (x1 < 0) b = [0, x0 / 0.6];
        if (b[1] - a[1] > 2) d += "M" + f(a[0]) + " " + f(a[1] + 1.5) + "L" + f(b[0]) + " " + f(b[1] - 1.5);
    }
    return d;
}
// the lower edge of cut paper, from x = 0 to w at y, and back up at `top`
function cut(w, y, top, seed, much, step) {
    const s = step ?? 46; let d = "M0 " + f(top) + "L0 " + f(y + off(0, seed) * much), i = 1;
    for (let x = s * (0.7 + 0.3 * off(0, seed + 5)); x < w - 8; x += s * (1 + 0.45 * off(i, seed + 5)), i++) d += "L" + f(x) + " " + f(y + off(i, seed) * much);
    return d + "L" + f(w) + " " + f(y + off(999, seed) * much) + "L" + f(w) + " " + f(top) + "Z";
}
