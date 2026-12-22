shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float frost = 0.;
uniform float atlas = 0.;
uniform bool sheltered = false;
varying vec3 local_point;
varying float up;

void vertex() {
	local_point=VERTEX;
	up=(MODEL_NORMAL_MATRIX*NORMAL).y;
}

void fragment() {
	vec3 color=texture(pigment,UV).rgb*COLOR.rgb;
	ivec2 tile=ivec2(floor(UV*4.));
	if (tile==ivec2(2,2)) color*=vec3(1.06,1.175,1.146);
	vec3 surface=texture(orm,UV).rgb;
	vec3 relief=texture(weave,UV).xyz;
	float snow=0.;
	if (!sheltered) {
		float wear=clamp(.5+relief.y-.5*surface.g,0.,1.);
		snow=smoothstep(.32,.91,up+wear*.14)*frost*COLOR.a*(1.-surface.b*.78);
		color=mix(color,vec3(.875,.891,.939),snow*.91);
		color*=mix(.735,1.,smoothstep(.03,.37,local_point.y));
	}
	ALBEDO=mix(color*.816,color*vec3(.74,.72,.71)+vec3(.22,.196,.163),atlas*.55);
	AO=surface.r;
	AO_LIGHT_AFFECT=.46;
	ROUGHNESS=mix(surface.g,.904,snow);
	EMISSION=color*surface.b*.18;
	if (COLOR.a>.026 && COLOR.a<.06) {
		float pulse=sin(TIME*11.+local_point.x*8.)*.146+cos(TIME*19.-local_point.y*17.)*.091;
		EMISSION=COLOR.rgb*(.643+pulse);
	}
	METALLIC=surface.b*(1.-snow);
	NORMAL_MAP=relief;
	NORMAL_MAP_DEPTH=.43*(1.-snow*.64)*(1.-atlas*.66);
}
