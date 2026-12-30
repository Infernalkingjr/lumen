.pragma library
// Colours in OKLCH, where the same lightness looks the same in every hue. L and C 0 to 1, H in degrees
function lch(L, C, H) {
    for (let c = C; ; c -= 0.004) {      // less colour until the screen can show it
        const a = Math.max(0, c) * Math.cos(H * Math.PI / 180), b = Math.max(0, c) * Math.sin(H * Math.PI / 180), l = Math.pow(L + 0.3963377774 * a + 0.2158037573 * b, 3), m = Math.pow(L - 0.1055613458 * a - 0.0638541728 * b, 3), s = Math.pow(L - 0.0894841775 * a - 1.291485548 * b, 3);
        const v = [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s];
        if (c <= 0 || v.every(x => x > -0.0005 && x < 1.0005)) return "#" + v.map(x => { x = Math.max(0, Math.min(1, x)); return Math.round(255 * (x <= 0.0031308 ? 12.92 * x : 1.055 * Math.pow(x, 1 / 2.4) - 0.055)).toString(16).padStart(2, "0") }).join("");
    }
}
function read(hex) {
    const [r, g, b] = [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255).map(x => x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4));
    const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459945 * b), m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b), s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    const A = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, B = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s;
    return { L: 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, C: Math.hypot(A, B), H: (Math.atan2(B, A) * 180 / Math.PI + 360) % 360 };
}
const apart = (a, b) => Math.abs(((a - b) % 360 + 540) % 360 - 180);
// everything else from the background's hue, how colourful it is, and two accents. Red stays red, but leans a little towards the accent
function build(dark, ground, tint, one, two, strong) {
    const at = (h, c) => lch(dark ? 0.76 : 0.53, c, h), lean = h => h + Math.max(-10, Math.min(10, (((one - h) % 360 + 540) % 360 - 180) * 0.12)), c = 0.09 + strong * 0.35;
    const g = (d, l, k) => lch(dark ? d : l, tint * k, ground);
    const t = { bg: g(0.19, 0.965, dark ? 1 : 0.5), surface: g(0.235, 0.935, dark ? 1 : 0.6), surface2: g(0.285, 0.9, dark ? 1.1 : 0.7), overlay: g(0.39, 0.82, 1.2), text: g(0.93, 0.27, 0.8), subtext: g(0.8, 0.42, 1), muted: g(0.6, 0.6, 1.2), accent: at(one, strong), accent2: at(two, strong) };
    for (const [k, h] of [["red", 22], ["yellow", 82], ["green", 145], ["cyan", 200], ["blue", 258], ["magenta", 325]]) t[k] = at(lean(h), c + (k === "red" ? 0.03 : 0));
    return t;
}
function idea(random) {
    const one = random() * 360, far = [28, -28, 60, -60, 120, -120, 180][Math.floor(random() * 7)], ground = random() < 0.6 ? one + (random() - 0.5) * 40 : one + far;
    const tint = 0.004 + random() * 0.03, strong = 0.09 + random() * 0.09;
    return dark => build(dark, ground, tint, one, one + far, strong);
}
// what `magick … histogram:info:-` says: [[how many, "#rrggbb"], …]
function histogram(text) { const out = [], re = /(\d+): \([^)]*\) #([0-9A-Fa-f]{6})/g; let m; while (m = re.exec(text)) out.push([Number(m[1]), "#" + m[2].toLowerCase()]); return out }
// from [[how many, "#rrggbb"], …]: the biggest colours tint the background, the most colourful one that isn't a speck is the accent
function photo(list, dark) {
    const all = list.reduce((a, x) => a + x[0], 0), l = list.map(x => Object.assign(read(x[1]), { n: x[0] / all }));
    let x = 0, y = 0; for (const p of l) { const w = p.n * p.C * (dark ? 1.2 - p.L : 0.2 + p.L); x += w * Math.cos(p.H * Math.PI / 180); y += w * Math.sin(p.H * Math.PI / 180) }
    const best = (ok) => l.filter(p => p.n > 0.004 && p.L > 0.2 && p.C > 0.03 && ok(p)).sort((a, b) => b.C * Math.pow(b.n, 0.22) - a.C * Math.pow(a.n, 0.22))[0], one = best(() => true);
    const grey = Math.min(0.03, l.reduce((a, p) => a + p.n * p.C, 0) * 0.35);
    if (!one) return build(dark, 250, 0.002, 250, 250, 0.012);        // black and white stays that
    const two = best(p => apart(p.H, one.H) > 35);
    return build(dark, (Math.atan2(y, x) * 180 / Math.PI + 360) % 360, grey, one.H, two ? two.H : one.H + 30, Math.max(0.07, Math.min(0.17, one.C)));
}
// a theme with another mood: warm, lively, light and strong, each -1 to 1. 0 everywhere is the theme itself
function mood(t, m) {
    const out = Object.assign({}, t), dark = read(t.bg).L < read(t.text).L, to = m.warm > 0 ? 55 : 250, w = Math.abs(m.warm);
    const grounds = ["bg", "surface", "surface2", "overlay"], words = ["text", "subtext", "muted"], mid = (read(t.bg).L + read(t.text).L) / 2;
    for (const k of [...grounds, ...words, "accent", "accent2", "red", "green", "yellow", "blue", "magenta", "cyan"]) {
        const c = read(t[k]), quiet = grounds.includes(k) || words.includes(k), mark = k.startsWith("accent");
        // towards warm or cold the short way round. Red stays red and green stays green
        let H = c.H, C = c.C, L = c.L;
        if (w > 0) {
            if (quiet) { const x = C * Math.cos(H * Math.PI / 180) * (1 - w) + 0.035 * w * Math.cos(to * Math.PI / 180), y = C * Math.sin(H * Math.PI / 180) * (1 - w) + 0.035 * w * Math.sin(to * Math.PI / 180); C = Math.hypot(x, y); H = (Math.atan2(y, x) * 180 / Math.PI + 360) % 360 }
            else H = (H + (((to - H) % 360 + 540) % 360 - 180) * w * (mark ? 0.75 : 0.14) + 360) % 360;
        }
        C *= m.lively > 0 ? 1 + m.lively * (quiet ? 1.2 : 0.8) : 1 + m.lively * 0.85; if (!quiet && m.lively > 0) C += m.lively * 0.03;
        if (grounds.includes(k)) L += m.light * (dark ? (m.light > 0 ? 0.13 : 0.11) : 0.07);
        else if (!quiet) L += m.light * 0.05;
        L += (L - mid) * m.strong * (quiet ? 0.22 : 0.1);
        out[k] = lch(Math.max(0, Math.min(1, L)), Math.min(0.34, C), H);
    }
    return out;
}
