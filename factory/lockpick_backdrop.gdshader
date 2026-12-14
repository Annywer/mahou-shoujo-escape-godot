shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
    vec2 uv = SCREEN_UV;
    vec3 source = textureLod(scene, uv, 4.0).rgb;
    float light = 1.0 - smoothstep(0.05, 0.78, length((uv - vec2(0.48, 0.38)) * vec2(1.28, 1.0)));
    vec3 wash = mix(vec3(0.036, 0.061, 0.118), vec3(0.155, 0.26, 0.36), light);
    float grain = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
    COLOR = vec4(wash + source * (0.16 + 0.17 * light) + 0.012 * (grain - 0.5), 1.0);
}
