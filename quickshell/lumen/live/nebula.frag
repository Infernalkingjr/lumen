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

// Slowly swirling space clouds.
void main() {
    vec2 uv = qt_TexCoord0;
    float aspect = res.x / res.y;
    vec2 p = (uv - 0.5) * vec2(aspect, 1.0) * 2.2;
    float t = time * 0.018;
    vec2 q = vec2(fbm(p + vec2(0.0, t)), fbm(p + vec2(5.2, 1.3) - t));
    vec2 r = vec2(fbm(p + 3.0 * q + vec2(1.7, 9.2) + t * 1.5), fbm(p + 3.0 * q + vec2(8.3, 2.8) - t));
    float f = fbm(p + 3.0 * r);
    vec3 col = mix(vec3(0.02, 0.01, 0.06), vec3(0.38, 0.08, 0.48), clamp(f * f * 2.2, 0.0, 1.0));
    col = mix(col, vec3(0.1, 0.45, 0.9), clamp(length(q) * 0.7, 0.0, 1.0) * 0.6);
    col = mix(col, vec3(0.98, 0.5, 0.62), clamp(r.x * r.x * 1.1, 0.0, 1.0) * 0.45);
    col *= (f * f * f + 0.6 * f * f + 0.5 * f) * 2.6;
    col += vec3(0.25, 0.1, 0.4) * pow(f, 3.0) * 0.6;
    col += stars(p * 0.5, 110.0, time) * vec3(1.0, 0.95, 0.9) * 1.4;
    col *= 1.0 - 0.35 * dot(uv - 0.5, uv - 0.5) * 2.0;
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
