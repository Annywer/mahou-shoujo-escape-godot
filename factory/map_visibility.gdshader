shader_type canvas_item;
render_mode unshaded;

uniform sampler2D explored : filter_nearest, repeat_disable;
uniform vec4 plan_bounds;
varying vec2 map_uv;

void vertex() {
	map_uv = (VERTEX - plan_bounds.xy) / plan_bounds.zw;
}

void fragment() {
	COLOR.a *= texture(explored, map_uv).r;
}
