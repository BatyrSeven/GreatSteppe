shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "res://valley/field.gdshaderinc"

void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p = world.xz;
	vec2 drift = vec2(.0,.235)*TIME;
	vec4 still = texture(grain,p/10.);
	vec4 flow = texture(grain,(p-vec2(0.,drift.y)+still.x*.24)*vec2(.048,.099));
	vec4 wave = texture(grain,(p+vec2(0.,drift.y*.48))*vec2(.067,.178));
	float depth = -texture(elevation,grid_uv(p)).r;
	float shallows = 1.-smoothstep(.0,.82,depth+still.x*.25);
	float glint = smoothstep(.67,.846,.38*flow.y+.27*wave.y+.35*flow.x);
	float foam = 1.-smoothstep(.018,.14,abs(depth-flow.x*.32));
	vec3 water = mix(vec3(.117,.414,.438),vec3(.34,.683,.593),shallows);
	water += .19*(flow.x-.5)+.108*(wave.y-.5)+.095*(flow.y-.5);
	water = mix(water,vec3(.235,.36,.475),frost*.88);
	water = mix(water,vec3(.355,.60,.578),atlas*.79);
	water += (foam*.23+glint*.66+smoothstep(.75,.87,wave.y)*.3)*(1.-atlas*.6);
	water=mix(water,vec3(.798,.89,.906),frost*smoothstep(.26,.7,shallows+.23*still.y));
	ALBEDO=water;
}
void light(){
	DIFFUSE_LIGHT+=(.58+.42*ATTENUATION);
}
