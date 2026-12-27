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

// A flat-style sunset over a rolling sea.
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    float aspect = res.x / res.y;
    vec2 p = vec2(uv.x * aspect, uv.y);
    float horizon = 0.42;
    vec3 col = mix(vec3(1.0, 0.55, 0.35), vec3(0.32, 0.18, 0.45), smoothstep(horizon, 0.75, uv.y));
    col = mix(col, vec3(0.1, 0.08, 0.25), smoothstep(0.7, 1.0, uv.y));
    vec2 sc = vec2(aspect * 0.5, horizon + 0.12 + 0.01 * sin(time * 0.1));
    float sd = length(p - sc);
    col += vec3(1.0, 0.6, 0.3) * exp(-sd * 5.0) * 0.35;
    float stripes = step(0.5, fract((uv.y - sc.y) * 28.0 + time * 0.08)) + step(sc.y - 0.005, uv.y);
    float sun = smoothstep(0.155, 0.15, sd) * min(stripes + smoothstep(sc.y - 0.12, sc.y, uv.y), 1.0);
    col = mix(col, mix(vec3(1.0, 0.36, 0.42), vec3(1.0, 0.85, 0.4), smoothstep(sc.y - 0.15, sc.y + 0.15, uv.y)), sun);
    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float k = fi / 5.0;
        float y = horizon - 0.02 - fi * fi * 0.0125 - fi * 0.02;
        float spd = 0.12 + fi * 0.07;
        y += (0.006 + fi * 0.004) * sin(p.x * (9.0 - fi) + time * spd * (mod(fi, 2.0) * 2.0 - 1.0) + fi * 1.3);
        y += (0.003 + fi * 0.002) * sin(p.x * (21.0 - fi * 2.0) - time * spd * 1.7 + fi);
        vec3 wc = mix(vec3(0.75, 0.32, 0.45), vec3(0.06, 0.07, 0.2), pow(k, 0.7));
        col = mix(col, wc, smoothstep(y + 0.0015, y - 0.0015, uv.y));
    }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
