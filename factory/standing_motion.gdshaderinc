uniform sampler2D pose_field : filter_linear, repeat_disable;
uniform sampler2D gaze_field : filter_linear, repeat_disable;
uniform sampler2D chest_field : filter_linear, repeat_disable;
uniform sampler2D turn_field : filter_linear, repeat_disable;
uniform float torso_turn = 0.0;
uniform bool bound_figure = true;
uniform vec2 chest_offset = vec2(0.0);
uniform vec2 idle_pose = vec2(0.0);
uniform vec2 look = vec2(0.0);
uniform int eye_profile = -1;

vec2 standing_position(vec2 p) {
	vec4 shift = (textureLod(pose_field, p / vec2(662.0, 2410.0), 0.0) * 255.0 - 128.0) / 7.0;
	vec2 result = p + shift.xy * idle_pose.x + shift.zw * idle_pose.y;
	vec4 turn = (textureLod(turn_field, p / vec2(662.0, 2410.0), 0.0) * 255.0 - 128.0) / 7.0;
	float hips = 0.325 * torso_turn + 1.125 * sign(torso_turn) * max(abs(torso_turn) - 0.4, 0.0);
	result += turn.xy * torso_turn + turn.zw * hips;
	vec2 chest_uv = (p - vec2(80.0, 500.0)) / vec2(512.0, 400.0);
	vec2 weights = textureLod(chest_field, clamp(chest_uv, vec2(0.0), vec2(1.0)), 0.0).rg;
	result += chest_offset * (bound_figure ? weights.g : weights.r);
	vec2 eye = (p - vec2(212.0, 250.0)) / vec2(248.0, 100.0);
	if (eye_profile >= 0 && all(greaterThanEqual(eye, vec2(0.0))) && all(lessThanEqual(eye, vec2(1.0)))) {
		float weight = textureLod(gaze_field, vec2(eye.x, (float(eye_profile) + eye.y) / 7.0), 0.0).r;
		result += weight * vec2(6.0, 2.7) * look;
	}
	return result;
}
