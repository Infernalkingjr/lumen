#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 res;
    float dusk;
    float night;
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

// A seat by the window of a train. Each row of land moves at its own speed.
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float fill(float d) { return smoothstep(0.0012, -0.0012, d); }
vec3 tone(vec3 day, float far) {        // the light it is, and how much air is between
    vec3 c = day; c = mix(c, day * vec3(1.05, 0.62, 0.45) * 0.72, dusk); c = mix(c, day * vec3(0.10, 0.14, 0.25), night);
    vec3 air = mix(mix(vec3(0.72, 0.82, 0.90), vec3(0.93, 0.62, 0.45), dusk), vec3(0.055, 0.075, 0.13), night); return mix(c, air, far);
}
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y); float ar = res.x / res.y; vec2 p = vec2((uv.x - 0.5) * ar, uv.y);
    p.y += 0.0009 * sin(time * 9.0) * noise(vec2(time * 1.4, 2.0));      // it shakes a little
    vec2 w = p - vec2(0.0, 0.57); vec2 hw = vec2(ar * 0.5 - 0.13, 0.335); float win = box(w, hw, 0.075);
    vec3 col = vec3(0.0);
    if (win < 0.004) {
        // sky
        float h = clamp((p.y - 0.42) / 0.5, 0.0, 1.0); vec3 sky = mix(vec3(0.80, 0.89, 0.94), vec3(0.32, 0.56, 0.80), pow(h, 0.8));
        sky = mix(sky, mix(vec3(0.99, 0.66, 0.38), vec3(0.33, 0.30, 0.50), pow(h, 0.65)), dusk); sky = mix(sky, mix(vec3(0.075, 0.10, 0.18), vec3(0.014, 0.022, 0.055), h), night); col = sky;
        if (night > 0.3) { vec2 g = p * 46.0, id = floor(g); float s = hash(id); col += vec3(0.85, 0.9, 1.0) * night * step(0.90, s) * smoothstep(0.11, 0.0, length(fract(g) - 0.5 - (vec2(hash(id + 3.0), hash(id + 7.0)) - 0.5) * 0.6)) * (0.35 + 0.65 * hash(id + 1.0)) * smoothstep(0.5, 0.75, p.y); }
        vec2 sun = vec2(0.33, mix(0.76, 0.52, dusk)); float sd = length(p - sun);
        col += (1.0 - night) * (mix(vec3(1.0, 0.95, 0.8), vec3(1.0, 0.55, 0.25), dusk) * (0.32 * exp(-sd * 5.0)) ); col = mix(col, mix(vec3(1.0, 0.98, 0.9), vec3(1.0, 0.80, 0.52), dusk), (1.0 - night) * smoothstep(0.034, 0.031, sd));
        vec2 mo = p - vec2(0.36, 0.78); float md = max(length(mo) - 0.028, 0.026 - length(mo - vec2(0.013, 0.007))); col = mix(col, vec3(0.94, 0.93, 0.86), night * smoothstep(0.0015, -0.0015, md)); col += night * vec3(0.3, 0.33, 0.4) * 0.25 * exp(-length(mo) * 9.0);
        float cl = fbm(vec2(p.x * 1.6 + time * 0.006, p.y * 5.5)), c2 = smoothstep(0.52, 0.72, cl + 0.12 * noise(vec2(p.x * 9.0 + time * 0.006 * 5.6, p.y * 20.0))) * smoothstep(0.5, 0.62, p.y);
        col = mix(col, mix(mix(vec3(1.0), vec3(1.0, 0.72, 0.58), dusk), vec3(0.10, 0.12, 0.19), night), c2 * 0.72);
        // mountains
        float x = p.x + time * 0.006, m = 0.50 + 0.17 * pow(fbm(vec2(x * 2.2, 3.0)), 1.15) + 0.02 * noise(vec2(x * 17.0, 1.0)); if (p.y < m) { float sn = smoothstep(0.012, 0.02, p.y - 0.565 + 0.03 * noise(vec2(x * 30.0, p.y * 40.0))); vec3 r = mix(vec3(0.36, 0.42, 0.52), vec3(0.92, 0.95, 0.98), sn); r *= 0.82 + 0.3 * smoothstep(0.35, 0.65, noise(vec2(x * 24.0 + p.y * 18.0, 5.0))); col = tone(r, 0.52 + 0.2 * smoothstep(0.58, 0.48, p.y)); }
        x = p.x + time * 0.014; m = 0.475 + 0.085 * fbm(vec2(x * 2.6 + 9.0, 1.0)); if (p.y < m) col = tone(vec3(0.30, 0.44, 0.36) * (0.9 + 0.2 * noise(vec2(x * 60.0, p.y * 90.0))), 0.42);
        // woods
        x = p.x + time * 0.032; float row = 0.0; for (int i = -1; i <= 1; i++) { float c = floor(x * 26.0) + float(i), r = hash(vec2(c, 2.0)), th = 0.035 + 0.045 * r, tx = (c + 0.5 + (r - 0.5) * 0.7) / 26.0, y = (p.y - 0.435 - 0.03 * noise(vec2(tx * 2.4, 4.0))) / th; if (r > 0.18 && y > -2.5 && y < 1.0) { float ww = (1.0 - max(y, 0.0)) * 0.017 * (0.7 + 0.5 * (1.0 - fract(max(y, 0.0) * 5.0))); row = max(row, smoothstep(ww + 0.0015, ww - 0.0015, abs(x - tx))); } }
        float hill = 0.44 + 0.035 * noise(vec2(x * 2.4, 4.0)); col = mix(col, tone(vec3(0.13, 0.27, 0.20), 0.22), max(row, step(p.y, hill)));
        // fields, a few houses
        x = p.x + time * 0.075; m = 0.405 + 0.035 * noise(vec2(x * 1.7, 8.0)); if (p.y < m) { float strip = hash(vec2(floor(x * 1.6 + p.y * 1.5), 3.0)); vec3 f = mix(vec3(0.42, 0.58, 0.26), vec3(0.76, 0.70, 0.36), step(0.6, strip)); f *= 0.93 + 0.1 * sin((x * 150.0 + p.y * 420.0)) * step(0.35, strip); col = tone(f, 0.10); }
        for (int i = -1; i <= 1; i++) { float c = floor(x * 1.1) + float(i), r = hash(vec2(c, 12.0)); if (r < 0.45) continue; float hx = (c + 0.5 + (r - 0.7)) / 1.1, by = 0.40 + 0.035 * noise(vec2(hx * 1.7, 8.0)); vec2 q = vec2(x - hx, p.y - by); float hs = 0.030 + 0.012 * r;
            vec3 wall = tone(mix(vec3(0.90, 0.86, 0.78), vec3(0.72, 0.42, 0.34), step(0.75, r)), 0.06); col = mix(col, wall * (q.x > hs * 0.35 ? 0.8 : 1.0), fill(box(q - vec2(0.0, 0.012), vec2(hs, 0.016), 0.0)));
            col = mix(col, tone(vec3(0.50, 0.24, 0.18), 0.06), fill(max(q.y - 0.052 + max(0.0, abs(q.x) - hs * 0.55) * 1.6, max(0.027 - q.y, abs(q.x) - hs - 0.004)))); vec2 v = vec2(mod(q.x + hs, hs * 0.66) - hs * 0.33, q.y - 0.013); if (abs(q.x) < hs * 0.98) col = mix(col, mix(vec3(0.25, 0.32, 0.38), vec3(1.0, 0.78, 0.38), max(night, dusk * 0.8)), fill(box(v, vec2(0.0042, 0.0052), 0.0))); }
        // close by: grass, bushes, a fence
        x = p.x + time * 0.26; m = 0.325 + 0.02 * noise(vec2(x * 1.3, 6.0)); float bush = 0.0; for (int i = -1; i <= 1; i++) { float c = floor(x * 2.0) + float(i), r = hash(vec2(c, 21.0)); if (r < 0.4) continue; vec2 q = vec2(x - (c + 0.5) / 2.0, p.y - 0.325); float bd = length(q / vec2(0.10 + 0.06 * r, 0.035 + 0.05 * r)) + 0.3 * (fbm(vec2(x, p.y) * 26.0) - 0.5); bush = max(bush, smoothstep(1.03, 0.94, bd)); }
        vec3 bc = vec3(0.17, 0.33, 0.15) * (0.6 + 0.9 * fbm(vec2(x * 30.0, p.y * 34.0))) * (0.75 + 3.2 * max(0.0, p.y - 0.325)); col = mix(col, tone(bc, 0.03), bush);
        float fx = fract(x * 5.0) - 0.5; float fe = max(fill(max(abs(fx) / 5.0 - 0.0032, p.y - 0.367)), max(fill(abs(p.y - 0.357) - 0.0022), fill(abs(p.y - 0.343) - 0.0022))) * step(m - 0.01, p.y); col = mix(col, tone(vec3(0.46, 0.37, 0.28), 0.0), fe * 0.95);
        if (p.y < m) { float z = (m - p.y); vec3 g = vec3(0.32, 0.47, 0.20) * (0.72 + 0.5 * noise(vec2(p.x * 9.0 + time * (2.3 + z * 9.0), p.y * 130.0))); col = tone(g, 0.0); }
        // a pole now and then, and its wires
        float every = 2.9, px = mod(p.x + time * 0.85 + every * 0.5, every) - every * 0.5, sag = 0.030 * (1.0 - pow(1.0 - 2.0 * abs(fract((p.x + time * 0.85) / every + 0.5) - 0.0 - 0.5) - 0.0, 2.0)); float wire = max(fill(abs(p.y - 0.842 + 0.03 - sag * -1.0 - 0.03) - 0.0012), fill(abs(p.y - 0.800 + sag) - 0.0012)); wire = max(fill(abs(p.y - 0.842 + sag) - 0.0012), fill(abs(p.y - 0.800 + sag) - 0.0012));
        vec3 pc = tone(vec3(0.24, 0.20, 0.18), 0.0); col = mix(col, pc, wire * 0.8); float pole = smoothstep(0.011, 0.004, abs(px)); pole = max(pole, smoothstep(0.062, 0.055, abs(px)) * max(fill(abs(p.y - 0.842) - 0.005), fill(abs(p.y - 0.800) - 0.005))); col = mix(col, pc, pole * step(p.y, 0.87) * 0.92);
        // the glass
        float gl = smoothstep(0.02, 0.0, abs(fract((p.x * 0.55 + p.y * 0.6) * 1.0 + 0.12) - 0.42) - 0.075) * 0.045; col += gl * (1.0 - 0.5 * night); col += night * vec3(0.35, 0.22, 0.12) * 0.10 * smoothstep(0.0, -0.2, win) * noise(p * 3.0); col *= 1.0 - 0.35 * smoothstep(-0.03, 0.0, win);
    }
    // the carriage
    float lamp = mix(1.0, 0.62, dusk); lamp = mix(lamp, 0.36, night); vec3 lt = mix(vec3(1.0), vec3(1.0, 0.80, 0.58), max(dusk * 0.6, night)) * lamp;
    vec3 wall = vec3(0.83, 0.79, 0.71) * (0.97 + 0.03 * noise(p * vec2(260.0, 260.0))); wall *= 0.80 + 0.26 * uv.y; float wood = step(p.y, 0.155);
    wall = mix(wall, vec3(0.40, 0.255, 0.165) * (0.8 + 0.4 * fbm(vec2(p.x * 5.0, p.y * 70.0))), wood); wall *= 1.0 - 0.5 * smoothstep(0.006, 0.0, abs(p.y - 0.155));
    float light = smoothstep(0.30, 0.0, win) * 0.18 * (1.0 - night); vec3 inside = wall * lt * (0.74 + light) + night * vec3(1.0, 0.72, 0.42) * 0.17 * exp(-length((uv - vec2(0.1, 1.0)) * vec2(1.4, 1.0)) * 2.2);
    float fr = win - 0.026; inside *= 1.0 - 0.35 * smoothstep(0.05, 0.0, fr) * step(0.0, fr); vec3 rim = mix(vec3(0.58, 0.59, 0.60), vec3(0.88, 0.89, 0.89), smoothstep(0.024, 0.004, win) * (0.5 + 0.5 * sin(atan(w.y, w.x) + 0.8))) * lt * (0.85 + 0.15 * smoothstep(-0.4, 0.4, w.y));
    inside = mix(inside, rim, fill(fr)); col = mix(col, inside * (win < 0.006 ? 0.35 : 1.0), smoothstep(-0.001, 0.001, win));
    // the ledge, and tea on it
    float led = box(p - vec2(0.0, 0.190), vec2(ar * 0.5 - 0.09, 0.014), 0.006); col *= 1.0 - 0.4 * smoothstep(0.03, 0.0, 0.178 - p.y) * step(p.y, 0.178) * step(abs(p.x), ar * 0.5 - 0.09); col = mix(col, vec3(0.50, 0.33, 0.21) * (0.8 + 0.35 * fbm(vec2(p.x * 6.0, p.y * 150.0))) * lt * (0.75 + 0.5 * smoothstep(0.19, 0.204, p.y)), fill(led));
    vec2 c = p - vec2(-0.52, 0.245); float sl = 0.0009 * sin(time * 9.0), cup = max(abs(c.x) - 0.034 - 0.10 * c.y * 0.6, abs(c.y) - 0.041); vec3 cc = vec3(0.86, 0.87, 0.85) * lt * (0.62 + 0.5 * smoothstep(0.045, -0.03, c.x)); cc = mix(cc, vec3(0.20, 0.34, 0.42) * lt * (0.7 + 0.4 * smoothstep(0.045, -0.03, c.x)), fill(abs(c.y + 0.004) - 0.013));
    float ear = abs(length((c - vec2(0.045, 0.0)) * vec2(1.0, 0.85)) - 0.019) - 0.005; col = mix(col, vec3(0.70, 0.71, 0.69) * lt, fill(max(ear, 0.036 - c.x))); col = mix(col, cc, fill(cup)); col = mix(col, vec3(0.36, 0.17, 0.07) * lt, fill(length((c - vec2(0.0, 0.039 + sl)) / vec2(1.0, 0.13)) - 0.033) * step(0.034, c.y));
    float sy = (c.y - 0.05) / 0.16; if (sy > 0.0 && sy < 1.0) { float sx = c.x + 0.014 * sin(sy * 7.0 - time * 1.1) * sy; col += 0.10 * lt * smoothstep(0.020 + 0.012 * sy, 0.0, abs(sx)) * (1.0 - sy) * smoothstep(0.0, 0.2, sy) * noise(vec2(sx * 60.0, sy * 6.0 - time * 1.3)); }
    col *= 1.0 - 0.28 * pow(length(uv - 0.5) * 1.25, 2.5);
    fragColor = vec4(max(col, 0.0), 1.0) * qt_Opacity;
}
