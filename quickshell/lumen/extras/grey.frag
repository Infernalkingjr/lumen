#version 300 es
// Lumen, colours go grey at bedtime: takes the colour out of the whole screen, and a little of the light
precision mediump float;
in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;
void main() {
    vec4 c = texture(tex, v_texcoord);
    fragColor = vec4(mix(c.rgb, vec3(dot(c.rgb, vec3(0.2126, 0.7152, 0.0722))), 1.0) * 0.92, c.a);
}
