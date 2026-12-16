shader_type canvas_item;
#include "res://factory/standing_motion.gdshaderinc"

uniform vec3 lights = vec3(0.0);
uniform vec2 upper_mask = vec2(0.0);
uniform bool rope = false;
varying vec2 point;

void vertex() {
	point = VERTEX;
	VERTEX = standing_position(point);
}

void fragment() {
	int unit = int(UV.x * 5.0);
	if (unit >= 3) {
		// The lead passes behind the upper buckle or knot.
		if (point.y >= upper_mask.x && point.y < upper_mask.y) COLOR.a = 0.0;
	} else {
		vec2 led = vec2(275.73,1419.95);
		if (unit == 0) led = vec2(190.94, rope ? 1432.52 : 1429.52);
		if (unit == 1) led = vec2(235.73, rope ? 1423.50 : 1422.50);
		float power = lights[unit];
		vec2 offset = point - led;
		float d2 = dot(offset,offset);
		float core = 1.0 - smoothstep(2.0,4.2,sqrt(d2));
		float spill = exp(-d2 / 65.0);
		COLOR.rgb = mix(COLOR.rgb, vec3(0.08,1.0,0.34), power * spill * 0.82);
		COLOR.rgb = mix(COLOR.rgb, vec3(0.72,1.0,0.55), power * core);
		COLOR.rgb += power * spill * vec3(0.0,0.53,0.07);
	}
}
