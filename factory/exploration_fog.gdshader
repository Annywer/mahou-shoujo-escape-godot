shader_type canvas_item;
render_mode unshaded;

uniform sampler2D explored : filter_nearest, repeat_disable;
uniform vec4 map_bounds;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 uv = (world - map_bounds.xy) / map_bounds.zw;
	if (all(greaterThanEqual(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)))) {
		COLOR.a *= 1.0 - texture(explored, uv).r;
	}
}
