.pragma library
// The extra "Arrange the lock screen": where the parts of Lumen's own lock are. { id: { x, y, s, off } }, the middle of it as a part of the screen, and its size.
// The clock is the one with the password in it. It can be moved and be a little smaller or bigger, but it can't be left out, and it's always whole and on top.
// The way to the plain lock screen, Caps Lock and what's wrong with a password aren't in here, so nothing can move or hide those.
const PARTS = [
    { id: "clock", name: "Clock and password", icon: "lock_clock", w: 620, h: 286, x: 0.5, y: 0.43, least: 0.7, most: 1.2, stays: true },
    { id: "words", name: "Lyrics", icon: "lyrics", w: 1250, h: 300, x: 0.5, y: 0.64, least: 0.6, most: 1.2 },
    { id: "song", name: "Song and your line", icon: "music_note", w: 460, h: 118, x: 0.5, y: 0.905, least: 0.6, most: 1.5 },
    { id: "corner", name: "Weather and battery", icon: "battery_5_bar", w: 250, h: 34, x: 0.92, y: 0.044, least: 0.6, most: 1.6 },
    { id: "cards", name: "Cards", icon: "widgets", w: 250, h: 202, x: 0.08, y: 0.121, least: 0.6, most: 1.6 },
    { id: "note", name: "Leave a note", icon: "edit_note", w: 150, h: 34, x: 0.055, y: 0.956, least: 0.6, most: 1.6 }
];
function get(id) { return PARTS.find(p => p.id === id) || null }
function num(v, a, b) { return typeof v === "number" && isFinite(v) && v >= a && v <= b }
function clean(j) {
    const out = {};
    if (j && typeof j === "object" && !Array.isArray(j)) for (const p of PARTS) {
        const w = Object.prototype.hasOwnProperty.call(j, p.id) ? j[p.id] : null, o = {};
        if (!w || typeof w !== "object") continue;
        if (num(w.x, 0, 1) && num(w.y, 0, 1)) { o.x = w.x; o.y = w.y }
        if (num(w.s, p.least, p.most) && w.s !== 1) o.s = w.s;
        if (w.off === true && !p.stays) o.off = true;
        if (Object.keys(o).length) out[p.id] = o;
    }
    return out;
}
// the first edge of something `size` big around `mid`, so that all of it is on a screen of `room`
function edge(mid, size, room, gap) { return size + 2 * gap >= room ? (room - size) / 2 : Math.max(gap, Math.min(room - size - gap, mid - size / 2)) }
