.pragma library
// Where the stars, the sun, the moon and the planets are, for a time and a place. Angles are in degrees.
// The planets and the moon after Paul Schlyter's short way of working them out: right to a few hundredths of a degree, far less than a pixel here.
const R = Math.PI / 180, sin = a => Math.sin(a * R), cos = a => Math.cos(a * R), rev = a => ((a % 360) + 360) % 360, atan2 = (y, x) => Math.atan2(y, x) / R, asin = x => Math.asin(Math.max(-1, Math.min(1, x))) / R;
function days(ms) { return ms / 86400000 + 2440587.5 - 2451543.5 }
function sidereal(ms, lon) { const d = ms / 86400000 + 2440587.5 - 2451545; return rev(280.46061837 + 360.98564736629 * d + lon) }
function toAltAz(ra, dec, lst, lat) { const h = lst - ra; return { alt: asin(sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(h)), az: rev(atan2(-cos(dec) * sin(h), sin(dec) * cos(lat) - cos(dec) * sin(lat) * cos(h))) } }
function fromGalaxy(l, b) { const dn = 27.12825, x = 122.93192 - l; return { ra: rev(192.85948 + atan2(cos(b) * sin(x), sin(b) * cos(dn) - cos(b) * sin(dn) * cos(x))), dec: asin(sin(b) * sin(dn) + cos(b) * cos(dn) * cos(x)) } }
function orbit(N, i, w, a, e, M) {
    M = rev(M); let E = M + e / R * sin(M) * (1 + e * cos(M));
    for (let k = 0; k < 6; k++) E -= (E - e / R * sin(E) - M) / (1 - e * cos(E));
    const xv = a * (cos(E) - e), yv = a * Math.sqrt(1 - e * e) * sin(E), v = atan2(yv, xv), r = Math.hypot(xv, yv), u = v + w;
    return { x: r * (cos(N) * cos(u) - sin(N) * sin(u) * cos(i)), y: r * (sin(N) * cos(u) + cos(N) * sin(u) * cos(i)), z: r * sin(u) * sin(i), r: r, M: M, lon: rev(v + w) };
}
function equator(x, y, z, d) { const o = 23.4393 - 3.563e-7 * d, ye = y * cos(o) - z * sin(o), ze = y * sin(o) + z * cos(o); return { ra: rev(atan2(ye, x)), dec: atan2(ze, Math.hypot(x, ye)) } }
function sun(d) { const o = orbit(0, 0, 282.9404 + 4.70935e-5 * d, 1, 0.016709 - 1.151e-9 * d, 356.0470 + 0.9856002585 * d); return Object.assign(o, equator(o.x, o.y, 0, d)) }
function moon(d) {
    const s = sun(d), N = 125.1228 - 0.0529538083 * d, w = 318.0634 + 0.1643573223 * d, o = orbit(N, 5.1454, w, 60.2666, 0.0549, 115.3654 + 13.0649929509 * d);
    const Ls = rev(s.lon), Lm = rev(N + w + o.M), D = Lm - Ls, F = Lm - N, Ms = s.M, Mm = o.M;
    const lon = atan2(o.y, o.x) - 1.274 * sin(Mm - 2 * D) + 0.658 * sin(2 * D) - 0.186 * sin(Ms) - 0.059 * sin(2 * Mm - 2 * D) - 0.057 * sin(Mm - 2 * D + Ms) + 0.053 * sin(Mm + 2 * D) + 0.046 * sin(2 * D - Ms) + 0.041 * sin(Mm - Ms) - 0.035 * sin(D) - 0.031 * sin(Mm + Ms);
    const lat = atan2(o.z, Math.hypot(o.x, o.y)) - 0.173 * sin(F - 2 * D) - 0.055 * sin(Mm - F - 2 * D) - 0.046 * sin(Mm + F - 2 * D) + 0.033 * sin(F + 2 * D) + 0.017 * sin(2 * Mm + F);
    return Object.assign(equator(cos(lon) * cos(lat), sin(lon) * cos(lat), sin(lat), d), { age: rev(lon - Ls), lit: (1 - cos(rev(lon - Ls))) / 2 });
}
const PLANETS = [["Mercury", 48.3313, 3.24587e-5, 7.0047, 29.1241, 1.01444e-5, 0.387098, 0.205635, 168.6562, 4.0923344368, "#d8cbb8", 0], ["Venus", 76.6799, 2.4659e-5, 3.3946, 54.8910, 1.38374e-5, 0.72333, 0.006773, 48.0052, 1.6021302244, "#fff6dc", -4.2],
    ["Mars", 49.5574, 2.11081e-5, 1.8497, 286.5016, 2.92961e-5, 1.523688, 0.093405, 18.6021, 0.5240207766, "#ffae80", 0], ["Jupiter", 100.4542, 2.76854e-5, 1.303, 273.8777, 1.64505e-5, 5.20256, 0.048498, 19.895, 0.0830853001, "#ffefd2", -2.4],
    ["Saturn", 113.6634, 2.3898e-5, 2.4886, 339.3939, 2.97661e-5, 9.55475, 0.055546, 316.967, 0.0334442282, "#f3dfae", 0.6]];
function planets(d) { const s = sun(d); return PLANETS.map(p => { const o = orbit(p[1] + p[2] * d, p[3], p[4] + p[5] * d, p[6], p[7], p[8] + p[9] * d); return Object.assign(equator(o.x + s.x, o.y + s.y, o.z, d), { name: p[0], colour: p[10], mag: p[11] }) }) }
// the colour of a star from its B-V
function colour(bv) { return bv < 0 ? "#b9ccff" : bv < 2 ? "#d3deff" : bv < 5 ? "#f6f6ff" : bv < 8 ? "#fff4e2" : bv < 12 ? "#ffe0b6" : "#ffc48e" }
