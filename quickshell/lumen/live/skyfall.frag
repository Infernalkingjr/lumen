#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 res;
    float rain;
    float snow;
    float fog;
    float storm;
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

// Weather over the wallpaper: see-through everywhere but the drops, the flakes and the mist.
float streaks(vec2 p, float n, float rows, float speed, float seed, float many) {
    p.x -= p.y * (0.09 + 0.09 * storm);
    float c = floor(p.x * n), r = hash(vec2(c, seed)), y = p.y * rows + time * speed * (0.85 + 0.3 * r) + r * 40.0;
    float k = hash(vec2(c + 7.0, floor(y) + seed)), f = fract(y), x = fract(p.x * n) - 0.5 - (k - 0.5) * 0.7, len = 0.12 + 0.22 * r;
    return step(1.0 - many, k) * smoothstep(0.09, 0.0, abs(x)) * smoothstep(0.0, 0.03, f) * smoothstep(len, 0.03, f) * (0.5 + 0.5 * k);
}
float flakes(vec2 p, float n, float speed, float seed, float many, float soft) {
    p.x += 0.02 * sin(time * 0.35 + seed) + time * 0.006 * (1.0 + 0.3 * seed);
    vec2 g = p * n; g.y += time * speed * n * (0.85 + 0.3 * hash(vec2(floor(g.x), seed))) + 9.0 * hash(vec2(floor(g.x), seed + 5.0)); vec2 id = floor(g);      // each column falls at its own speed
    float k = hash(id + seed * 13.7); if (k > many) return 0.0;
    float a = hash(id + 3.3 + seed), b = hash(id + 9.1 + seed);
    vec2 at = 0.5 + 0.26 * vec2(sin(time * (0.4 + a) + b * 6.3), (b - 0.5) * 1.4);
    float rad = 0.07 + 0.1 * a;
    return smoothstep(rad, rad * soft, length(fract(g) - at)) * (0.55 + 0.45 * b);
}
void main() {
    vec2 p = vec2(qt_TexCoord0.x * res.x / res.y, 1.0 - qt_TexCoord0.y);
    vec3 col = vec3(0.0); float a = 0.0;
    if (rain > 0.0) {
        a = 0.16 * rain + 0.12 * storm; col = vec3(0.03, 0.045, 0.07) * a;       // a duller light
        float s = streaks(p, 46.0, 1.5, 2.3, 1.0, 0.32 + 0.3 * rain) * 0.34 + streaks(p, 85.0, 2.4, 2.7, 5.0, 0.3 + 0.35 * rain) * 0.22 + streaks(p, 150.0, 4.0, 3.2, 9.0, 0.35 + 0.35 * rain) * 0.13;
        s *= 0.75 + 0.45 * rain; col = mix(col, vec3(0.78, 0.86, 0.95), s); a = a + s * (1.0 - a);
        float m = smoothstep(0.16, 0.0, p.y) * (0.5 + 0.5 * fbm(vec2(p.x * 5.0 - time * 0.25, p.y * 14.0 + time * 0.4))) * 0.2 * rain;      // spray low down
        col = mix(col, vec3(0.7, 0.77, 0.85), m); a += m * (1.0 - a);
    }
    if (storm > 0.0) {
        float t = time * 0.23, n = floor(t), at = hash(vec2(n, 4.0)) * 0.7, f = fract(t) - at;
        float l = step(0.0, f) * step(0.55, hash(vec2(n, 8.0))) * (exp(-f * 38.0) + 0.7 * step(0.045, f) * exp(-(f - 0.045) * 30.0));
        float k = clamp(l * 0.42 * storm, 0.0, 0.42); col = mix(col, vec3(0.86, 0.9, 1.0), k); a += k * (1.0 - a);
    }
    if (snow > 0.0) {
        float s = 0.0, many = 0.3 + 0.55 * snow;
        s += flakes(p, 7.0, 0.085, 1.0, many * 0.5, 0.25) * 0.85;
        s += flakes(p, 13.0, 0.062, 2.0, many * 0.8, 0.35) * 0.8;
        s += flakes(p, 24.0, 0.046, 3.0, many, 0.4) * 0.65;
        s += flakes(p, 42.0, 0.034, 4.0, many, 0.4) * 0.45;
        s = min(s, 1.0); col = mix(col, vec3(0.97, 0.98, 1.0), s); a += s * (1.0 - a);
    }
    if (fog > 0.0) {
        float q = fbm(vec2(p.x * 1.3 - time * 0.017, p.y * 2.6 + time * 0.006)), w = fbm(vec2(p.x * 2.4 + time * 0.022, p.y * 4.5) + q * 1.4);
        float m = clamp((0.18 + 0.95 * smoothstep(1.0, 0.0, p.y)) * smoothstep(0.18, 0.78, w * 0.65 + q * 0.5), 0.0, 1.0) * 0.8 * fog;
        col = mix(col, vec3(0.80, 0.83, 0.86), m); a += m * (1.0 - a);
    }
    fragColor = vec4(min(col, vec3(a)), a) * qt_Opacity;
}
