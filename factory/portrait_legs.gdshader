shader_type canvas_item;
#include "res://factory/standing_motion.gdshaderinc"

uniform sampler2D equipped_legs : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D advanced_legs : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D toe_plate : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D ankle_cuffs : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D spread_calf_field : filter_linear, repeat_disable;
uniform float calf_shift = 0.0;
uniform sampler2D heel_plates : source_color, filter_linear_mipmap, repeat_disable;
uniform bool wearing_heels = false;
uniform int cuff_pose = 0;
uniform int cuff_level = 0;
uniform int worn_slots = 0;
uniform int advanced_slots = 0;
uniform int navy_slots = 0;
uniform sampler2D navy_legs : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D navy_cuffs : source_color, filter_linear_mipmap, repeat_disable;
varying vec4 tint;

// In portrait pixels, each cut falls in the unchanged cloth between two straps.
const float CUTS[7] = float[7](1334.0, 1468.0, 1622.0, 1810.0, 1970.0, 2180.0, 2320.0);

void vertex() {
	vec2 p = VERTEX;
	VERTEX = standing_position(p);
	if (cuff_pose == 1 && p.y >= 1468.0) {
		vec2 field_uv = (p - vec2(0.0, 1468.0)) / vec2(662.0, 942.0);
		vec4 field = (textureLod(spread_calf_field, field_uv, 0.0) * 255.0 - 128.0) / 4.0;
		VERTEX += field.xy * max(calf_shift, 0.0) + field.zw * max(-calf_shift, 0.0);
	}
	tint = COLOR;
}

// Each band of the atlas includes spare rows for minification at HUD scale.
vec4 cuff_pixel(float x, float row, vec2 dx, vec2 dy) {
	vec2 uv = vec2(x, row / float(textureSize(ankle_cuffs, 0).y));
	vec4 base = textureGrad(ankle_cuffs, uv, dx, dy);
	// Only the three ankle plates use the cuff grade. Knee bands have their own slots.
	bool ankle = (row >= 312.0 && row < 960.0) || (row >= 1472.0 && row < 1744.0) || row >= 2128.0;
	if (ankle && cuff_level >= 3) {
		vec4 navy = textureGrad(navy_cuffs, uv, dx, dy);
		if (cuff_level == 4) return navy;
		// The two atlases differ only on leather. Keep the original chain and lining detail.
		float mask = smoothstep(0.0, 0.14, base.r - navy.r);
		base.rgb = mix(base.rgb, base.g * vec3(0.81, 0.78, 0.86), mask);
	}
	return base;
}

void fragment() {
	float height = float(textureSize(TEXTURE, 0).y);
	float leg_height = float(textureSize(equipped_legs, 0).y);
	float row = UV.y * height;
	// Choose the mip level from continuous portrait coordinates, before switching atlas bands.
	vec2 cuff_uv = vec2(UV.x, row / float(textureSize(ankle_cuffs, 0).y));
	vec2 cuff_dx = dFdx(cuff_uv);
	vec2 cuff_dy = dFdy(cuff_uv);
	float leg_y = (row - (height - leg_height)) / leg_height;
	if (worn_slots != 0 && leg_y >= 0.0) {
		int slot = 0;
		for (int i = 0; i < 7; i++) {
			if (row < CUTS[i]) break;
			slot++;
		}
		if (cuff_pose == 1 && row >= CUTS[1]) {
			float atlas_y = row - 1456.0;
			const int above_knee = 1 << 2;
			const int below_knee = 1 << 3;
			if ((worn_slots & above_knee) != 0 && row < 1576.0) {
				atlas_y = row - 1456.0 + ((advanced_slots & above_knee) != 0 ? 1936.0 : 1744.0);
			} else if ((worn_slots & below_knee) != 0 && row >= 1576.0 && row < 1768.0) {
				atlas_y = row - 1560.0 + ((advanced_slots & below_knee) != 0 ? 1232.0 : 992.0);
			}
			int band_slot = row < 1576.0 ? above_knee : below_knee;
			if (row < 1768.0 && (navy_slots & band_slot) != 0) {
				COLOR = textureGrad(navy_cuffs, vec2(UV.x, atlas_y / float(textureSize(navy_cuffs, 0).y)), cuff_dx, cuff_dy) * tint;
			} else {
				COLOR = cuff_pixel(UV.x, atlas_y, cuff_dx, cuff_dy) * tint;
			}
		} else if (cuff_pose == 2 && slot == 5) {
			COLOR = cuff_pixel(UV.x, row - 1960.0 + 1472.0, cuff_dx, cuff_dy) * tint;
		} else if (cuff_pose == 3 && row >= CUTS[4] && row < 2192.0) {
			COLOR = cuff_pixel(UV.x, row - 1960.0 + 2128.0, cuff_dx, cuff_dy) * tint;
		} else if (slot == 7 && (worn_slots & (1 << slot)) != 0) {
			float toe_height = float(textureSize(toe_plate, 0).y);
			COLOR = texture(toe_plate, vec2(UV.x, (row - (height - toe_height)) / toe_height)) * tint;
		} else if ((worn_slots & (1 << slot)) != 0) {
			vec2 plate_uv = vec2(UV.x, leg_y);
			vec4 leather = (advanced_slots & (1 << slot)) != 0
				? texture(advanced_legs, plate_uv) : texture(equipped_legs, plate_uv);
			COLOR = ((navy_slots & (1 << slot)) != 0 ? texture(navy_legs, plate_uv) : leather) * tint;
		}
	}
	// The spread plate starts above the angled cuffs. Closed plates start
	// below all ankle variants, so equipped ankle hardware remains visible.
	if (wearing_heels && row >= (cuff_pose == 1 ? 1948.0 : 2168.0)) {
		const int sole = 1 << 6;
		int band = cuff_pose == 1 ? 0 : 1;
		if ((worn_slots & sole) != 0) {
			band = (advanced_slots & sole) != 0 ? 2 : 3;
		}
		float atlas_height = float(textureSize(heel_plates, 0).y);
		vec2 heel_uv = vec2(UV.x, (row - 1936.0 + 496.0 * float(band)) / atlas_height);
		vec4 shoe = textureGrad(heel_plates, heel_uv, dFdx(UV) * vec2(1.0, height / atlas_height),
			dFdy(UV) * vec2(1.0, height / atlas_height)) * tint;
		float seam = cuff_pose == 1 ? 1948.0 : 2168.0;
		COLOR = mix(COLOR, shoe, smoothstep(seam, seam + 22.0, row));
	}
}
