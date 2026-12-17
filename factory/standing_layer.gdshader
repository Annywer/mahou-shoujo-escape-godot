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

// The unwrapped rope plates share attachment points at (204,787) and (499,774).
// Move the single-ring atlas samples, leaving the mesh aligned to the torso.
uniform bool rope_rings = false;
uniform float ring_light = -1.0;
// Never compile either accessory mask into the body or face layers.
#ifdef WAIST_LAYER
uniform bool waist_y_only = false;
#endif
#ifdef GARTER_LAYER
uniform int garter_pose = 0;
#endif

void vertex() {
	vec2 p = VERTEX;
#ifdef GARTER_LAYER
	// Keep the buckle on the same leg when the hand silhouette changes.
	if (garter_pose == 2) p.x = 73.0 + (p.x - 73.0) * 1.088;
#endif
	if (rope_rings) {
		vec2 shift = p.x < 331.0 ? vec2(-9.0, 18.0) : vec2(2.0, 17.0);
		UV += shift * TEXTURE_PIXEL_SIZE;
	}
	VERTEX = standing_position(p);
	if (eye_profile == SECOND_TIER_EYES) {
		VERTEX.y -= 7.0 * lid_weight(p, vec2(273.0, 298.0), 0.17)
			+ 5.0 * lid_weight(p, vec2(400.0, 320.0), 0.24);
	}
}

void fragment() {
#ifdef GARTER_LAYER
	if (garter_pose != 0) {
		vec2 px = UV / TEXTURE_PIXEL_SIZE;
		vec4 bounds = garter_pose == 2 ? vec4(487.0,1163.0,663.0,1213.0) : vec4(474.0,1175.0,723.0,1265.0);
		vec2 edge = min(px - bounds.xy, bounds.zw - px);
		float feather = smoothstep(0.0, 5.0, min(edge.x, edge.y));
		// Exclude the light background at the silhouette without dimming the buckle.
		if (edge.x < 18.0) feather *= 1.0 - smoothstep(0.38, 0.7, COLOR.b);
		COLOR.a *= feather;
	}
#endif
#ifdef WAIST_LAYER
	if (waist_y_only) {
		// Follow the two lower strands up the flanks in each 662 px dye frame.
		vec2 px = UV / TEXTURE_PIXEL_SIZE;
		float dx = abs(mod(px.x, 662.0) - 333.0);
		float edge = 269.0 - 0.42 * dx - 0.98 * max(dx - 94.0, 0.0);
		COLOR.a *= smoothstep(edge - 2.0, edge + 1.0, px.y);
	}
#endif
	// Only the pink enamel and its spill change.
	if (ring_light >= 0.0) {
		float tint = smoothstep(0.035, 0.18, COLOR.b - COLOR.g);
		vec3 metal = vec3(0.41, 0.37, 0.48) * (0.5 + COLOR.g);
		COLOR.rgb = mix(COLOR.rgb, mix(metal, COLOR.rgb + vec3(0.12,0.035,0.12),ring_light), tint);
	}
}
