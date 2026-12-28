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
vec2 hash2(vec2 p) { return vec2(hash(p + 3.1), hash(p + 7.7)); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    mat2 r = mat2(0.8, -0.6, 0.6, 0.8);
    for (int i = 0; i < 5; i++) { v += a * noise(p); p = r * p * 2.03 + 11.7; a *= 0.5; }
    return v;
}
mat2 turn(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }

// Mountains in ink on paper, with mist moving between them.
float bird(vec2 d, float s, float flap) { d /= s; float w = abs(d.x), y = d.y - w * (0.9 * flap) + w * w * 0.7; return (w < 1.0 ? smoothstep(0.03 + 0.15 * (1.0 - w), 0.02, abs(y)) : 0.0); }
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), p = vec2(uv.x * res.x / res.y, uv.y);
    float grain = noise(p * vec2(420.0, 300.0)) * 0.5 + fbm(p * 9.0) * 0.5;
    vec3 paper = vec3(0.945, 0.915, 0.855) - 0.05 * grain - 0.03 * uv.y, ink = vec3(0.13, 0.15, 0.18), col = paper;
    float sd = length(p - vec2(1.24, 0.7));
    if (sd < 0.11) sd += (fbm(p * 14.0) - 0.5) * 0.006;
    if (sd < 0.11) col = mix(col, vec3(0.8, 0.24, 0.18), smoothstep(0.092, 0.087, sd) * (0.86 + 0.2 * (fbm(p * 11.0) - 0.5)));
    float hs[5]; int from = 0;      // the nearest mountain here hides the ones behind it
    for (int i = 0; i < 5; i++) {
        float fi = float(i), k = fi / 4.0, r = 0.0, a = 0.6, q = (p.x + fi * 3.31) * (1.5 + fi * 0.35);
        for (int o = 0; o < 5; o++) { r += a * (1.0 - abs(2.0 * noise(vec2(q, fi * 5.0 + float(o))) - 1.0)); q = q * 2.1 + 3.0; a *= 0.42; }
        hs[i] = 0.63 - k * 0.52 + (0.3 - k * 0.12) * (r - 0.58);
        if (hs[i] - p.y > 0.01) from = i;
    }
    for (int i = from; i < 5; i++) {
        float fi = float(i), k = fi / 4.0, x = p.x + fi * 3.31, down = hs[i] - p.y;
        if (down < -0.003) continue;
        float body = smoothstep(-0.002, 0.004 + 0.004 * grain, down);
        float mist = fbm(vec2(p.x * 1.6 - time * (0.012 + 0.006 * fi), p.y * 4.0 + fi * 7.0));
        float wash = mix(0.17, 0.92, pow(k, 1.25)) * (1.0 - smoothstep(0.0, 0.27 - k * 0.03, down + (mist - 0.5) * 0.2) * (0.97 - k * 0.32));
        wash *= 0.82 + 0.36 * fbm(vec2(x * 16.0, p.y * 7.0 - x * 5.0));
        col = mix(col, mix(ink, paper, 1.0 - clamp(wash, 0.0, 1.0)), body);
        // a darker edge, where the brush began
        col = mix(col, ink, smoothstep(0.012, 0.0, down) * body * (0.08 + 0.3 * k));
    }
    for (int i = 0; i < 5; i++) {
        float fi = float(i), t = time * 0.011 + 0.32;
        vec2 at = vec2(mod(t + fi * 0.035 + 0.02 * sin(fi * 5.0), 1.3) * 1.6 - 0.1, 0.79 + 0.022 * sin(fi * 2.4) + 0.012 * sin(time * 0.3 + fi) + fi * 0.008);
        col = mix(col, ink, bird(p - at, 0.0125 + 0.002 * sin(fi * 7.0), 0.5 + 0.45 * sin(time * 3.2 + fi * 1.7)) * 0.8);
    }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
