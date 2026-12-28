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

// An old green screen drawing hills, one line behind the other.
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), c = uv - 0.5;
    uv = 0.5 + c * (1.0 + dot(c, c) * 0.1);
    float asp = res.x / res.y, x = (uv.x - 0.5) * asp, glow = 0.0, line = 0.0;
    float mid = exp(-x * x * 3.2);
    // from the front to the back: a line hides what's behind it
    for (int i = 0; i < 34; i++) {
        float k = float(i) + 1.0 - fract(time * 0.12), z = k / 34.0, id = float(i) + floor(time * 0.12);
        float base = 0.1 + 0.62 * pow(z, 0.82);
        if (uv.y > base + 0.09 + 0.27 * mid) continue;      // far under this spot
        if (uv.y < base - 0.07) break;                      // behind the ones before it
        float n = noise(vec2(x * 5.0 + 40.0, id * 0.42)) * 0.62 + noise(vec2(x * 13.0 + 9.0, id * 0.8)) * 0.28 + noise(vec2(x * 34.0, id * 1.7)) * 0.1;
        float h = base + (0.02 + 0.27 * mid) * pow(n, 2.2);
        float d = uv.y - h, slope = 1.0 + 7.0 * mid * n;
        float edge = smoothstep(0.66, 0.5, abs(x)), a = (1.0 - z * 0.62) * edge * smoothstep(0.0, 1.5, 34.0 - k) * smoothstep(0.0, 1.0, k);
        line = max(line, smoothstep(0.0026 * sqrt(slope), 0.0006, abs(d)) * a);
        glow = max(glow, exp(-abs(d) * 70.0) * a * 0.24);
        if (d < 0.0) break;
    }
    vec3 g = vec3(0.32, 1.0, 0.5), col = vec3(0.012, 0.03, 0.02) + g * glow * 0.7 + mix(g, vec3(0.85, 1.0, 0.9), 0.3) * line;
    col += g * 0.018 * (0.5 + 0.5 * sin(uv.y * 3.0 - time * 0.5));
    col *= 0.86 + 0.14 * sin(uv.y * 900.0);
    col *= 1.0 - 1.1 * pow(length(c), 2.4);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
