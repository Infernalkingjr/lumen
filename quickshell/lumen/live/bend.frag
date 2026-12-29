#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float swing;
    float much;
};
layout(binding = 1) uniform sampler2D source;
// A fish swims: the picture swings from side to side, more towards the tail (on the left).
void main() {
    vec2 uv = qt_TexCoord0; float t = 1.0 - uv.x;
    uv.y += much * t * t * sin(swing - t * 3.4) + much * 0.10 * sin(swing);
    uv.x = 1.0 - t * (1.0 + 0.10 * t * abs(cos(swing - t * 2.0)));
    fragColor = texture(source, uv) * step(0.0, uv.x) * step(0.0, uv.y) * step(uv.y, 1.0) * qt_Opacity;
}
