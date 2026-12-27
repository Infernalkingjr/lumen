.pragma library
// The smooth way between two views (van Wijk and Nuij, 2003): out, across and in again in one move.
// A view is [x, y, w]: its middle and how wide it is.
function path(a, b) {
    const R = 1.25, R2 = R * R, dx = b[0] - a[0], dy = b[1] - a[1], d2 = dx * dx + dy * dy, w0 = a[2], w1 = b[2];
    let S, at;
    if (d2 < 1e-12 * w0 * w0 || d2 < 1e-24) {
        S = Math.abs(Math.log(w1 / w0)) / R;
        const k = w1 < w0 ? -1 : 1;
        at = s => [a[0] + s / (S || 1) * dx, a[1] + s / (S || 1) * dy, w0 * Math.exp(k * R * s)];
    } else {
        const d = Math.sqrt(d2), b0 = (w1 * w1 - w0 * w0 + R2 * R2 * d2) / (2 * w0 * R2 * d), b1 = (w1 * w1 - w0 * w0 - R2 * R2 * d2) / (2 * w1 * R2 * d);
        const r = q => q > 1e7 ? -Math.log(2 * q) : Math.log(Math.sqrt(q * q + 1) - q), r0 = r(b0), r1 = r(b1);
        S = (r1 - r0) / R;
        at = s => {
            const u = w0 / (R2 * d) * (Math.cosh(r0) * Math.tanh(R * s + r0) - Math.sinh(r0));
            return [a[0] + u * dx, a[1] + u * dy, w0 * Math.cosh(r0) / Math.cosh(R * s + r0)];
        };
    }
    return { length: Math.abs(S), at: t => t >= 1 ? b.slice() : at(t * S) };
}
function ease(t) { return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2 }
