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

// A drawing of a gearbox that runs. White pencil on blue paper.
float ln(float d, float w) { return smoothstep(w + 0.0012, w - 0.0004, abs(d)); }
float grid(vec2 p, float s, float w) { vec2 g = abs(fract(p / s + 0.5) - 0.5) * s; return max(ln(g.x, w), ln(g.y, w)); }
const float M = 0.0165;     // how big a tooth is. Same for all, or they wouldn't fit together
float gear(vec2 p, float teeth, float a) {
    float R = M * teeth * 0.5, r = length(p), an = atan(p.y, p.x) + a;
    float t = abs(fract(an * teeth / 6.28318) - 0.5) * 2.0;
    float prof = R + M * 0.95 * (smoothstep(0.34, 0.66, t) - 0.5);
    float e = r - prof, l = smoothstep(1.5, 0.5, abs(e) / max(length(vec2(dFdx(e), dFdy(e))), 0.0001)) * step(abs(r - R), M * 0.8);
    l = max(l, ln(r - R + M * 1.7, 0.0008));
    l = max(l, ln(r - 0.024, 0.0011)); l = max(l, ln(r - 0.012, 0.0008));
    if (teeth > 17.0) {     // holes to save weight
        float n = teeth > 30.0 ? 6.0 : 5.0, sec = 6.28318 / n, b = mod(an + sec * 0.5, sec) - sec * 0.5, at = (R - M * 1.7 + 0.024) * (teeth > 30.0 ? 0.56 : 0.5);
        l = max(l, ln(length(vec2(cos(b), sin(b)) * r - vec2(at, 0.0)) - (R - M * 1.7 - 0.024) * (teeth > 30.0 ? 0.3 : 0.33), 0.0009));
    }
    l = max(l, ln(r - R, 0.0005) * step(0.5, fract(atan(p.y, p.x) * 14.0)) * 0.5);   // where they touch
    vec2 q = abs(p);        // middle lines
    l = max(l, ln(min(q.x, q.y), 0.0005) * step(max(q.x, q.y), R + 0.045) * step(0.3, fract(max(q.x, q.y) * 38.0)) * 0.6);
    return l;
}
float arrow(vec2 p, float half_) {   // a measuring line, lying
    float l = ln(p.y, 0.0007) * step(abs(p.x), half_);
    float e = half_ - abs(p.x);
    l = max(l, step(0.0, e) * step(e, 0.018) * smoothstep(e * 0.3 + 0.0008, e * 0.3 - 0.0004, abs(p.y)));
    return max(l, ln(abs(p.x) - half_, 0.0006) * step(abs(p.y), 0.022));
}
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), p = vec2((uv.x - 0.5) * res.x / res.y, uv.y - 0.5);
    float tex = fbm(p * 6.0), pencil = 0.72 + 0.4 * noise(p * 170.0);
    vec3 col = mix(vec3(0.055, 0.2, 0.39), vec3(0.075, 0.26, 0.48), tex);
    col += vec3(0.4, 0.6, 0.8) * (grid(p, 0.025, 0.0003) * 0.085 + grid(p, 0.125, 0.0006) * 0.14);
    // gears: 36, 18, 24 and 12 teeth. Each turns against the one it touches
    float w = time * 0.09;
    vec2 a = vec2(0.12, 0.02), ab = vec2(cos(0.62), sin(0.62)), ac = vec2(cos(-2.72), sin(-2.72)), bd = vec2(cos(-0.55), sin(-0.55));
    vec2 b = a + ab * M * 27.0, c = a + ac * M * 30.0, d = b + bd * M * 15.0;
    // the turn that puts a tooth into a gap: worked out from the angle where two gears meet
    float pa = w, T = 6.28318;
    float pb = -(0.62 + 3.14159) + (T / 18.0) * (0.5 - (0.62 + pa) * 36.0 / T);
    float pc = -(-2.72 + 3.14159) + (T / 24.0) * (0.5 - (-2.72 + pa) * 36.0 / T);
    float pd = -(-0.55 + 3.14159) + (T / 12.0) * (0.5 - (-0.55 + pb) * 18.0 / T);
    float l = gear(p - a, 36.0, pa);
    l = max(l, gear(p - b, 18.0, pb)); l = max(l, gear(p - c, 24.0, pc)); l = max(l, gear(p - d, 12.0, pd));
    l = max(l, arrow(p - a - vec2(0.0, -0.375), M * 18.0) * 0.8);
    vec2 v = p - c - vec2(-0.265, 0.0); l = max(l, arrow(vec2(v.y, v.x), M * 12.0) * 0.8);
    // the frame, and the box in the corner
    vec2 e = vec2(0.5 * res.x / res.y, 0.5) - abs(p);
    l = max(l, ln(min(e.x, e.y) - 0.022, 0.001) * step(0.0215, min(e.x, e.y)) * 0.75);
    col = mix(col, vec3(0.9, 0.95, 1.0), clamp(l, 0.0, 1.0) * pencil * 0.86);
    col *= 1.0 - 0.3 * dot(p, p);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
