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

// A lava lamp: soft warm blobs drifting and merging.
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    float aspect = res.x / res.y;
    vec2 p = vec2(uv.x * aspect, uv.y);
    float v = 0.0;
    for (int i = 0; i < 9; i++) {
        float fi = float(i);
        vec2 c = vec2(aspect * (0.5 + 0.42 * sin(time * 0.05 * (1.0 + fi * 0.27) + fi * 1.7)),
                      0.5 + 0.55 * sin(time * 0.035 * (1.0 + fi * 0.19) + fi * 2.3));
        float r = 0.09 + 0.07 * hash(vec2(fi, 4.0));
        vec2 d = p - c;
        v += r * r / dot(d, d);
    }
    vec3 bg = mix(vec3(0.07, 0.02, 0.1), vec3(0.16, 0.04, 0.16), uv.y);
    vec3 blob = mix(vec3(1.0, 0.42, 0.18), vec3(0.95, 0.2, 0.5), uv.y);
    blob = mix(blob, vec3(0.62, 0.2, 0.85), smoothstep(0.6, 1.0, uv.y));
    float edge = smoothstep(0.97, 1.03, v);
    vec3 col = bg + blob * 0.18 * clamp(v, 0.0, 1.0);
    vec3 inner = blob * (0.8 + 0.3 * smoothstep(1.0, 4.0, v));
    inner += vec3(1.0, 0.8, 0.6) * 0.12 * smoothstep(2.0, 6.0, v);
    col = mix(col, inner, edge);
    col += 0.03 * (noise(uv * res * 0.5) - 0.5);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
