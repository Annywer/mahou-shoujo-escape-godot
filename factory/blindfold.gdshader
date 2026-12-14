shader_type canvas_item;
render_mode unshaded;

uniform vec2 viewer;
uniform float radius;
uniform float darkness;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float d = distance(world, viewer) / max(radius, 0.01);
	float edge = smoothstep(0.97, 1.13, d);
	float outer = smoothstep(1.13, 1.7, d);
	COLOR = vec4(0.009, 0.011, 0.015, edge * darkness * mix(0.87, 1.0, outer));
}
