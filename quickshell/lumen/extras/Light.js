.pragma library
// How the light is at an hour (with minutes as a fraction): night 0 to 1, and dusk 0 to 1 around the two ends of it
function step(a, b, x) { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
function at(h, day, night) {
    const n = h < 12 ? 1 - step(day - 1.2, day - 0.1, h) : step(night - 0.1, night + 1.2, h);
    const bump = (c, up, down) => step(c - up, c, h) * (1 - step(c, c + down, h));
    return { night: n, dusk: Math.max(bump(day, 1.2, 1.6), bump(night, 2, 1.2)), morning: h < 12 };
}
