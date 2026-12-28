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

// A pond from above: koi swim slow rounds, under lily pads.
// where a koi is, and which way it swims
vec4 place(float n) {
    float dir = mod(n, 2.0) * 2.0 - 1.0, sp = 0.05 + 0.012 * hash(vec2(n, 1.0)), t = time * sp * dir + n * 2.4;
    vec2 mid = vec2(0.36 + 0.36 * mod(n, 4.0), 0.36 + 0.28 * hash(vec2(n, 5.0))), rad = vec2(0.34 + 0.16 * hash(vec2(n, 2.0)), 0.2 + 0.1 * hash(vec2(n, 3.0)));
    vec2 at = mid + rad * vec2(cos(t), sin(t)), v = normalize(rad * vec2(-sin(t), cos(t)) * dir);
    return vec4(at, v);
}
vec4 koi(vec2 p, float n, vec4 pl) {     // colour and how much of it
    float dir = mod(n, 2.0) * 2.0 - 1.0; vec2 v = pl.zw;
    vec2 d = p - pl.xy; if (dot(d, d) > 0.05) return vec4(0.0);
    d = vec2(dot(d, v), dot(d, vec2(-v.y, v.x)));
    float L = 0.082 + 0.03 * hash(vec2(n, 4.0)); d /= L;                         // 1 nose, -1 tail
    if (abs(d.x) > 1.9 || abs(d.y) > 0.9) return vec4(0.0);
    d.y += sin(d.x * 2.4 + time * 2.6 + n * 3.0) * 0.1 * smoothstep(0.9, -1.4, d.x) + d.x * d.x * 0.07 * dir;
    float s = clamp((1.0 - d.x) * 0.5, 0.0, 1.0), wid = 0.31 * pow(s, 0.42) * pow(max(1.0 - s, 0.0), 0.62) * 1.5 + 0.02;
    float body = smoothstep(wid, wid - 0.05, abs(d.y)) * step(-1.0, d.x) * step(d.x, 1.0);
    float tx = -0.85 - d.x, tail = step(0.0, tx) * smoothstep(0.62, 0.35, tx) * smoothstep(0.06 + tx * 0.5, tx * 0.5, abs(d.y)) * (0.35 + 0.65 * smoothstep(0.0, 0.13, abs(d.y) + 0.05));
    vec2 f = vec2(d.x - 0.32, abs(d.y) - 0.2); f = turn(-0.75) * f;
    float fin = smoothstep(1.0, 0.7, length((f - vec2(-0.05, 0.12)) / vec2(0.12, 0.23)));
    float kind = hash(vec2(n, 8.0)), blot = noise(vec2(d.x * 2.3 + n * 7.0, d.y * 2.6 + n));
    vec3 white = vec3(0.97, 0.94, 0.88), red = vec3(0.93, 0.33, 0.14), c = kind < 0.62 ? mix(white, red, smoothstep(0.46, 0.52, blot)) : kind < 0.82 ? vec3(0.97, 0.62, 0.17) : mix(red, vec3(0.1, 0.1, 0.12), smoothstep(0.55, 0.6, blot));
    c *= 1.0 - 0.38 * pow(abs(d.y) / wid, 2.0) * body;
    c = mix(c, vec3(0.05), smoothstep(0.05, 0.03, length(vec2(d.x - 0.74, abs(d.y) - 0.13))));
    c = mix(c, c * 0.84, smoothstep(0.03, 0.0, abs(d.y)) * step(d.x, 0.35) * step(-0.6, d.x));
    return vec4(c, max(body, max(tail, fin * (1.0 - body)) * 0.68));
}
float pads(vec2 p, float n, out vec2 q, out float r) {
    vec2 at = vec2(hash(vec2(n, 21.0)), hash(vec2(n, 22.0)));
    at = n < 4.0 ? vec2(0.02 + at.x * 0.42, 0.03 + at.y * 0.24) : n < 8.0 ? vec2(1.38 + at.x * 0.42, 0.76 + at.y * 0.26) : vec2(at.x * 1.8, at.y > 0.5 ? 1.0 : 0.0);
    r = 0.045 + 0.05 * hash(vec2(n, 23.0));
    q = p - at; if (dot(q, q) > 0.012) return 0.0;
    q = turn(n * 2.1 + 0.05 * sin(time * 0.25 + n)) * (p - at - 0.004 * vec2(sin(time * 0.4 + n), cos(time * 0.33 + n * 2.0)));
    float cut = step(abs(atan(q.y, q.x)), 0.24 - 0.1 * length(q) / r);
    return smoothstep(r, r - 0.004, length(q)) * (1.0 - cut);
}
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), p = vec2(uv.x * res.x / res.y, uv.y);
    vec2 wob = vec2(noise(p * 7.0 + time * 0.25), noise(p * 7.0 - time * 0.22 + 9.0)) - 0.5, w = p + wob * 0.012;
    float up = 0.0;
    for (int i = 0; i < 4; i++) {       // rings on the water
        float fi = float(i), t = time * 0.13 + fi * 0.25, n = floor(t), a = fract(t);
        vec2 o = vec2(hash(vec2(n, fi)) * 1.78, hash(vec2(n, fi + 9.0)));
        float d = length(p - o), g = sin((d - a * 0.3) * 190.0) * exp(-pow((d - a * 0.3) * 32.0, 2.0)) * (1.0 - a) * smoothstep(0.0, 0.1, a);
        up += g; w += normalize(p - o + 0.0001) * g * 0.007;
    }
    vec3 col = mix(vec3(0.02, 0.15, 0.17), vec3(0.05, 0.29, 0.28), fbm(w * 2.4 + 3.0));
    col = mix(col, vec3(0.12, 0.33, 0.27), smoothstep(0.5, 0.8, (noise(w * 8.0) * 0.62 + noise(w * 19.0) * 0.38)) * 0.35);
    float ca = pow(1.0 - abs(2.0 * noise(w * 9.0 + time * 0.16) - 1.0), 5.0) * pow(1.0 - abs(2.0 * noise(w * 8.0 - time * 0.13 + 30.0) - 1.0), 3.0);
    col += vec3(0.3, 0.6, 0.5) * ca * 0.4;
    vec2 q; float r;
    vec4 pl[7]; for (int i = 0; i < 7; i++) pl[i] = place(float(i));
    for (int i = 0; i < 7; i++) col *= 1.0 - 0.42 * koi(w + vec2(-0.022, 0.034), float(i), pl[i]).a;
    for (int i = 0; i < 7; i++) { vec4 k = koi(w, float(i), pl[i]); col = mix(col, k.rgb * vec3(0.9, 0.98, 0.95), k.a * 0.94); }
    if (p.y > 0.13 && p.y < 0.87 && p.x > 0.55 && p.x < 1.27) { fragColor = vec4(col + up * 0.05, 1.0) * qt_Opacity; return; }   // no lilies in the middle
    for (int i = 0; i < 11; i++) col *= 1.0 - 0.45 * pads(p + vec2(-0.012, 0.02), float(i), q, r);
    for (int i = 0; i < 11; i++) {
        float a = pads(p, float(i), q, r), an = atan(q.y, q.x), l = length(q) / r;
        vec3 g = mix(vec3(0.16, 0.42, 0.2), vec3(0.32, 0.58, 0.26), hash(vec2(float(i), 30.0))) * (0.82 + 0.3 * l);
        g *= 1.0 - 0.2 * smoothstep(0.1, 0.0, abs(fract(an * 11.0 / 6.28318) - 0.5) * l) ;
        g = mix(g, vec3(0.6, 0.72, 0.35), smoothstep(0.93, 0.99, l) * 0.5);
        col = mix(col, g, a);
        if (i == 1 || i == 5) {         // two of them flower
            float fl = l * r / 0.03, pe = 0.62 + 0.38 * abs(cos(an * 4.0)), pe2 = 0.36 + 0.24 * abs(sin(an * 4.0));
            col = mix(col, mix(vec3(0.98, 0.72, 0.8), vec3(1.0, 0.93, 0.94), fl), smoothstep(pe, pe - 0.08, fl));
            col = mix(col, vec3(1.0, 0.86, 0.9), smoothstep(pe2, pe2 - 0.08, fl)); col = mix(col, vec3(0.98, 0.8, 0.3), smoothstep(0.2, 0.13, fl));
        }
    }
    col += up * 0.05;
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
