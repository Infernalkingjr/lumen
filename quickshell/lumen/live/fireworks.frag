#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float last;
    vec2 res;
};
layout(binding = 1) uniform sampler2D word;
float hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
float hash2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
const vec3 INK[7] = vec3[7](vec3(1.0, 0.72, 0.32), vec3(1.0, 0.27, 0.22), vec3(0.42, 0.95, 0.42), vec3(0.36, 0.62, 1.0), vec3(1.0, 0.93, 0.82), vec3(1.0, 0.45, 0.68), vec3(0.35, 0.92, 0.95));

// One shell. Only the spark on the pixel's own spoke is looked at, so a thousand of them cost little.
vec3 shell(vec2 p, float t, float seed, float big) {
    vec2 at = vec2((hash(seed) - 0.5) * 1.08 * res.x / res.y, 0.1 + 0.27 * hash(seed + 1.7));
    float rise = 1.05; vec3 col = vec3(0.0);
    if (t < rise) {     // on its way up
        float k = t / rise, e = 1.0 - (1.0 - k) * (1.0 - k); vec2 now = vec2(at.x + (1.0 - e) * 0.09 * (hash(seed + 4.0) - 0.5), mix(-0.55, at.y, e)); vec2 q = p - now;
        float tail = smoothstep(0.0, -0.1 * (1.0 - k * 0.7), q.y) * step(q.y, 0.0);
        col += vec3(1.0, 0.78, 0.45) * (0.0000085 / (dot(q, q) + 0.000006) + exp(-abs(q.x) * 900.0) * step(q.y, 0.0) * (1.0 - tail) * 0.6 * step(-0.12, q.y)) * (1.0 - 0.6 * k);
        return col;
    }
    float b = t - rise; if (b > 2.5) return col;
    float kind = hash(seed + 2.9), willow = step(0.74, kind), hoop = step(kind, 0.16);
    vec3 a = INK[int(hash(seed + 5.1) * 6.99)], c = INK[int(hash(seed + 6.3) * 6.99)]; if (willow > 0.5) a = c = INK[0];
    vec2 q = p - at; col += mix(a, vec3(1.0), 0.6) * exp(-b * 13.0) * 0.006 / (dot(q, q) + 0.004);      // the flash
    q.y += (0.05 + 0.055 * willow) * b * b;
    float r = length(q), far = 0.36 * big; if (r > far * 1.15) return col;
    float ang = atan(q.y, q.x) / 6.28318 + 0.5, spread = 1.0 - exp(-b * (2.6 - 0.9 * willow));
    for (int i = 0; i < 5; i++) {
        float fi = float(i), n = floor(mix(30.0, 13.0, fi / 4.0) + 6.0 * hash(seed + fi)), s = ang * n + hash(seed + fi * 3.1), id = mod(floor(s), n), j = hash(id + seed * 7.0 + fi * 17.0), j2 = hash(id * 1.7 + seed + fi * 5.0);
        if (hoop > 0.5 && i > 0) break;
        float out_ = far * mix(1.0, 0.22, fi / 4.0) * (0.9 + 0.14 * j), head = out_ * spread, side = (fract(s) - 0.5 - (j2 - 0.5) * 0.45) / n * 6.28318 * r;
        float back = head - out_ * (1.0 - exp(-max(0.0, b - 0.22 - 0.5 * willow) * (2.6 - 0.9 * willow)));
        float life = 1.0 - smoothstep(1.1 + 0.5 * willow, 2.0 + 0.5 * willow, b + 0.5 * j), flick = b > 1.0 ? 0.55 + 0.45 * sin(b * 42.0 + j * 40.0) : 1.0;
        float d = length(vec2(side, r - head)), trail = smoothstep(head - back, head, r) * step(r, head) * exp(-abs(side) * 1000.0);
        vec3 ink = mix(mod(fi, 2.0) < 0.5 ? a : c, vec3(1.0), 0.75 * exp(-b * 4.0)); ink = mix(ink, vec3(1.0, 0.5, 0.2) * 0.7, smoothstep(1.2, 2.2, b) * 0.6);
        col += ink * life * flick * (0.0000075 / (d * d + 0.0000045) * smoothstep(0.03, 0.0, d) + trail * (0.38 + 0.35 * willow));
    }
    return col;
}
void main() {
    vec2 uv = qt_TexCoord0, p = vec2((uv.x - 0.5) * res.x / res.y, 0.5 - uv.y); vec3 col = vec3(0.0);
    float end = smoothstep(last * 0.7, last * 0.8, time);
    for (int i = 0; i < 12; i++) {
        float fi = float(i), long_ = 3.7, start = i < 6 ? fi * 0.62 : i < 8 ? 9.0 + fi * 0.71 : last * 0.68 + fi * 0.31, t = time - start; if (t < 0.0) continue;
        float n = floor(t / long_); if (start + n * long_ > last - 3.6) continue;       // the last ones have time to go out
        col += shell(p, t - n * long_, fi * 13.1 + n * 7.7 + 3.0, 0.72 + 0.55 * hash(fi + n * 3.0));
    }
    // the year, in sparks
    float w = smoothstep(last * 0.42, last * 0.47, time) * (1.0 - smoothstep(last * 0.62, last * 0.7, time));
    if (w > 0.0) {
        float g = 118.0; vec2 cell = floor(p * g), c = (cell + 0.5) / g, at = vec2(c.x / res.x * res.y + 0.5, 0.5 - c.y);
        float on = texture(word, at).a, k = hash2(cell), d = length(p - c - (vec2(k, hash2(cell + 9.0)) - 0.5) * 0.35 / g - vec2(0.0, -0.05) * (1.0 - w) * k);
        col += step(0.5, on) * step(k, w * 1.3) * mix(INK[0], vec3(1.0), 0.35) * w * (0.6 + 0.4 * sin(time * (6.0 + 9.0 * k) + k * 50.0)) * 0.0000065 / (d * d + 0.0000042) * smoothstep(0.012, 0.0, d);
    }
    col = 1.0 - exp(-col * 1.5);
    float dim = 0.66 * smoothstep(0.0, 1.0, time) * (1.0 - smoothstep(last - 1.6, last, time)), a = max(dim, max(col.r, max(col.g, col.b)));
    fragColor = vec4(col, a) * qt_Opacity;
}
