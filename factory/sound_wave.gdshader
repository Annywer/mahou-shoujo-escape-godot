shader_type canvas_item;
render_mode unshaded;

uniform float reach;
uniform float progress;
uniform bool loud;
varying vec2 offset;

void vertex() {
	offset = VERTEX;
}

void fragment() {
	float radius = progress * (reach + 24.0);
	float d = radius - length(offset);
	float width = loud ? 1.3 : 0.9;
	float band = abs(d);
	if (loud) {
		band = min(band, abs(d - 12.0));
	}
	float line = 1.0 - smoothstep(width * 0.45, width, band);
	float halo = 1.0 - smoothstep(0.0, 5.0, band);
	float fade = 1.0 - smoothstep(0.54, 1.0, progress);
	vec3 color = loud ? vec3(1.0, 0.72, 0.48) : vec3(0.65, 0.87, 1.0);
	COLOR = vec4(color, (line * 0.62 + halo * 0.19) * fade);
}
