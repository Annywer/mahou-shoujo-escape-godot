shader_type canvas_item;
render_mode unshaded;

uniform sampler2D poses : filter_nearest, repeat_disable;
uniform int vertex_count;
uniform vec2 travel;
uniform float motion_frame;

vec3 sample_pose(int vertex, int frame) {
	int index = frame * vertex_count + vertex;
	int width = textureSize(poses, 0).x;
	return texelFetch(poses, ivec2(index % width, index / width), 0).rgb;
}

void vertex() {
	int first = int(floor(motion_frame));
	int second = int(ceil(motion_frame));
	vec3 pose = mix(sample_pose(VERTEX_ID, first), sample_pose(VERTEX_ID, second), fract(motion_frame));
	VERTEX += (pose.rg * 255.0 - vec2(128.0)) * travel / 127.0;
	COLOR.a *= pose.b;
}
