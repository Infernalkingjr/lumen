#version 300 es
// Lumen, reading mode: the screen like paper. Colours are nearly gone, white is warm, and black is a soft brown
precision mediump float;
in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;
void main() {
    vec4 c = texture(tex, v_texcoord);
    float l = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 p = mix(c.rgb, vec3(l), 0.8);
    fragColor = vec4(p * vec3(0.86, 0.79, 0.66) + vec3(0.07, 0.055, 0.04), c.a);
}
