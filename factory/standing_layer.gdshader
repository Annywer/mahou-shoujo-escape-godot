shader_type canvas_item;
#include "res://factory/standing_motion.gdshaderinc"

// Gaze profiles start with the unbound and neutral faces.
const int SECOND_TIER_EYES = 2;

float lid_weight(vec2 p, vec2 center, float tilt) {
	vec2 offset = p - center;
	float across = 1.0 - smoothstep(31.0, 48.0, abs(offset.x));
	float along = 1.0 - smoothstep(13.0, 37.0, abs(offset.y - tilt * offset.x));
	return across * along;
}

void vertex() {
	vec2 p = VERTEX;
	VERTEX = standing_position(p);
	if (eye_profile == SECOND_TIER_EYES) {
		VERTEX.y -= 7.0 * lid_weight(p, vec2(273.0, 298.0), 0.17)
			+ 5.0 * lid_weight(p, vec2(400.0, 320.0), 0.24);
	}
}
