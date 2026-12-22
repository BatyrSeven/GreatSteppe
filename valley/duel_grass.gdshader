shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float frost=0.;
uniform float time=0.;
varying vec3 color;
void vertex() {
	vec3 base=MODEL_MATRIX[3].xyz;
	float breeze=sin(time*2.17+base.x*1.331+base.z)*.072+sin(time*3.8+base.x)*.036;
	float h=UV.y;
	VERTEX.x+=h*h*(.083+breeze);
	VERTEX.y*=1.-frost*.4;
	float w=textureLod(grain,base.xz*.044,0.).r;
	color=mix(vec3(.224,.247,.094),vec3(.542,.431,.178),w)*(.713+.441*h);
	color=mix(color,vec3(.796,.68,.364),COLOR.r*.782);
	color=mix(color,vec3(.519,.481,.365),frost*(.28+.27*h));
	NORMAL=vec3(0.,1.,0.);
}
void fragment() {
	ALBEDO=color*(.692+.217*UV.y);
	EMISSION=color*.104;
}
