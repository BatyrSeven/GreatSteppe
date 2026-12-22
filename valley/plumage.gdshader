shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap, repeat_disable;
uniform float visibility=1.;
varying float shade;

void vertex() {
	shade=smoothstep(-.49,.86,(MODEL_NORMAL_MATRIX*NORMAL).y);
}

void fragment() {
	if (visibility<.998) {
		float screen=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584))));
		if (screen>visibility) discard;
	}
	vec3 color=texture(pigment,UV).rgb*COLOR.rgb;
	vec3 finish=texture(orm,UV).rgb;
	ALBEDO=color*mix(.77,.91,shade);
	AO=finish.r;
	ROUGHNESS=.163+.741*finish.g;
	SPECULAR=.312;
	EMISSION=color*.045;
	NORMAL_MAP=texture(weave,UV).rgb;
	NORMAL_MAP_DEPTH=.37;
}
