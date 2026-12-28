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

// A pixel landscape on a nice day: clouds go by, the hills are in three rows.
float ridge(float x, float s, float f) { return noise(vec2(x * f, s)) * 0.65 + noise(vec2(x * f * 2.7, s + 9.0)) * 0.35; }
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);
    float px = 1.0 / 180.0;
    vec2 p = floor(vec2(uv.x * res.x / res.y, uv.y) / px) * px, cell = floor(p / px + 0.5);
    float check = mod(cell.x + cell.y, 2.0);
    float s = clamp((p.y - 0.3) / 0.7, 0.0, 1.0) * 6.0;
    s = floor(s + (check - 0.5) * 0.45 + 0.5) / 6.0;
    vec3 col = mix(vec3(0.72, 0.91, 0.93), vec3(0.2, 0.5, 0.82), s);
    // sun
    vec2 sd = abs(p - vec2(1.45, 0.8));
    if (max(sd.x, sd.y) < 0.058 && sd.x + sd.y < 0.094) col = vec3(1.0, 0.93, 0.6);
    // clouds: flat underneath, round on top
    for (int i = 0; i < 3; i++) {
        float fi = float(i), sp = 0.007 + fi * 0.006, sc = 1.35 - fi * 0.28;
        float x = p.x + floor(time * sp / px) * px + fi * 5.3, y = 0.8 - fi * 0.135, id = floor(x * sc), fx = fract(x * sc) - 0.5;
        float h = hash(vec2(id, fi + 2.0)), top = 0.0;
        for (int k = 0; k < 4; k++) {
            float fk = float(k), r = 0.045 + 0.05 * hash(vec2(id + fk, fi)), cx = (fk - 1.5) * 0.085 + (h - 0.5) * 0.16, dx = fx / sc - cx;
            top = max(top, sqrt(max(r * r - dx * dx, 0.0)));
        }
        float up = p.y - y - (h - 0.5) * 0.06;
        if (h > 0.25 && up >= 0.0 && up < top) col = up < 0.02 ? vec3(0.7, 0.83, 0.93) : up > top - 0.014 ? vec3(1.0) : vec3(0.94, 0.97, 0.99);
    }
    // far mountains with snow, then hills
    float m = 0.31 + 0.42 * pow(ridge(p.x + 2.0, 1.0, 2.6), 1.15);
    if (p.y < m) { col = p.y > m - 0.05 * hash(vec2(floor(cell.x / 3.0), 1.0)) - 0.02 && m > 0.54 ? vec3(0.93, 0.96, 1.0) : mix(vec3(0.38, 0.56, 0.74), vec3(0.45, 0.65, 0.78), step(0.5, noise(p * vec2(26.0, 9.0)))); }
    for (int i = 0; i < 3; i++) {
        float fi = float(i), x = p.x + fi * 4.1, h = 0.33 - fi * 0.1 + 0.13 * ridge(x, 3.0 + fi, 1.7 + fi * 0.5);
        h = floor(h / px) * px;
        vec3 g = i == 0 ? vec3(0.3, 0.62, 0.45) : i == 1 ? vec3(0.27, 0.58, 0.31) : vec3(0.18, 0.44, 0.27);
        // round trees on the edge
        float tx = floor(x * 13.0), th = hash(vec2(tx, fi + 11.0)), cx = (tx + 0.5) / 13.0;
        float base = 0.33 - fi * 0.1 + 0.13 * ridge(cx, 3.0 + fi, 1.7 + fi * 0.5), r = 0.017 + 0.013 * th;
        vec2 td = vec2(x - cx, p.y - base - r * 1.9);
        if (th > 0.52) {
            if (abs(td.x) < 0.005 && td.y < 0.0 && p.y > base - 0.01) col = vec3(0.4, 0.27, 0.2) * (1.0 - fi * 0.15);
            if (length(td) < r) col = g * (td.y - td.x * 0.6 > r * 0.15 ? 1.12 : 0.76);
        }
        if (p.y < h) {
            col = p.y > h - 2.5 * px ? g * 1.35 : g;
            float b = hash(cell + fi * 31.0);
            if (b > 0.965) col = g * 0.82;
            if (i == 2 && b < 0.004) col = b < 0.002 ? vec3(1.0, 0.86, 0.4) : vec3(0.96, 0.5, 0.45);
            col = mix(col, g * 0.75, step(0.5, floor((h - p.y) / 0.045 + (check - 0.5) * 0.5) * 0.35));
        }
    }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
