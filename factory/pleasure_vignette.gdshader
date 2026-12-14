shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float level = COLOR.a;
	// Measure both axes against the shorter screen edge for an even rim.
	vec2 inset = min(UV, 1.0 - UV) * max(SCREEN_PIXEL_SIZE.x, SCREEN_PIXEL_SIZE.y) / SCREEN_PIXEL_SIZE;
	float depth = mix(0.045, 0.15, level);
	vec2 glow = 1.0 - smoothstep(vec2(0.0), vec2(depth), inset);
	float corner = glow.x * glow.y;
	float rim = glow.x + glow.y - corner;
	float highlight = 1.0 - smoothstep(0.0, depth * 0.30, min(inset.x, inset.y));
	vec3 rose = mix(vec3(0.88, 0.26, 0.51), vec3(1.0, 0.61, 0.74), 0.55 * highlight + 0.45 * corner);
	COLOR = vec4(rose, level * (0.40 * rim + 0.15 * corner + 0.06 * highlight));
}
