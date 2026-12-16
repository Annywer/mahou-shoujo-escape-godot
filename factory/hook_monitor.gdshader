shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 region;

void fragment() {
	vec2 pos = region.xy + UV * region.zw;
	vec2 d = fwidth(pos) * 0.25;
	COLOR = vec4(0.25 * (texture(world, pos + d).rgb + texture(world, pos - d).rgb
		+ texture(world, pos + vec2(d.x, -d.y)).rgb + texture(world, pos + vec2(-d.x, d.y)).rgb), 1.0);
}
