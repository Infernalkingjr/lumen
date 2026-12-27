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
    for (int i = 0; i < 5; i++) { v += a * noise(p); p = r * p * 2.03 + 11.7; a *= 0.5; }
    return v;
}
float stars(vec2 p, float density, float t) {
    vec2 g = p * density, id = floor(g), f = fract(g) - 0.5;
    float h = hash(id);
    vec2 o = (vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5) * 0.6;
    float s = step(0.982, h) * smoothstep(0.14, 0.0, length(f - o));
    return s * (0.55 + 0.45 * sin(t * (1.0 + h * 3.0) + h * 60.0));
}

// Northern lights over a mountain ridge.
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    float aspect = res.x / res.y;
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec3 col = mix(vec3(0.012, 0.02, 0.055), vec3(0.025, 0.06, 0.13), uv.y);
    col += stars(p, 160.0, time) * vec3(0.85, 0.9, 1.0) * smoothstep(0.2, 0.8, uv.y);
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float x = p.x * 1.1 + fi * 0.9;
        float n = fbm(vec2(x * 1.4, time * 0.045 + fi * 3.0));
        float center = 0.5 + fi * 0.06 + 0.2 * (n - 0.5) * 2.0 + 0.05 * sin(x * 2.3 + time * 0.12 + fi);
        float d = uv.y - center;
        float band = smoothstep(-0.015, 0.01, d) * exp(-max(d, 0.0) * (5.0 + fi * 2.5));
        float rays = 0.55 + 0.45 * noise(vec2(x * 38.0, time * 0.25 + fi * 7.0));
        vec3 c = mix(vec3(0.08, 0.95, 0.62), vec3(0.58, 0.32, 0.98), clamp(d * 3.5 + fi * 0.25, 0.0, 1.0));
        col += c * band * rays * (0.6 - fi * 0.15);
    }
    col += vec3(0.05, 0.25, 0.2) * exp(-abs(uv.y - 0.3) * 6.0) * 0.25;
    float m1 = 0.2 + 0.09 * fbm(vec2(p.x * 1.6, 1.0)) + 0.025 * sin(p.x * 4.0);
    float m2 = 0.11 + 0.07 * fbm(vec2(p.x * 2.6 + 10.0, 2.0));
    col = mix(col, vec3(0.02, 0.03, 0.06), smoothstep(m1 + 0.002, m1 - 0.002, uv.y));
    col = mix(col, vec3(0.006, 0.01, 0.02), smoothstep(m2 + 0.002, m2 - 0.002, uv.y));
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
