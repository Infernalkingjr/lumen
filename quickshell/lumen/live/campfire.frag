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

// A fire in the woods at night. Sparks go up past the trees.
float pine(vec2 p, float h) {           // 1 inside. p from its foot
    float y = p.y / h; if (y < 0.0 || y > 1.0) return 0.0;
    float s = fract(y * 8.0), w = (1.0 - y) * 0.2 * h * (0.62 + 0.5 * (1.0 - s)) + 0.003;
    return smoothstep(w + 0.003, w - 0.003, abs(p.x) + 0.012 * h * (noise(p * 90.0) - 0.5) * 2.0);
}
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), p = vec2((uv.x - 0.5) * res.x / res.y, uv.y);
    float fl = 0.88 + 0.12 * noise(vec2(time * 2.3, 1.0)) + 0.06 * sin(time * 5.1);
    vec2 fire = vec2(0.0, 0.135);
    vec3 col = mix(vec3(0.07, 0.085, 0.13), vec3(0.018, 0.024, 0.05), smoothstep(0.15, 0.9, uv.y));
    vec2 g = p * 34.0, id = floor(g), f = fract(g) - 0.5; float h = hash(id);
    col += vec3(0.8, 0.85, 1.0) * step(0.93, h) * smoothstep(0.1, 0.0, length(f - (hash2(id) - 0.5) * 0.7)) * (0.5 + 0.4 * sin(time * (0.5 + h) + h * 90.0)) * smoothstep(0.3, 0.6, uv.y);
    float d = length((p - fire) * vec2(0.8, 1.0));
    col += vec3(1.0, 0.4, 0.12) * exp(-d * 4.6) * 0.42 * fl;
    // three rows of trees, the near ones darkest
    for (int i = 0; i < 3; i++) {
        float fi = float(i), n = 9.0 - fi * 2.6, foot = 0.2 - fi * 0.045 + 0.02 * noise(vec2(p.x * 4.0, fi)), a = step(p.y, foot);
        for (int k = -1; k <= 1; k++) {
            float c = floor(p.x * n) + float(k), r = hash(vec2(c, fi + 3.0)), x = (c + 0.5 + (r - 0.5) * 0.7) / n;
            float open = smoothstep(0.1, 0.62, abs(x)), hh = (0.24 + 0.2 * r + fi * 0.16) * (0.45 + 0.75 * open);
            if (i == 2 && abs(x) < 0.42) continue;
            a = max(a, pine(vec2(p.x - x, p.y - foot + 0.02), hh));
        }
        vec3 t = mix(vec3(0.06, 0.07, 0.095), vec3(0.012, 0.014, 0.02), fi * 0.5) + vec3(0.55, 0.19, 0.05) * exp(-d * (3.6 + fi * 1.1)) * (0.62 - fi * 0.14) * fl;
        col = mix(col, t, a);
    }
    // the ground in its light
    if (p.y < 0.13) {
    float gr = smoothstep(0.125, 0.11, p.y + 0.012 * fbm(p * 12.0));
    vec2 gd = (p - vec2(0.0, 0.1)) * vec2(1.0, 2.6);
    col = mix(col, vec3(0.018, 0.016, 0.018) + vec3(0.75, 0.3, 0.09) * exp(-length(gd) * 4.4) * fl * (0.5 + 0.8 * fbm(p * vec2(30.0, 70.0))), gr);
    }
    // flames
    if (abs(p.x) < 0.16 && p.y < 0.32) {
    vec2 q = p - vec2(0.0, 0.092);
    float hi = clamp(q.y / 0.21, 0.0, 1.0);
    q.x += (fbm(vec2(q.x * 9.0, q.y * 8.0 - time * 1.15)) - 0.48) * 0.13 * hi;
    float wid = 0.062 * pow(1.0 - hi, 0.75) * smoothstep(-0.02, 0.035, q.y) + 0.0005, n = fbm(vec2(q.x * 20.0, q.y * 13.0 - time * 1.7));
    float in_ = clamp(1.0 - abs(q.x) / wid, 0.0, 1.0) * step(-0.02, q.y) * step(hi, 0.995), hot = in_ * (0.55 + 0.9 * n) - hi * 0.3;
    col = mix(col, vec3(0.93, 0.27, 0.06), smoothstep(0.05, 0.22, hot)); col = mix(col, vec3(1.0, 0.6, 0.14), smoothstep(0.25, 0.48, hot)); col = mix(col, vec3(1.0, 0.92, 0.62), smoothstep(0.55, 0.85, hot));
    }
    // two logs
    for (int i = 0; i < 2; i++) {
        float s = float(i) * 2.0 - 1.0; vec2 l = turn(s * 0.24) * (p - vec2(0.0, 0.088));
        float a = smoothstep(0.0125, 0.0105, abs(l.y)) * smoothstep(0.082, 0.079, abs(l.x));
        col = mix(col, vec3(0.1, 0.05, 0.03) + vec3(0.8, 0.26, 0.05) * smoothstep(-0.002, 0.012, l.y) * (0.35 + 0.65 * noise(l * 120.0 + time * 0.3)) * smoothstep(0.08, 0.01, abs(l.x)), a);
    }
    if (abs(p.x) < 0.4 && p.y > 0.12) for (int i = 0; i < 34; i++) {      // sparks
        float fi = float(i), r = hash(vec2(fi, 1.0)), t = time * (0.07 + 0.07 * r) + r * 17.0, a = fract(t), k = hash(vec2(fi, floor(t)));
        vec2 at = vec2((k - 0.5) * (0.07 + a * 0.55) + 0.028 * sin(a * 13.0 + k * 30.0) * a, 0.15 + a * (0.45 + 0.4 * k));
        float s = length(p - at);
        col += vec3(1.0, 0.5, 0.16) * (smoothstep(0.0032, 0.001, s) + 0.09 * exp(-s * 190.0)) * (1.0 - a) * (0.6 + 0.4 * sin(time * 9.0 + fi * 5.0));
    }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
