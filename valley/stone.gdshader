shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://valley/clearance.gdshaderinc"
uniform vec4 encampment;
uniform vec4 clan_camp;
uniform sampler2D pigment : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D weave : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap, repeat_disable;
uniform float atlas = 0.;
uniform float frost = 0.;
varying float altitude;
varying float top;
varying flat float dye;

void vertex() {
	vec2 p=MODEL_MATRIX[3].xz;
	VERTEX.y-=company_cover(p,.12)*1.29;
	vec2 dx=abs(p-encampment.xy);
	vec2 dz=abs(p-clan_camp.xy);
	if((encampment.w>.5 && dx.x<5.7 && dx.y<3.8) ||
		(clan_camp.w>.5 && dz.x<4.2 && dz.y<3.)) VERTEX.y-=120.;
	altitude=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
	top=(MODEL_NORMAL_MATRIX*NORMAL).y;
	dye=fract(sin(dot(p,vec2(.632,1.841)))*637.29);
}
void fragment() {
	vec3 base=texture(pigment,UV).rgb*COLOR.rgb;
	vec3 surface=texture(orm,UV).rgb;
	vec3 map=texture(weave,UV).rgb;
	float wet=1.-smoothstep(.028,.149,altitude+(map.g-.5)*.053);
	float snow=smoothstep(.344,.869,top+(surface.r-.872)*.36)*frost;
	float tone=dot(base,vec3(.21,.67,.12));
	vec3 col=mix(vec3(tone),base,.419)*mix(vec3(.49,.594,.716),vec3(.977,.941,.919),dye);
	col*=1.-.459*wet;
	col=mix(col,vec3(.591,.629,.674)*surface.r,snow);
	float light=smoothstep(.093,.794,top+.51*(surface.r-.849)+.15*map.g);
	vec3 stone=mix(vec3(.436,.28,.149),vec3(.891,.727,.542),light);
	ALBEDO=mix(col,stone*.572,atlas);
	EMISSION=atlas*stone*.438;
	AO=surface.r;
	ROUGHNESS=mix(surface.g,.218,wet*(1.-frost));
	NORMAL_MAP=map;
	NORMAL_MAP_DEPTH=.714*(1.-snow*.72);
}
