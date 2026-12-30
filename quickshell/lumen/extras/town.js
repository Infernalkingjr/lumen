.pragma library
// The town from Town.qml: what gets built, in which order, and how each thing is drawn. One unit is one pixel; y goes up from the ground a thing stands on.
// A drawer gets p(x, y, w, h, colour), a colour from the palette or "#rrggbb", and lights(x, y, w, h) for windows
const ORDER = ["house", "tree", "tree", "house2", "well", "tree", "house", "bench", "shop", "tree", "lamp", "house3", "tree", "tower", "house2", "lamp", "tree", "bakery", "house", "pond", "tree", "church", "house3", "bench", "house2", "tree", "mill", "house", "lamp", "shop", "tree", "school", "house3", "tree", "house2", "statue", "tree", "station", "house", "bakery", "tree", "house3", "lamp", "library", "house2", "tree", "house", "tower"];
const WIDTH = { house: 26, house2: 30, house3: 24, tree: 14, well: 14, bench: 12, lamp: 6, shop: 34, bakery: 32, tower: 20, pond: 34, church: 36, mill: 32, school: 48, statue: 14, station: 54, library: 44 };
const WALLS = ["#e8d6b4", "#d9b38c", "#c9d3c0", "#e2c2a6", "#b9cad6", "#e6e0d2"], ROOFS = ["#a8483a", "#8a3d3a", "#4f6272", "#7a5a3c", "#5a7358", "#93512f"];
const pick = (l, n) => l[((n % l.length) + l.length) % l.length];
function gable(p, x, y, w, h, c, dark) { for (let i = 0; i < h; i++) { const in_ = Math.floor(i * (w / 2 - 1) / h); p(x + in_, y + i, w - in_ * 2, 1, i % 3 === 2 ? dark : c) } p(x - 1, y, w + 2, 1, dark) }
function shade(c, f) { const v = [1, 3, 5].map(i => Math.max(0, Math.min(255, Math.round(parseInt(c.slice(i, i + 2), 16) * f)))); return "#" + v.map(x => x.toString(16).padStart(2, "0")).join("") }
function body(p, x, w, h, c) { p(x, 0, w, h, c); p(x, 0, 1, h, shade(c, 0.86)); p(x + w - 2, 0, 2, h, shade(c, 0.8)); p(x, 0, w, 2, shade(c, 0.72)) }
function door(p, x, c) { p(x, 0, 5, 9, shade(c, 0.6)); p(x + 1, 0, 3, 8, c); p(x + 3, 4, 1, 1, "#e8c766") }
function win(p, l, x, y, w, h) { p(x - 1, y - 1, w + 2, h + 2, "#f3ecdc"); l(x, y, w, h); if (w > 3) p(x + Math.floor(w / 2), y, 1, h, "#f3ecdc") }
const DRAW = {
    house: (p, l, n) => { const c = pick(WALLS, n), r = pick(ROOFS, n * 3 + 1); body(p, 2, 22, 15, c); gable(p, 1, 15, 24, 11, r, shade(r, 0.82)); p(18, 20, 3, 9, "#8d6b5b"); p(17, 28, 5, 1, "#6f5347"); door(p, 5, pick(ROOFS, n + 2)); win(p, l, 14, 6, 6, 5) },
    house2: (p, l, n) => { const c = pick(WALLS, n + 2), r = pick(ROOFS, n + 4); body(p, 2, 26, 24, c); p(2, 12, 26, 1, shade(c, 0.8)); gable(p, 1, 24, 28, 9, r, shade(r, 0.82)); door(p, 12, pick(ROOFS, n)); win(p, l, 5, 5, 4, 5); win(p, l, 21, 5, 4, 5); win(p, l, 5, 15, 4, 5); win(p, l, 13, 15, 4, 5); win(p, l, 21, 15, 4, 5) },
    house3: (p, l, n) => { const c = pick(WALLS, n + 4), r = pick(ROOFS, n + 1); body(p, 2, 20, 20, c); for (let i = 0; i < 4; i++) p(1 - (i ? 0 : 1), 20 + i, 22 + (i ? 0 : 2), 1, i % 2 ? r : shade(r, 0.82)); door(p, 14, pick(ROOFS, n + 3)); win(p, l, 5, 5, 5, 5); win(p, l, 5, 13, 4, 4); win(p, l, 14, 13, 4, 4); p(4, 3, 7, 1, "#7a5a3c"); p(4, 4, 7, 1, "#5f8d4a") },
    tree: (p, l, n) => { const g = pick([["#4f7f45", "#6a9c56", "#3c6538"], ["#5e8a3e", "#7fa84f", "#476b31"], ["#3f7258", "#569070", "#2f5744"]], n), h = 5 + n % 3; p(6, 0, 3, h + 2, "#6b4a32"); p(8, 0, 1, h + 2, "#553a27"); if (n % 3 === 1) { for (let i = 0; i < 4; i++) { p(2 + i, h + i * 4, 11 - i * 2, 4, i % 2 ? g[0] : g[2]); p(2 + i, h + i * 4 + 3, 7 - i, 1, g[1]) } } else { p(2, h + 2, 11, 9, g[0]); p(1, h + 4, 13, 5, g[0]); p(4, h + 11, 7, 2, g[0]); p(3, h + 8, 5, 3, g[1]); p(1, h + 4, 13, 1, g[2]); p(9, h + 5, 4, 2, g[2]) } },
    well: (p) => { p(3, 0, 8, 6, "#9a9a92"); p(3, 2, 8, 1, "#7d7d76"); p(3, 5, 8, 1, "#b7b7ae"); p(3, 6, 1, 7, "#6b4a32"); p(10, 6, 1, 7, "#6b4a32"); gable(p, 1, 13, 12, 4, "#a8483a", "#8a3d3a"); p(6, 7, 2, 3, "#c0a060") },
    bench: (p) => { p(1, 3, 10, 1, "#8a6040"); p(1, 5, 10, 1, "#a5764f"); p(2, 0, 1, 5, "#3a3f42"); p(9, 0, 1, 5, "#3a3f42") },
    lamp: (p, l) => { p(2, 0, 1, 14, "#30363a"); p(1, 0, 3, 1, "#30363a"); l(1, 14, 3, 3); p(1, 17, 3, 1, "#30363a") },
    shop: (p, l, n) => { const c = pick(WALLS, n + 1); body(p, 1, 32, 20, c); p(0, 20, 34, 2, shade(c, 0.7)); for (let i = 0; i < 8; i++) p(1 + i * 4, 11, 4, 3, i % 2 ? "#f3ecdc" : "#b5473c"); win(p, l, 4, 3, 16, 7); door(p, 25, "#4f6272"); p(9, 15, 15, 4, "#3d4a52"); p(11, 17, 11, 1, "#e8d6b4") },
    bakery: (p, l) => { body(p, 1, 30, 17, "#e2c2a6"); gable(p, 0, 17, 32, 9, "#7a5a3c", "#664a31"); p(5, 20, 4, 11, "#8d6b5b"); p(4, 30, 6, 1, "#6f5347"); for (let i = 0; i < 7; i++) p(2 + i * 4, 10, 4, 3, i % 2 ? "#f3ecdc" : "#d29a3e"); win(p, l, 4, 3, 13, 6); door(p, 22, "#93512f"); p(13, 19, 6, 4, "#d9a55a"); p(14, 20, 4, 1, "#b57d36") },
    tower: (p, l) => { body(p, 4, 12, 40, "#c9c3b4"); for (let y = 5; y < 40; y += 6) p(4, y, 12, 1, "#b0aa9b"); p(3, 40, 14, 3, "#a79f8d"); gable(p, 3, 43, 14, 12, "#4f6272", "#41525f"); l(8, 31, 4, 5); p(7, 30, 6, 1, "#f3ecdc"); l(9, 18, 2, 4); door(p, 7, "#7a5a3c"); p(9, 55, 1, 4, "#30363a"); p(10, 57, 4, 2, "#b5473c") },
    pond: (p) => { p(3, 1, 28, 3, "#5c97ad"); p(6, 0, 22, 5, "#5c97ad"); p(8, 3, 9, 1, "#a9d3dd"); p(19, 1, 6, 1, "#a9d3dd"); p(1, 1, 2, 7, "#5e8a3e"); p(30, 2, 1, 6, "#5e8a3e"); p(32, 1, 1, 8, "#476b31"); p(1, 8, 2, 2, "#7a5a3c"); p(13, 4, 5, 2, "#f3ecdc"); p(17, 6, 2, 2, "#f3ecdc"); p(19, 6, 1, 1, "#d29a3e") },
    church: (p, l) => { body(p, 12, 23, 18, "#e6e0d2"); gable(p, 11, 18, 25, 10, "#5a6470", "#4a535e"); body(p, 1, 12, 32, "#efe9dc"); for (let i = 0; i < 16; i++) p(1 + Math.floor(i * 6 / 16), 32 + i, 12 - Math.floor(i * 6 / 16) * 2, 1, i % 3 ? "#5a6470" : "#4a535e"); p(6, 48, 1, 6, "#c9a64a"); p(5, 51, 3, 1, "#c9a64a"); l(5, 22, 4, 6); door(p, 4, "#7a5a3c"); for (let i = 0; i < 3; i++) l(16 + i * 6, 6, 3, 7) },
    mill: (p, l) => { for (let i = 0; i < 28; i++) { const k = Math.floor(i / 7); p(8 + k, i, 16 - k * 2, 1, i % 7 === 6 ? "#c9b994" : "#e2d4b2"); p(22 - k, i, 2, 1, "#c4b48e") } gable(p, 11, 28, 10, 6, "#7a5a3c", "#664a31"); door(p, 13, "#8a3d3a"); l(14, 15, 4, 4) },      // its sails turn, so Town.qml draws those
    school: (p, l) => { body(p, 1, 46, 20, "#c98d6a"); p(0, 20, 48, 2, "#8c5a42"); body(p, 17, 14, 27, "#d39a78"); gable(p, 16, 27, 16, 7, "#4f6272", "#41525f"); p(21, 22, 6, 6, "#f3ecdc"); p(24, 25, 1, 2, "#30363a"); p(24, 25, 2, 1, "#30363a"); door(p, 19, "#4f6272"); door(p, 24, "#4f6272"); for (const x of [4, 10, 34, 40]) { win(p, l, x, 4, 4, 5); win(p, l, x, 13, 4, 4) } p(23, 34, 1, 8, "#30363a"); p(24, 38, 6, 4, "#5a7358") },
    statue: (p) => { p(2, 0, 10, 3, "#8f8f88"); p(3, 3, 8, 6, "#a8a8a0"); p(9, 3, 2, 6, "#8f8f88"); p(5, 9, 4, 8, "#5d8074"); p(4, 13, 6, 3, "#5d8074"); p(6, 17, 3, 3, "#6d9385"); p(10, 15, 1, 6, "#5d8074") },
    station: (p, l) => { body(p, 6, 42, 17, "#b5674e"); p(4, 17, 46, 3, "#4f6272"); p(0, 12, 54, 2, "#30363a"); for (const x of [1, 15, 37, 51]) p(x, 0, 1, 12, "#30363a"); p(21, 20, 12, 9, "#c97a5e"); gable(p, 20, 29, 14, 5, "#4f6272", "#41525f"); p(24, 22, 6, 6, "#f3ecdc"); p(27, 24, 1, 3, "#30363a"); p(27, 24, 2, 1, "#30363a"); for (const x of [9, 18, 32, 41]) win(p, l, x, 3, 4, 6); door(p, 25, "#30363a") },
    library: (p, l) => { body(p, 2, 40, 21, "#d8d2c2"); p(0, 0, 44, 2, "#b9b2a0"); p(0, 21, 44, 3, "#b9b2a0"); gable(p, 1, 24, 42, 10, "#c4bca8", "#aba38f"); for (let i = 0; i < 6; i++) { p(5 + i * 7, 2, 3, 19, "#eee9dc"); p(7 + i * 7, 2, 1, 19, "#c4bca8") } for (const i of [0, 1, 3, 4]) l(9 + i * 7, 6, 2, 9); p(23, 2, 2, 10, "#7a5a3c") }
};
// where everything stands: from the middle out, on three streets that fill up one after another. `wide` is in pixels
function plan(count, wide) {
    const out = [], ends = [[0, 0], [0, 0], [0, 0]];
    for (let i = 0; i < count; i++) {
        const what = i < ORDER.length ? ORDER[i] : pick(ORDER, (i * 7) % 41 + 3), w = WIDTH[what] + 3;
        let best = null;
        for (let s = 0; s < 3 && !best; s++) { const e = ends[s], left = e[0] <= e[1], from = left ? -e[0] - w : e[1]; if (Math.min(e[0], e[1]) + w < wide / 2 - 4) { best = { what: what, street: s, x: Math.round(from), n: i }; e[left ? 0 : 1] += w } }
        if (!best) break;       // the town is full
        out.push(best);
    }
    return out;
}
