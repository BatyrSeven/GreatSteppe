shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float frost = 0.0;
uniform float atlas = 0.0;
uniform bool livestock = false;
varying vec3 tint;
varying vec3 pos;
varying float up;

void vertex() {
	tint=COLOR.rgb;
	pos=VERTEX;
	up=NORMAL.y;
}
void fragment() {
	vec4 n=texture(grain,vec2(pos.x+pos.z*.55,pos.z+pos.y*2.3)/7.);
	vec3 col=tint*(.90+.11*n.y+.06*n.x+.04*n.z);
	if (!livestock) {
		float snow=clamp((up-.35)*1.2+n.x*.3,0.,1.)*frost;
		col=mix(col,vec3(.90,.916,.94),snow*.84);
		col*=mix(.72,1.,smoothstep(0.,.48,pos.y));
	}
	ALBEDO=mix(col,col*vec3(.75,.72,.68)+vec3(.232,.173,.122),.64*atlas);
}
void light() {
	float k=max(0.,dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT+=vec3(.56,.565,.60)+vec3(.92,.82,.676)*k*ATTENUATION;
}
