.pragma library
.import "../ThemeRules.js" as Rules
.import "styles.js" as Styles
.import "palette.js" as Palette
// What some extras do to a theme's colours on their way in. The theme's file stays as it is.
const W98 = { dark: false, bg: "#c3c3c3", surface: "#c3c3c3", surface2: "#d6d6d6", overlay: "#868686", text: "#000000", subtext: "#303030", muted: "#6b6b6b", accent: "#000080", accent2: "#1084d0", onAccent: "#ffffff",
    red: "#a80000", green: "#006b00", yellow: "#7a5c00", blue: "#0000a8", magenta: "#800080", cyan: "#006f6f" };
// good, bad and careful differ in how light they are too, not only in colour (after Okabe and Ito)
const BLIND = {
    red: { true: { red: "#f0763a", green: "#62b6f2", yellow: "#f5e663", cyan: "#a9dcf7", blue: "#3f8fd6", magenta: "#dba3c6" }, false: { red: "#b84a00", green: "#0063a3", yellow: "#8a7400", cyan: "#2f86b8", blue: "#004f8a", magenta: "#9c4f7d" } },
    blue: { true: { red: "#ff5a68", green: "#39d6b8", yellow: "#ffc2c9", cyan: "#7fe3d4", blue: "#2fa3a8", magenta: "#e87fa0" }, false: { red: "#b3001e", green: "#00735f", yellow: "#a8566b", cyan: "#008577", blue: "#005f66", magenta: "#8f2f52" } } };
function away(c, bg, to, most) { let f = 0; while (Rules.contrast(c, bg) < most && f < 1) c = Rules.mix(c, to, f += 0.1); return c }    // c, moved to `to` until it can be read
function on(c) { return Rules.lum(c) > 0.3 ? "#111111" : "#ffffff" }
// what the light does to colours at an hour: [what they lean to, how much]. Nothing in the middle of the day
const LIGHT = [[0, "#ff9a5c", 0.75], [4.5, "#ff9a5c", 0.7], [6.5, "#ff9fb0", 0.7], [8.5, "#ffe0b8", 0.35], [11, "#ffffff", 0], [15.5, "#ffffff", 0], [18, "#ffc070", 0.5], [20, "#ff8f5a", 0.85], [22, "#ff9a5c", 0.8], [24, "#ff9a5c", 0.75]];
function light(hour) { let i = 0; while (i < LIGHT.length - 2 && hour >= LIGHT[i + 1][0]) i++; const a = LIGHT[i], b = LIGHT[i + 1], f = (hour - a[0]) / (b[0] - a[0]); return [Rules.mix(a[1], b[1], f), a[2] + (b[2] - a[2]) * f] }
function wear(j, o) {
    if (!o.win98 && !o.style && !o.blind && !o.contrast && !o.space && !(o.sun >= 0) && !(o.album && o.album.length)) return j;
    let t = Object.assign({}, j);
    for (const k of Rules.ALL) t[k] = Rules.hex(t[k]) || "#808080";
    if (o.album && o.album.length && !o.win98) {
        const p = Palette.photo(o.album, t.dark ?? true);
        for (const k of o.ground ? Rules.ALL : ["accent", "accent2"]) t[k] = p[k];
        t.onAccent = on(t.accent);
    }
    if (o.sun >= 0 && !o.win98) {
        const [c, f] = light(o.sun / 10);
        for (const k of ["accent", "accent2", "blue", "cyan", "magenta"]) t[k] = Rules.mix(t[k], c, f * 0.42);
        for (const k of ["bg", "surface", "surface2", "overlay"]) t[k] = Rules.mix(t[k], c, f * ((t.dark ?? true) ? 0.045 : 0.16));
        for (const k of ["text", "subtext", "muted"]) t[k] = Rules.mix(t[k], c, f * ((t.dark ?? true) ? 0.14 : 0));
        t.onAccent = on(t.accent);
    }
    if (o.win98) t = Object.assign(t, W98);
    if (o.style) t = Styles.colours(o.style, t);
    const dark = t.dark ?? true;
    if (o.space > 0 && !o.win98) {
        // the theme's own colours, without ones that look the same
        const far = (a, b) => { const x = Rules.rgb(a), y = Rules.rgb(b); return Math.hypot(x[0] - y[0], x[1] - y[1], x[2] - y[2]) > 48 };
        const l = [];
        for (const k of ["accent", "green", "yellow", "magenta", "cyan", "red", "accent2", "blue"]) if (l.every(c => far(c, t[k]))) l.push(t[k]);
        t.accent = l[(o.space - 1) % l.length]; t.accent2 = l[o.space % l.length]; t.onAccent = on(t.accent);
    }
    if (o.blind && BLIND[o.blind]) Object.assign(t, BLIND[o.blind][dark]);
    if (o.contrast) {
        const bg = dark ? "#000000" : "#ffffff", ink = dark ? "#ffffff" : "#000000";
        Object.assign(t, { bg: bg, text: ink, surface: Rules.mix(bg, ink, 0.09), surface2: Rules.mix(bg, ink, 0.18), overlay: Rules.mix(bg, ink, 0.42), subtext: Rules.mix(ink, bg, 0.12), muted: Rules.mix(ink, bg, 0.34) });
        for (const k of ["accent", "accent2", "red", "green", "yellow", "blue", "magenta", "cyan"]) t[k] = away(t[k], bg, ink, 7);
        t.onAccent = on(t.accent);
    }
    return t;
}
