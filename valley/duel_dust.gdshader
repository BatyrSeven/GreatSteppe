shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float frost=0.;
varying vec2 phase;
void vertex() {
	phase=INSTANCE_CUSTOM.xy;
	vec3 column=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),1.);
	MODELVIEW_MATRIX=mat4(vec4(column.x,0.,0.,0.),vec4(0.,column.y,0.,0.),vec4(0.,0.,1.,0.),VIEW_MATRIX*MODEL_MATRIX[3]);
}
void fragment() {
	float age=phase.x;
	vec2 q=UV+vec2(phase.y,age*-.11);
	vec4 sample_a=texture(grain,q*.262);
	vec4 sample_b=texture(grain,q*.045+sample_a.xy*.022);
	float r=length((UV-.5)*2.);
	float shape=1.-smoothstep(.22,.94,r+.35*(sample_a.r-.5)+.12*(sample_b.g-.5));
	ALBEDO=mix(vec3(.904,.765,.598),vec3(.914,.871,.813),frost);
	ALPHA=shape*smoothstep(.0,.113,age)*pow(1.-age,1.98)*(.558+.316*sample_a.r+.22*sample_b.g);
}
