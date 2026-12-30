#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 res;
    float night;       // 0 day, 1 night
    float dusk;        // around sunset and sunrise
    float awake;       // how many windows have a light on, 0 to 1
    vec2 part;         // which part of the picture this is: where it starts from the top, and how much of it
};
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p = p * 2.03 + 11.7; a *= 0.5; } return v; }

// A city across a river. Windows go on one by one in the evening, and off again late at night.
const float SHORE = 0.30;
vec3 sky(vec2 p) {
    float y = clamp((p.y - SHORE) / (1.0 - SHORE), 0.0, 1.0);
    vec3 day = mix(vec3(0.80, 0.88, 0.90), vec3(0.36, 0.60, 0.78), pow(y, 0.7));
    vec3 set = mix(mix(vec3(0.98, 0.62, 0.36), vec3(0.93, 0.74, 0.60), smoothstep(0.0, 0.35, y)), vec3(0.25, 0.42, 0.58), smoothstep(0.25, 1.0, y));
    vec3 dark = mix(vec3(0.085, 0.13, 0.19), vec3(0.018, 0.034, 0.065), pow(y, 0.6));
    vec3 c = mix(mix(day, set, dusk), dark, night);
    float cl = smoothstep(0.52, 0.80, fbm(vec2(p.x * 1.5 + time * 0.004, p.y * 5.5 + 3.0))) * smoothstep(0.02, 0.3, y);
    c = mix(c, mix(mix(vec3(0.97), vec3(1.0, 0.76, 0.62), dusk), vec3(0.075, 0.10, 0.145), night), cl * mix(0.65, 0.5, night));
    if (night > 0.05) {
        vec2 g = p * 74.0, id = floor(g); float h = hash(id + 3.1);
        vec2 o = vec2(hash(id + 7.0), hash(id + 13.0)) * 0.7 + 0.15;
        c += step(0.93, h) * smoothstep(0.09, 0.0, length(fract(g) - o)) * (0.35 + 0.4 * hash(id + 21.0)) * night * (1.0 - cl) * smoothstep(0.1, 0.6, y);
    }
    vec2 m = p - vec2(0.42, 0.80); float d = length(m);     // moon
    float moon = smoothstep(0.034, 0.032, d) * (1.0 - smoothstep(0.036, 0.034, length(m - vec2(0.013, 0.008))));
    return mix(c, vec3(0.93, 0.92, 0.84), moon * night);
}
// one row of houses. Gives their colour, and in a how much they hide of what's behind
vec4 row(vec2 p, float seed, float wide, float low, float high, vec3 wall, float win, float haze) {
    vec4 r = vec4(0.0);
    float id = floor(p.x / wide), h1 = hash(vec2(id, seed)), h2 = hash(vec2(id, seed + 5.0)), h3 = hash(vec2(id, seed + 9.0));
    float mid = exp(-pow(((id + 0.5) * wide - 0.08) * 1.35, 2.0));                 // higher in the middle of town
    float top = SHORE + low + (high - low) * h1 * mix(0.45, 1.0, mid);
    float x = p.x - (id + 0.5) * wide, w = wide * (0.40 + 0.10 * h2);
    float set = SHORE + (top - SHORE) * (0.62 + 0.2 * h3);           // some get narrower higher up
    if (h3 > 0.55 && p.y > set) w *= 0.66;
    float body = step(abs(x), w) * step(p.y, top);
    // what's on the roofs: a mast, a slope, a water tank
    float roof = 0.0;
    if (h2 > 0.72) roof = step(abs(x), 0.0012) * step(p.y, top + 0.055);
    else if (h2 > 0.52) roof = step(p.y, top + (w - abs(x)) * 0.55) * step(abs(x), w) * step(top - 0.001, p.y);
    else if (h2 > 0.36) roof = step(abs(x - w * 0.35), 0.0085) * step(p.y, top + 0.022) * step(top + 0.006, p.y) + step(abs(abs(x - w * 0.35) - 0.0065), 0.0008) * step(p.y, top + 0.008);
    float a = clamp(body + roof * step(top - 0.002, p.y), 0.0, 1.0);
    if (a < 0.5) return r;
    float lit = 0.5 + 0.5 * smoothstep(-w, w, -x);
    vec3 c = wall * (0.80 + 0.32 * h1) * mix(0.84, 1.12, lit);
    c = mix(c, c * vec3(1.18, 0.92, 0.76), dusk * (1.0 - night) * lit);
    if (body > 0.5) {
        vec2 cell = vec2(win * (0.8 + 0.5 * h2), win * (1.25 + 0.5 * h3)), q = vec2(x + w, top - 0.010 - p.y);
        vec2 wi = floor(q / cell), f = fract(q / cell);
        float edge = step(cell.x * 0.35, w - abs(x)), in_ = step(0.22, f.x) * step(f.x, 0.78) * step(0.24, f.y) * step(f.y, 0.76) * edge * step(0.0, q.y) * step(SHORE + 0.012, p.y);
        float when = hash(wi + vec2(id * 3.7, seed)), slow = floor(time / 9.0 + when * 17.0);          // now and then one goes on or off
        float turn = hash(vec2(when * 91.0, slow)); when = turn > 0.9 ? fract(when + turn) : when;
        float on = step(when, awake * (0.35 + 0.5 * h3));
        vec3 warm = mix(vec3(1.0, 0.76, 0.42), hash(wi + 31.0 + id) > 0.8 ? vec3(0.78, 0.90, 0.95) : vec3(1.0, 0.86, 0.62), hash(wi + 17.0));
        vec3 glass = mix(c * 0.74 + vec3(0.02, 0.04, 0.05), sky(vec2(p.x, 0.8)) * 0.6, 0.25 * (1.0 - night));
        c = mix(c, glass, in_ * 0.8);
        c = mix(c, warm * (0.72 + 0.28 * hash(wi + 41.0)), in_ * on * max(night, dusk * 0.8));
    }
    c = mix(c, sky(vec2(p.x, SHORE + 0.1)), haze);
    if (h2 > 0.88 && night > 0.3) { float b = 0.5 + 0.5 * sin(time * 1.9 + h1 * 40.0); c += vec3(0.9, 0.12, 0.08) * smoothstep(0.0045, 0.0, length(vec2(x, p.y - top - 0.053))) * b * 3.0; }
    return vec4(c, 1.0);
}
vec3 town(vec2 p, bool all) {
    vec3 c = sky(p);
    vec3 wall = mix(mix(vec3(0.55, 0.62, 0.66), vec3(0.42, 0.40, 0.44), dusk), vec3(0.040, 0.062, 0.090), night);
    vec4 r = row(p + vec2(0.31, 0.0), 11.0, 0.083, 0.16, 0.50, wall, 0.0072, mix(0.55, 0.42, night)); c = mix(c, r.rgb, r.a);
    r = row(p, 23.0, 0.108, 0.10, 0.38, wall * vec3(0.93, 0.86, 0.80), 0.0098, mix(0.25, 0.16, night)); c = mix(c, r.rgb, r.a);
    r = row(p + vec2(0.17, 0.0), 47.0, 0.142, 0.045, 0.17, wall * vec3(0.92, 0.72, 0.62), 0.0135, 0.0); c = mix(c, r.rgb, r.a);
    // trees along the quay, and lamps between them
    float t = SHORE + 0.012 + 0.020 * noise(vec2(p.x * 26.0, 2.0)) + 0.010 * noise(vec2(p.x * 90.0, 5.0));
    c = mix(c, mix(mix(vec3(0.20, 0.33, 0.24), vec3(0.20, 0.20, 0.16), dusk), vec3(0.020, 0.036, 0.036), night), step(p.y, t));
    float lx = (fract(p.x * 9.0) - 0.5) / 9.0; vec2 lp = vec2(lx, p.y - SHORE - 0.030);
    c = mix(c, vec3(0.05), step(abs(lx), 0.0007) * step(p.y, SHORE + 0.028) * 0.8);
    float on = max(night, dusk * 0.7);
    c += vec3(1.0, 0.72, 0.38) * (smoothstep(0.0042, 0.002, length(lp)) + 0.16 * exp(-length(lp) * 70.0)) * on;
    return c;
}
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - part.x - qt_TexCoord0.y * part.y), p = vec2((uv.x - 0.5) * res.x / res.y, uv.y);
    vec3 col;
    if (p.y > SHORE) {
        col = town(p, true);
    } else {
        // the river: the city upside down, pulled apart by the waves
        float d = SHORE - p.y, far = d / SHORE;
        float w = (noise(vec2(p.x * 7.0 + time * 0.10, d * 130.0 / (0.25 + far) - time * 0.5)) - 0.5);
        vec2 q = vec2(p.x + w * (0.006 + 0.034 * far), SHORE + d * 1.18 + abs(w) * 0.05 * far + 0.004);
        col = town(q, false);
        vec3 deep = mix(mix(vec3(0.20, 0.36, 0.42), vec3(0.24, 0.24, 0.30), dusk), vec3(0.012, 0.024, 0.040), night);
        col = mix(col, deep, 0.34 + 0.40 * far) * (0.93 + 0.14 * w);
        col *= 1.0 - 0.6 * smoothstep(0.006, 0.0, d);                 // the wall of the quay
        // a boat going by, very slowly
        float bx = mod(time * 0.011 + 0.4, 2.6) - 1.3; vec2 b = p - vec2(bx, 0.165 + 0.0012 * sin(time * 1.1));
        float hull = step(abs(b.x), 0.060 - 0.35 * max(0.0, -b.y)) * step(-0.018, b.y) * step(b.y, 0.0), cab = step(abs(b.x + 0.010), 0.034) * step(0.0, b.y) * step(b.y, 0.016), ro = step(abs(b.x + 0.010), 0.038) * step(0.016, b.y) * step(b.y, 0.019);
        vec3 bc = mix(vec3(0.72, 0.24, 0.18), vec3(0.075, 0.045, 0.05), night), cc = mix(vec3(0.93, 0.91, 0.86), vec3(0.11, 0.12, 0.14), night);
        col = mix(col, bc, hull); col = mix(col, cc, cab); col = mix(col, bc * 0.8, ro);
        float wn = cab * step(0.25, fract((b.x + 0.044) * 74.0)) * step(0.004, b.y) * step(b.y, 0.012);
        col = mix(col, mix(vec3(0.35, 0.45, 0.50), vec3(1.0, 0.80, 0.48), max(night, dusk)), wn);
        col += vec3(1.0, 0.70, 0.36) * 0.12 * max(night, dusk * 0.5) * exp(-abs(b.x) * 26.0) * smoothstep(0.0, -0.02, b.y) * smoothstep(-0.10, -0.02, b.y) * (0.6 + w);
    }
    col *= 1.0 - 0.18 * pow(length((uv - 0.5) * vec2(0.9, 0.8)) * 1.3, 3.0);
    col += (hash(floor(uv * res) + 0.5) - 0.5) / 200.0;
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
