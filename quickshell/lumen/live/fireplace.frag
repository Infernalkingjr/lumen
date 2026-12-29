#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 res;
    float hour;        // the hands of the clock, in turns
    float minute;
};
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    mat2 r = mat2(0.8, -0.6, 0.6, 0.8);
    for (int i = 0; i < 4; i++) { v += a * noise(p); p = r * p * 2.03 + 11.7; a *= 0.5; }
    return v;
}

// A stone fireplace in a dark room. Everything is lit by the fire.
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float fill(float d) { return smoothstep(0.0012, -0.0012, d); }
vec3 blocks(vec2 p, vec2 size, vec3 a, vec3 b, float gap, float seed) {      // stones in rows
    float row = floor(p.y / size.y); p.x += (mod(row, 2.0) * 0.5 + 0.23 * hash(vec2(row, seed))) * size.x; vec2 id = vec2(floor(p.x / size.x), row), f = (fract(p / size) - 0.5) * size;
    float h = hash(id + seed), d = box(f, size * 0.5 - gap, 0.006); vec3 c = mix(a, b, h) * (0.72 + 0.5 * fbm(p * 26.0 + h * 9.0)); c *= 0.82 + 0.4 * smoothstep(-size.y * 0.5, size.y * 0.5, f.y);
    return mix(vec3(0.02, 0.017, 0.016), c, smoothstep(0.0025, -0.0025, d));
}
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), p = vec2((uv.x - 0.5) * res.x / res.y, uv.y);
    float fl = 0.86 + 0.14 * noise(vec2(time * 2.1, 1.0)) + 0.05 * sin(time * 4.7) * noise(vec2(time, 7.0));
    vec2 heart = vec2(0.0, 0.30); float d = length((p - heart) * vec2(0.82, 1.0));
    vec3 warm = vec3(1.0, 0.50, 0.20);
    float glow = exp(-d * 2.6) * fl;
    // the wall: boards halfway up, plaster over them
    vec3 col = vec3(0.17, 0.155, 0.16) * (0.92 + 0.12 * fbm(p * 14.0));
    if (p.y < 0.52) { float b = fract(p.x * 7.0 + 0.5) - 0.5; col = vec3(0.13, 0.09, 0.07) * (0.8 + 0.35 * fbm(vec2(p.x * 60.0, p.y * 4.0))); col *= 1.0 - 0.6 * smoothstep(0.02, 0.0, abs(b)); }
    col = mix(col, vec3(0.2, 0.135, 0.095) * (0.8 + 0.4 * smoothstep(0.518, 0.535, p.y)), fill(abs(p.y - 0.525) - 0.012));
    col *= vec3(0.10, 0.11, 0.15) + warm * glow * 2.1;
    // floor boards, and the fire in them
    if (p.y < 0.14) {
        float z = 0.14 / (0.155 - p.y), x = p.x * z; vec3 f = vec3(0.16, 0.095, 0.06) * (0.7 + 0.6 * fbm(vec2(x * 40.0, z * 3.0 + floor(x * 5.0) * 7.0))); f *= 1.0 - 0.7 * smoothstep(0.03, 0.0, abs(fract(x * 5.0) - 0.5) * 1.0);
        float r = exp(-abs(p.x) * 3.2) * smoothstep(-0.05, 0.14, p.y); col = f * (vec3(0.07, 0.08, 0.11) + warm * (glow * 1.7 + r * 0.8 * fl));
        // a rug
        vec2 q = vec2(p.x, p.y - 0.045) / vec2(0.50, 0.058); float rd = length(q), a = smoothstep(1.0, 0.985, rd + 0.008 * sin(atan(q.y, q.x) * 180.0));
        vec3 rug = mix(vec3(0.30, 0.09, 0.07), vec3(0.45, 0.33, 0.2), step(0.5, fract(rd * 4.0 + 0.1)) * step(rd, 0.93)); col = mix(col, rug * (0.8 + 0.4 * noise(p * 400.0)) * (vec3(0.10, 0.10, 0.12) + warm * r * 0.95 * fl), a);
    }
    // the chimney and the mantel
    vec2 c = p - vec2(0.0, 0.62); float body = box(c, vec2(0.40, 0.52), 0.004);
    vec3 st = blocks(p + vec2(0.03, 0.0), vec2(0.128, 0.066), vec3(0.34, 0.31, 0.29), vec3(0.50, 0.44, 0.38), 0.0035, 3.0) * (vec3(0.10, 0.11, 0.145) + warm * glow * 1.7 * (0.55 + 0.45 * smoothstep(0.66, 0.5, p.y) + 0.12));
    col = mix(col * (1.0 - 0.5 * smoothstep(0.05, 0.0, body)), st, fill(body) * step(0.1, p.y));
    float hearth = box(p - vec2(0.0, 0.118), vec2(0.47, 0.022), 0.004); col = mix(col, vec3(0.42, 0.38, 0.34) * (0.7 + 0.4 * fbm(p * 30.0)) * (0.12 + warm * (exp(-abs(p.x) * 3.4) * fl * (0.4 + 1.3 * smoothstep(0.12, 0.14, p.y)))), fill(hearth));
    float shelf = box(p - vec2(0.0, 0.665), vec2(0.46, 0.022), 0.005); col *= 1.0 - 0.55 * smoothstep(0.05, 0.0, abs(p.y - 0.625)) * step(abs(p.x), 0.43) * step(p.y, 0.645);
    col = mix(col, vec3(0.30, 0.17, 0.10) * (0.65 + 0.7 * fbm(vec2(p.x * 9.0, p.y * 110.0))) * (0.13 + warm * (0.10 + 1.5 * glow * smoothstep(0.69, 0.64, p.y))), fill(shelf));
    // on the mantel: a candle at each end, books, a clock
    for (int i = 0; i < 3; i++) {
        float x = i == 0 ? -0.38 : i == 1 ? 0.33 : 0.39, h = i == 0 ? 0.075 : i == 1 ? 0.095 : 0.055; vec2 q = p - vec2(x, 0.687 + h * 0.5);
        float cf = 0.85 + 0.15 * noise(vec2(time * 5.0, float(i) * 9.0)); vec2 w = p - vec2(x + 0.0012 * sin(time * 7.0 + float(i)), 0.699 + h); float wd = length(w * vec2(1.0, 0.8));
        col += vec3(1.0, 0.6, 0.25) * 0.11 * cf * exp(-wd * 13.0);
        col = mix(col, mix(vec3(0.62, 0.53, 0.42), vec3(1.0, 0.75, 0.45), smoothstep(-0.2, 0.55, q.y / h)) * 0.62, fill(box(q, vec2(0.0125, h * 0.5), 0.003)));
        float fw = 0.0052 * smoothstep(-0.012, -0.003, w.y) * smoothstep(0.018, 0.0, w.y); col = mix(col, vec3(1.0, 0.86, 0.5), smoothstep(fw, fw * 0.4, abs(w.x)) * step(0.0005, fw));
    }
    for (int i = 0; i < 6; i++) { float fi = float(i), r = hash(vec2(fi, 6.0)), h = 0.062 + 0.034 * r, w = 0.0085 + 0.004 * hash(vec2(fi, 2.0)), x = -0.30 + fi * 0.0245; vec3 b = 0.5 * mix(mix(vec3(0.34, 0.12, 0.1), vec3(0.12, 0.23, 0.25), step(0.35, r)), vec3(0.45, 0.33, 0.14), step(0.7, r));
        vec2 q = p - vec2(x, 0.687 + h * 0.5); b *= 0.75 + 0.5 * smoothstep(w, -w, abs(q.x)); b = mix(b, vec3(0.5, 0.36, 0.17), 0.7 * step(abs(abs(q.y) - h * 0.32), 0.0016)); col = mix(col, b * (0.62 + 0.35 * fl), fill(box(q, vec2(w, h * 0.5), 0.0015))); }
    vec2 k = p - vec2(0.03, 0.735); col = mix(col, vec3(0.16, 0.085, 0.045), fill(min(length(k) - 0.050, box(k + vec2(0.0, 0.035), vec2(0.066, 0.013), 0.004)))); col = mix(col, vec3(0.60, 0.52, 0.40), fill(length(k) - 0.041));
    float ang = atan(k.x, k.y); col = mix(col, vec3(0.1), 0.8 * fill(abs(length(k) - 0.035) - 0.003) * step(0.93, cos(ang * 12.0))); vec2 hs = vec2(sin(hour * 6.2832), cos(hour * 6.2832)), ms = vec2(sin(minute * 6.2832), cos(minute * 6.2832));
    col = mix(col, vec3(0.08), max(fill(box(vec2(k.x * hs.y - k.y * hs.x, dot(k, hs) - 0.010), vec2(0.0018, 0.012), 0.001)), fill(box(vec2(k.x * ms.y - k.y * ms.x, dot(k, ms) - 0.014), vec2(0.0012, 0.017), 0.001))));
    // the opening, with an arch
    vec2 o = p - vec2(0.0, 0.14); float open = p.y > 0.38 ? length(vec2(p.x, (p.y - 0.38) * 1.9)) - 0.255 : max(abs(p.x) - 0.255, 0.14 - p.y);
    float ring = abs(open - 0.028) - 0.026; float ta = atan(p.x, (p.y - 0.38) * 1.9 + 0.04); float seg = p.y > 0.38 ? ta * 4.4 : p.y * 15.0;
    vec3 key = mix(vec3(0.38, 0.33, 0.30), vec3(0.54, 0.46, 0.39), hash(vec2(floor(seg), p.x > 0.0 ? 4.0 : 1.0))) * (0.75 + 0.4 * fbm(p * 30.0)); key *= smoothstep(0.0, 0.05, abs(fract(seg) - 0.5) < 0.47 ? 1.0 : 0.0) * 0.8 + 0.2;
    if (p.y > 0.14) col = mix(col, key * (0.10 + warm * 1.25 * fl * exp(-max(0.0, open) * 14.0)), fill(ring));
    if (open < 0.0) {
        float in_ = fill(open + 0.002); vec2 b = p; b.y *= 1.0;
        vec3 br = blocks(b, vec2(0.074, 0.03), vec3(0.24, 0.10, 0.07), vec3(0.34, 0.15, 0.10), 0.0022, 11.0) * (0.45 + 0.55 * smoothstep(-0.0, -0.09, open));
        float bl = exp(-length((p - vec2(0.0, 0.22)) * vec2(1.0, 0.72)) * 7.5) * fl; vec3 back = br * (0.03 + warm * bl * 4.2); back = mix(back, vec3(0.005), 0.75 * smoothstep(0.32, 0.52, p.y));
        // embers
        float em = fill(p.y - 0.168 - 0.016 * noise(vec2(p.x * 24.0, 1.0)) * smoothstep(0.24, 0.1, abs(p.x))) ; float he = noise(p * 85.0 + vec2(0.0, time * 0.12)) * smoothstep(0.22, 0.02, abs(p.x));
        back = mix(back, mix(vec3(0.05, 0.03, 0.028), vec3(1.0, 0.33, 0.06), smoothstep(0.38, 0.85, he + 0.12 * sin(time * 1.3 + p.x * 40.0))), em);
        // two logs behind, flames, one in front
        for (int i = 0; i < 3; i++) {
            if (i == 2) for (int j = 0; j < 3; j++) {
                float fj = float(j), side = (fj - 1.0) * 0.072; vec2 q = p - vec2(side, 0.178); float top = (j == 1 ? 0.225 : 0.145 + 0.015 * sin(fj * 4.0)) * (0.92 + 0.16 * noise(vec2(time * 1.3, fj * 5.0))), hi = clamp(q.y / top, 0.0, 1.0);
                q.x += (fbm(vec2(q.x * 9.0 + fj * 4.0, q.y * 8.0 - time * 1.25)) - 0.48) * 0.15 * hi;
                float wid = (j == 1 ? 0.078 : 0.056) * pow(1.0 - hi, 0.72) * smoothstep(-0.03, 0.035, q.y) + 0.0004, n = fbm(vec2(q.x * 19.0 + fj * 7.0, q.y * 12.0 - time * 1.9));
                float ins = clamp(1.0 - abs(q.x) / wid, 0.0, 1.0) * step(-0.03, q.y) * step(hi, 0.995), hot = ins * (0.55 + 0.9 * n) - hi * 0.28;
                back = mix(back, vec3(0.90, 0.25, 0.05), 0.92 * smoothstep(0.05, 0.22, hot)); back = mix(back, vec3(1.0, 0.58, 0.13), smoothstep(0.24, 0.48, hot)); back = mix(back, vec3(1.0, 0.91, 0.60), smoothstep(0.52, 0.85, hot));
            }
            float s = i == 0 ? 0.16 : i == 1 ? -0.2 : 0.03; vec2 at = i == 0 ? vec2(-0.03, 0.205) : i == 1 ? vec2(0.035, 0.212) : vec2(0.0, 0.180); vec2 l = mat2(cos(s), -sin(s), sin(s), cos(s)) * (p - at); float hl = i == 2 ? 0.165 : 0.135, r = i == 2 ? 0.0225 : 0.019;
            float ld = box(l, vec2(hl, r), 0.008); vec3 bark = vec3(0.13, 0.075, 0.05) * (0.5 + 1.0 * fbm(vec2(l.x * 22.0, l.y * 130.0))) + vec3(0.95, 0.31, 0.05) * (0.75 * smoothstep(-0.2, 1.0, l.y / r) * smoothstep(hl, hl * 0.3, abs(l.x)) * (0.4 + 0.8 * noise(vec2(l.x * 60.0, time * 0.5))) + 0.5 * smoothstep(0.62, 0.8, noise(vec2(l.x * 38.0, l.y * 90.0) + time * 0.05)));
            vec2 e = l - vec2(hl * (i == 1 ? -1.0 : 1.0), 0.0); float ed = length(e / vec2(0.42, 1.0)) - r; bark = mix(bark, vec3(0.42, 0.24, 0.12) * (0.55 + 0.45 * step(0.5, fract(length(e / vec2(0.42, 1.0)) * 230.0))), fill(ed)); back = mix(back, bark, fill(min(ld, ed)));
        }
        // the iron feet
        for (int i = 0; i < 2; i++) { float x = float(i) * 0.26 - 0.13; vec2 q = p - vec2(x, 0.182); back = mix(back, vec3(0.022, 0.018, 0.018) + warm * 0.10 * fl * smoothstep(0.0, 0.006, abs(q.x)), fill(min(min(box(q, vec2(0.0055, 0.042), 0.002), length(q - vec2(0.0, 0.047)) - 0.0095), box(q + vec2(0.0, 0.036), vec2(0.019, 0.005), 0.002)))); }
        for (int i = 0; i < 16; i++) { float fi = float(i), r = hash(vec2(fi, 1.0)), t = time * (0.16 + 0.12 * r) + r * 17.0, a = fract(t), n = hash(vec2(fi, floor(t))); vec2 at = vec2((n - 0.5) * 0.2 + 0.02 * sin(a * 11.0 + n * 30.0), 0.24 + a * 0.24); back += vec3(1.0, 0.55, 0.2) * smoothstep(0.0024, 0.0008, length(p - at)) * (1.0 - a); }
        col = mix(col, back, in_);
    }
    col *= 1.0 - 0.5 * pow(length((uv - vec2(0.5, 0.42)) * vec2(1.0, 0.95)) * 1.2, 2.2);
    fragColor = vec4(pow(max(col, 0.0), vec3(0.92)), 1.0) * qt_Opacity;
}
