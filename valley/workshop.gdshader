shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float frost = 0.;
uniform float atlas = 0.;
uniform float haze = 0.;
uniform float flock = -1.;
uniform bool firing = true;
uniform bool sheltered = false;
uniform vec3 coat : source_color = vec3(.072,.401,.451);
uniform vec3 facing : source_color = vec3(.056,.263,.29);
uniform vec3 beard : source_color = vec3(.189,.122,.087);
uniform vec3 complexion : source_color = vec3(.926,.628,.394);
uniform vec3 helmet : source_color = vec3(.75,.769,.82);
uniform vec3 hair = vec3(1.);
uniform vec3 embroidery = vec3(1.);
varying vec3 local_point;
varying float up;

void vertex() {
	// Off-range animals carry no coverage in either the colour or shadow pass.
	if(flock>=0. && COLOR.a>flock) VERTEX=vec3(0.);
	local_point=VERTEX;
	up=(MODEL_NORMAL_MATRIX*NORMAL).y;
}

void fragment() {
	vec3 color=texture(pigment,UV).rgb*COLOR.rgb;
	ivec2 tile=ivec2(floor(UV*4.));
	if (sheltered && flock<0.) {
		if (abs(COLOR.a-.617)<.009) {
			// Short hair lies flatter on the horse than on the pack animals.
			// Preserve leg markings but soften the seams between muscle groups.
			vec3 sable=vec3(.697,.597,.474)*COLOR.rgb;
			color=mix(color,sable,.534)*hair;
		} else if (tile==ivec2(1,3) && COLOR.a>.98) color*=hair;
		if (abs(COLOR.a-.452)<.009) color*=coat;
		if (abs(COLOR.a-.531)<.009) color*=facing;
		if (abs(COLOR.a-.731)<.009) color*=beard;
		if (abs(COLOR.a-.87)<.009) color*=complexion;
		if (abs(COLOR.a-.306)<.009) color*=helmet;
		if (COLOR.a>.20 && COLOR.a<.23) color=mix(color,color.bgr,smoothstep(.77,1.25,embroidery.r))*embroidery;
		if (tile==ivec2(1,0) || tile==ivec2(2,0)) color*=embroidery;
	}
	if (tile==ivec2(2,2)) color*=vec3(1.06,1.175,1.146);
	vec3 surface=texture(orm,UV).rgb;
	vec3 relief=texture(weave,UV).xyz;
	float snow=0.;
	if (!sheltered) {
		float wear=clamp(.5+relief.y-.5*surface.g,0.,1.);
		vec3 q=local_point*4.8;
		float drifts=sin(q.x+.79*q.z)+sin(2.18*q.z+q.y-.72*q.x);
		float edge=up+(wear-.65)*.77+drifts*.151+surface.r*.47;
		snow=smoothstep(.872,1.48,edge)*frost*COLOR.a*(1.-surface.b*.78);
		color=mix(color,vec3(.719,.749,.841),snow*.929);
		color*=mix(.735,1.,smoothstep(.03,.37,local_point.y));
		// Shallow irrigation ditches. The canal walls shade the banks. The
		// moving highlight follows the bed and stops under a skin of ice.
		if (tile==ivec2(2,2) && abs(COLOR.a-.144)<.008) {
			float crosswise=abs(fract(UV.x*4.)-.5);
			float centre=1.-smoothstep(.123,.469,crosswise);
			float flow=local_point.z*11.13-TIME*1.56;
			float wave=sin(flow+42.1*local_point.x)+.641*sin(2.36*flow-36.5*local_point.x);
			float ice=smoothstep(.24,.979,frost);
			float glint=centre*(.5+.27*wave)*(1.-ice);
			color=mix(vec3(.106,.211,.206),vec3(.246,.427,.398),centre);
			color+=vec3(.068,.149,.168)*glint*glint;
			color=mix(color,vec3(.447,.588,.671)*(.821+.25*centre),ice);
			surface=vec3(.941,.297+.291*ice,.031);
			relief=vec3(.5+.054*glint,.5+wave*.047*(1.-ice),1.);
		}
	}
	ALBEDO=mix(color*.816,color*vec3(.74,.72,.71)+vec3(.22,.196,.163),atlas*.55);
	AO=surface.r;
	AO_LIGHT_AFFECT=.46;
	ROUGHNESS=mix(surface.g,.904,snow);
	ALBEDO*=1.-haze;
	EMISSION=vec3(.712,.581,.492)*haze;
	if (flock<0. && COLOR.a>.026 && COLOR.a<.06) {
		ALBEDO*=vec3(.09,.15,.18);
		if (firing) {
			float x=local_point.x+local_point.z*.19;
			float h=local_point.y;
			float pulse=sin(TIME*10.3+x*16.)*.166+cos(TIME*16.1-h*17.)*.127;
			float drift=x+.031*sin(TIME*6.73-h*12.);
			float tongue=sin(35.*drift+TIME*3.1+h*3.)+.481*cos(52.*drift-TIME*4.73);
			float fire=1.-smoothstep(.107,.472+.133*pulse,h-.084*tongue-.04*pulse);
			float heat=clamp(fire+.08*pulse,.0,1.);
			vec3 flame=vec3(1.21*heat,.47*heat*heat*heat,.116*pow(heat,5.));
			EMISSION=COLOR.r<.3 ? flame*(.741+pulse)+vec3(.134,.024,.0)*(1.-smoothstep(.212,.77,h)) : COLOR.rgb*(.847+pulse);
		}
	}
	METALLIC=surface.b*(1.-snow)*(1.-haze);
	NORMAL_MAP=relief;
	float depth=sheltered && abs(COLOR.a-.617)<.009 ? .188 : .43;
	NORMAL_MAP_DEPTH=depth*(1.-snow*.64)*(1.-atlas*.66);
}
