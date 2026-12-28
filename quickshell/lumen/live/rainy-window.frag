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

// Rain on a window at night. The street's lights are out of focus, and every drop bends them.
vec3 street(vec2 p) {
    vec3 col = mix(vec3(0.035, 0.05, 0.085), vec3(0.02, 0.028, 0.055), p.y);
    col += vec3(0.16, 0.09, 0.05) * exp(-abs(p.y - 0.3) * 5.0);
    for (int i = 0; i < 4; i++) {
        float fi = float(i), sc = 2.6 + fi * 1.5;
        vec2 g = p * sc + vec2(fi * 3.7 + time * 0.012 * (fi - 1.5), fi * 1.9), id = floor(g), f = fract(g) - 0.5;
        float h = hash(id + fi * 17.0);
        vec2 o = (hash2(id + fi) - 0.5) * 0.3;
        float r = 0.17 + 0.14 * hash(id + 5.0), d = length(f - o);
        float disc = smoothstep(r, r - 0.045, d) * (0.62 + 0.5 * smoothstep(r - 0.1, r - 0.02, d));
        float band = smoothstep(0.78, 0.42, p.y) * smoothstep(-0.08, 0.16, p.y);
        vec3 c = h < 0.5 ? vec3(1.0, 0.62, 0.24) : h < 0.66 ? vec3(1.0, 0.24, 0.2) : h < 0.84 ? vec3(0.3, 0.72, 0.95) : vec3(0.95, 0.88, 0.74);
        float lit = step(0.42, hash(id + 9.0 + fi)) * (0.8 + 0.2 * sin(time * 0.6 + h * 40.0));
        col += c * disc * band * lit * 0.5;
    }
    return col;
}
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), p = vec2(uv.x * res.x / res.y, uv.y), bend = vec2(0.0);
    float shine = 0.0, wet = 0.0;
    // drops that hang where they are, growing and drying up
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        vec2 g = p * (8.0 + fi * 8.5) + fi * 7.3, id = floor(g), f = fract(g) - 0.5;
        float h = hash(id + fi * 3.0), age = fract(time * 0.02 + h * 9.0);
        vec2 d = f - (hash2(id) - 0.5) * 0.5;
        d.y *= 0.86;
        float r = (0.06 + 0.17 * hash(id + 2.0)) * smoothstep(0.0, 0.15, age) * smoothstep(1.0, 0.7, age) * step(0.4, h);
        float in_ = smoothstep(r, r - 0.035, length(d)) * step(0.03, r);
        bend = mix(bend, -d / max(r, 0.01) * 0.16, in_);
        shine += in_ * smoothstep(0.4, 0.0, length(d / max(r, 0.01) - vec2(-0.35, 0.45))) * 0.4;
        wet = max(wet, in_);
    }
    // drops that run down, and the track behind them
    for (int i = 0; i < 2; i++) {
        float fi = float(i), cols = 7.0 + fi * 6.0, x = p.x * cols + fi * 0.37, id = floor(x), h = hash(vec2(id, fi + 4.0));
        float t = time * (0.045 + 0.05 * h) + h * 13.0, run = floor(t), y = 1.15 - 1.35 * (fract(t) + 0.045 * sin(fract(t) * 31.0));
        float h2 = hash(vec2(id, run)), on = step(0.4, h2);
        float cx = 0.5 + (h2 - 0.5) * 0.4 + 0.09 * sin(p.y * 17.0 + h * 20.0) + 0.04 * sin(p.y * 43.0);
        vec2 d = vec2((fract(x) - cx) / cols, p.y - y);
        float r = 0.02 - fi * 0.006;
        vec2 q = vec2(d.x, d.y * (d.y > 0.0 ? 0.6 : 0.95));
        float in_ = smoothstep(r, r * 0.75, length(q)) * on;
        float tail = smoothstep(r * 0.62, r * 0.3, abs(d.x)) * step(0.0, d.y) * smoothstep(0.42, 0.0, d.y) * on;
        bend = mix(bend, vec2(-d.x / r * 0.12, 0.0), tail * 0.9);
        bend = mix(bend, -q / r * 0.17, in_);
        shine += in_ * smoothstep(0.45, 0.0, length(q / r - vec2(-0.35, 0.4))) * 0.55;
        wet = max(wet, max(in_, tail * 0.6));
    }
    vec3 col = street(p + bend) * (1.0 + wet * 0.45) + shine * vec3(0.55, 0.66, 0.8) * 0.6;
    col += vec3(0.02, 0.026, 0.036) * (1.0 - wet) * fbm(p * 5.0);
    col *= 1.0 - 0.35 * pow(length(uv - 0.5) * 1.3, 2.0);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
