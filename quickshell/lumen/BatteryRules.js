.pragma library
// When to warn about the battery. Levels: 0 nothing, 1 calm (15%), 2 stays (5%), unless the settings say otherwise.
const LOW = 15, LAST = 5;

// `was` is the level already warned about, so each warning comes once per time
// on battery. Plugging in starts over. A reading of 0 is one that isn't there yet.
function level(was, s) {
    if (!s.ready || !s.battery) return was;
    if (!s.unplugged) return 0;
    if (!(s.pct > 0)) return was;
    return Math.max(was, s.pct <= (s.last ?? LAST) ? 2 : s.pct <= (s.low ?? LOW) ? 1 : 0);
}
