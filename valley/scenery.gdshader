shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
uniform vec4 encampment;
uniform vec4 clan_camp;
uniform bool timber = false;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float atlas = 0.;
uniform float frost = 0.;
varying vec3 tint;
varying vec3 world;
void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float wind=sin(dot(world.xz, vec2(.68,.35))+TIME*2.62)+.35*sin(world.x*1.5+TIME*4.);
	if (!timber) { VERTEX.x+=wind*UV.y; }
	vec2 d=abs(MODEL_MATRIX[3].xz-encampment.xy);
	vec2 q=abs(MODEL_MATRIX[3].xz-clan_camp.xy);
	if(clan_camp.w>.5 && q.x<4.2 && q.y<3.) VERTEX.y-=50.;
	if(encampment.w>.5 && d.x<5.7 && d.y<3.8) VERTEX.y-=50.;
	tint=COLOR.rgb;
}
void fragment() {
	float cover=smoothstep(.57,.9,(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y);
	vec3 color=tint;
	if (timber) {
		vec4 grain_lines = texture(grain, world.xz*vec2(1.24,.089)+world.y*.24);
		color *= 1.0+(grain_lines.x-.5)*.22+(grain_lines.y-.5)*.24+(grain_lines.a-.5)*.13;
	} else {
		float leaf=UV.x;
		vec4 noise=texture(grain,vec2(world.x+world.z*.63,world.z-world.y*.71)*.18);
		color*=1.+leaf*((noise.x-.5)*.28+(noise.y-.5)*.57+(noise.z-.5)*.41);
		color+=leaf*vec3(.149,.155,.035)*smoothstep(.50,.69,noise.y);
		color=mix(color,vec3(.62,.63,.59)*(.65+tint.g*.5),frost*leaf*.79);
	}
	color=mix(color,vec3(.91,.943,1.),cover*frost*.61);
	color=mix(color,color*.52+vec3(.405,.31,.17),atlas*.85);
	ALBEDO=color;
}
void light() {
	float nl=max(dot(NORMAL,LIGHT),0.);
	DIFFUSE_LIGHT+=vec3(.53,.56,.621)+vec3(.86,.77,.65)*nl*ATTENUATION;
}
