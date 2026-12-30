#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 res;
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

// The water, the sand, the weed and the bubbles of the aquarium. The fish are drawn over it.
float caustic(vec2 p) {
    float v = 0.0;
    for (int i = 0; i < 3; i++) { float t = time * 0.22 + float(i) * 2.1; p += 0.35 * vec2(sin(p.y * 1.7 + t), cos(p.x * 1.6 - t * 1.1)); v += 1.0 / (0.26 + abs(sin(p.x + t * 0.4) * cos(p.y * 1.1 - t * 0.3)) * 4.0); }
    return clamp(v / 5.2, 0.0, 1.0);
}
float stone(vec2 p, vec2 at, vec2 r, float s) { vec2 d = (p - at) / r; return length(d) + 0.14 * (noise(d * 2.4 + s) - 0.5) + 0.05 * (noise(d * 9.0 + s) - 0.5) - 1.0; }
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y); float ar = res.x / res.y; vec2 p = vec2(uv.x * ar, uv.y);
    vec3 col = mix(vec3(0.012, 0.09, 0.15), vec3(0.09, 0.42, 0.50), pow(uv.y, 1.35));
    // light from above
    float an = (p.x - ar * 0.62) / (1.55 - p.y), ray = 0.0;
    ray += pow(noise(vec2(an * 9.0 + time * 0.05, time * 0.08)), 2.0) + 0.6 * pow(noise(vec2(an * 21.0 - time * 0.07, 4.0 + time * 0.1)), 2.0);
    col += vec3(0.25, 0.5, 0.48) * ray * 0.5 * smoothstep(0.05, 1.0, uv.y);
    // weed far away, two rows
    float edge = 0.2 + 0.035 * sin(p.x * 2.1 + 0.6) + 0.02 * noise(vec2(p.x * 5.0, 2.0));
    for (int i = 0; i < 3; i++) {
        float fi = float(i), n = 15.0 - fi * 4.0, best = 0.0, tone = 0.0;
        for (int k = -1; k <= 1; k++) {
            float c = floor(p.x * n) + float(k), r = hash(vec2(c, fi + 1.0)); if (r < 0.24 + fi * 0.14) continue;
            float hgt = (0.16 + 0.3 * hash(vec2(c, fi + 5.0))) * (1.0 + fi * 0.25), foot = edge - 0.03 - fi * 0.045, y = (p.y - foot) / hgt; if (y < 0.0 || y > 1.0) continue;
            float x = (c + 0.5 + (r - 0.7) * 0.9) / n + (0.012 + 0.03 * y * y) * sin(time * (0.5 + 0.3 * r) + y * 5.0 + c);
            float w = (0.0045 + 0.0025 * fi) * (1.0 - y * y) * (1.0 + 0.55 * sin(y * 38.0 + c));
            float a = smoothstep(w + 0.0014, w - 0.0008, abs(p.x - x)); if (a > best) { best = a; tone = y + 0.35 * step(0.0, p.x - x) * 0.4; }
        }
        vec3 g = mix(vec3(0.03, 0.2, 0.19), vec3(0.07, 0.31, 0.15), fi * 0.5); g = mix(g * 0.55, g * 1.8, tone);
        col = mix(col, mix(g, col, 0.55 - fi * 0.22), best);
    }
    // sand
    if (p.y < edge) {
        float d = (edge - p.y) / edge; vec3 sand = mix(vec3(0.30, 0.42, 0.40), vec3(0.62, 0.56, 0.42), smoothstep(0.0, 0.8, d));
        float rip = 0.5 + 0.5 * sin(p.y * (240.0 - 120.0 * d) + 9.0 * noise(vec2(p.x * 3.0, p.y * 7.0)));
        sand *= 0.8 + 0.10 * rip + 0.14 * noise(p * 240.0) ; sand += vec3(0.45, 0.55, 0.45) * pow(caustic(vec2(p.x * 9.0, p.y * 24.0)), 1.8) * 0.42 * smoothstep(0.02, 0.4, d);
        col = mix(col, sand, smoothstep(0.0, 0.012, edge - p.y));
    }
    // stones, with light on top
    vec4 st[5] = vec4[5](vec4(0.2, 0.135, 0.15, 0.085), vec4(0.36, 0.11, 0.075, 0.045), vec4(ar - 0.24, 0.12, 0.13, 0.12), vec4(ar - 0.42, 0.10, 0.09, 0.05), vec4(ar * 0.55, 0.085, 0.05, 0.026));
    for (int i = 0; i < 5; i++) {
        vec2 far = abs((p - st[i].xy) / st[i].zw); if (far.x > 1.6 || far.y > 1.6) continue;       // most of the picture has no stone near it
        float d = stone(p, st[i].xy, st[i].zw, float(i) * 7.0), a = smoothstep(0.02, -0.02, d); vec2 q = (p - st[i].xy) / st[i].zw;
        col *= 1.0 - 0.45 * smoothstep(1.25, 0.6, length((p - st[i].xy + vec2(-0.01, st[i].w * 0.85)) / vec2(st[i].z * 1.15, st[i].w * 0.35))) * (1.0 - a);
        if (a <= 0.0) continue;
        vec3 c = mix(vec3(0.07, 0.12, 0.14), vec3(0.30, 0.37, 0.35), smoothstep(-0.7, 1.0, q.y + 0.35 * q.x + 0.35 * (fbm(q * 3.0 + float(i)) - 0.5)));
        c = mix(c, vec3(0.13, 0.27, 0.15), 0.6 * smoothstep(0.35, 0.8, q.y + 0.6 * noise(q * 6.0) - 0.2)); c += vec3(0.3, 0.42, 0.38) * caustic(q * 3.0) * 0.18 * smoothstep(0.0, 0.8, q.y);
        col = mix(col, c, a);
    }
    // bubbles from behind a stone
    for (int i = 0; i < 22; i++) {
        float fi = float(i), r = hash(vec2(fi, 2.0)), t = time * (0.06 + 0.035 * r) + r * 9.0, y = fract(t), src = mod(fi, 3.0) < 2.0 ? ar - 0.40 : 0.31;
        if (abs(p.x - src) > 0.045) continue;
        vec2 at = vec2(src + 0.018 * sin(y * 16.0 + fi) + (r - 0.5) * 0.02, 0.13 + y * 0.92); float rad = (0.0028 + 0.0045 * r) * (0.7 + 0.6 * y), d = length(p - at);
        col += vec3(0.6, 0.85, 0.85) * (smoothstep(rad, rad * 0.75, d) * (0.10 + 0.55 * smoothstep(rad * 0.45, rad, d)) + 0.6 * smoothstep(rad * 0.35, 0.0, length(p - at - rad * vec2(-0.35, 0.4)))) * smoothstep(1.0, 0.93, y);
    }
    // the surface
    float su = 0.965 + 0.006 * sin(p.x * 9.0 + time * 0.9) + 0.004 * sin(p.x * 23.0 - time * 1.3);
    col = mix(col, vec3(0.55, 0.85, 0.85), 0.6 * smoothstep(0.006, 0.0, abs(uv.y - su))); col = mix(col, vec3(0.30, 0.62, 0.66), 0.5 * smoothstep(su, su + 0.004, uv.y));
    col *= 1.0 - 0.4 * pow(length((uv - 0.5) * vec2(1.1, 1.0)) * 1.25, 2.4);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
