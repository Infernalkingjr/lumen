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

// A planet with rings, close by. Nothing else for a long way.
float bands(float y, vec2 q) { return fbm(vec2(y * 9.0 + (fbm(q * 3.0) - 0.5) * 0.7, 2.0)) * 0.6 + noise(vec2(y * 34.0, 7.0)) * 0.4; }
void main() {
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), p = vec2((uv.x - 0.5) * res.x / res.y, uv.y - 0.5);
    vec3 col = vec3(0.012, 0.012, 0.014) + vec3(0.03, 0.028, 0.03) * pow(fbm(p * 1.6 + 4.0), 2.0) * 1.4;
    for (int i = 0; i < 3; i++) {
        float fi = float(i); vec2 g = (p + vec2(time * 0.0006 * (fi + 1.0), 0.0)) * (22.0 + fi * 17.0), id = floor(g), f = fract(g) - 0.5; float h = hash(id + fi);
        col += mix(vec3(1.0, 0.85, 0.7), vec3(0.8, 0.88, 1.0), hash(id + 4.0)) * step(0.94, h) * smoothstep(0.11, 0.0, length(f - (hash2(id) - 0.5) * 0.7)) * (0.35 + 0.65 * hash(id + 8.0)) * (0.85 + 0.15 * sin(time + h * 80.0));
    }
    vec2 c = p - vec2(0.36, -0.1); c = turn(0.36) * c;
    vec3 sun = normalize(vec3(-0.75, 0.42, 0.42));
    float R = 0.31, r = length(c), T = 0.23;                // T: how far the rings lean
    // rings, on a flat plane through the middle
    vec2 rp = vec2(c.x, c.y / T); float rr = length(rp) / R;
    float dens = smoothstep(1.28, 1.33, rr) * smoothstep(2.32, 2.27, rr) * (0.35 + 0.65 * noise(vec2(rr * 46.0, 3.0))) * (0.55 + 0.6 * noise(vec2(rr * 13.0, 8.0)));
    dens *= 1.0 - 0.93 * smoothstep(0.035, 0.02, abs(rr - 1.93));
    vec3 P = vec3(rp.x, rp.y * T, rp.y * sqrt(1.0 - T * T)); // the point in space, to see if the planet is in front of the sun
    float along = dot(P, sun), away = length(P - sun * along), dark = along < 0.0 ? smoothstep(R * 1.02, R * 0.96, away) : 0.0;
    float grain = 0.9 + 0.2 * noise(vec2(atan(rp.y, rp.x) * 90.0 + time * 0.25, rr * 50.0));
    vec3 ring = mix(vec3(0.62, 0.56, 0.5), vec3(0.88, 0.82, 0.74), noise(vec2(rr * 21.0, 1.0))) * grain * (1.0 - 0.95 * dark) * 0.82;
    bool front = c.y < 0.0;
    if (!front) col = mix(col, ring, dens);
    if (r < R + 0.004) {
        vec3 n = vec3(c, sqrt(max(R * R - r * r, 0.0))) / R;
        float b = bands(n.y, vec2(n.x + time * 0.004, n.y)), lit = dot(n, sun);
        vec3 s = mix(vec3(0.55, 0.36, 0.25), vec3(0.93, 0.79, 0.62), smoothstep(0.25, 0.72, b)); s = mix(s, vec3(0.8, 0.45, 0.26), smoothstep(0.62, 0.8, noise(vec2(n.y * 7.0, 5.0))) * 0.6);
        // the rings' shadow on it
        vec3 q = n * R; float k = -q.y / sun.y; vec2 hit = vec2(q.x + sun.x * k, (q.z + sun.z * k)); float hr = length(vec2(hit.x, hit.y)) / R;
        float sh = k > 0.0 ? smoothstep(1.28, 1.35, hr) * smoothstep(2.3, 2.2, hr) * 0.55 : 0.0;
        s *= smoothstep(-0.08, 0.75, lit) * 1.12 * (1.0 - sh) + 0.012;
        s += vec3(0.95, 0.6, 0.35) * pow(1.0 - n.z, 3.0) * smoothstep(0.0, 0.6, lit) * 0.35;
        col = mix(col, s, smoothstep(R + 0.0015, R - 0.0015, r));
    }
    if (front) col = mix(col, ring, dens);
    // a moon
    float mt = time * 0.012 + 2.55; vec2 m = p - vec2(0.36, -0.1) - turn(-0.36) * vec2(cos(mt) * 1.0, sin(mt) * 0.3); float mr = 0.021;
    if (length(m) < mr + 0.002) { vec3 n = vec3(m, sqrt(max(mr * mr - dot(m, m), 0.0))) / mr; col = mix(col, vec3(0.75, 0.72, 0.68) * (0.75 + 0.4 * noise(n.xy * 5.0)) * smoothstep(-0.05, 0.8, dot(n, sun)) + 0.008, smoothstep(mr + 0.001, mr - 0.001, length(m))); }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
