shader_type spatial;
render_mode cull_disabled;
uniform vec4 pigment : source_color;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=world.xz/1.60;
	vec2 seam=abs(fract(p+0.5)-0.5)/max(fwidth(p),vec2(0.0001));
	float line=1.-smoothstep(.0,1.1,min(seam.x,seam.y));
	vec2 tile=floor(p);
	float shade=fract(sin(dot(tile,vec2(11.13,72.18)))*442.3)*.044;
	ALBEDO=pigment.rgb*(1.-.29*line+shade);
	ROUGHNESS=.83;
}