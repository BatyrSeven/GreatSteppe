shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://valley/field.gdshaderinc"
uniform float clock;
uniform float density;
uniform float pixel;
varying flat float strength;

void vertex() {
	// Periods close on 960 s, including advection by ten and three tiles.
	vec2 seed=INSTANCE_CUSTOM.xy;
	float start=INSTANCE_CUSTOM.z;
	float scale=INSTANCE_CUSTOM.w;
	float t=clock/960.;
	float cycles=107.+floor(scale*79.);
	float age=fract(start+cycles*t);
	float rock=sin(TAU*(seed.x+t*round(283.+scale*263.)));
	float curl=sin(TAU*(seed.y+t*round(176.+start*255.)));
	vec2 breeze=vec2(1.,.3);
	float gust_offset=.623*sin(TAU*t*96.);
	vec2 shift=breeze*(clock+gust_offset);
	vec2 centre=MODEL_MATRIX[3].xz;
	vec2 drift=vec2(.135*rock+.083*curl,.182*curl-.043*rock);
	vec2 local=mod(seed*96.+shift+drift-centre+48.,96.)-48.;
	vec2 p=centre+local;
	// The point of release has a fixed elevation during the fall. A rising
	// hillside in the path of a flake naturally occludes it through depth.
	float flight=age*(960./cycles);
	float travel=flight+gust_offset-.623*sin(TAU*(clock-flight)*.1);
	vec2 from=p-breeze*travel-drift;
	float ground=max(.0,textureLod(elevation,grid_uv(from),0.).r);
	float h=ground+11.9-age*12.8;
	vec3 centre3=vec3(p.x,h,p.y);
	float span=.029+scale*scale*.082;
	float width=max(span,2.16*pixel);
	float fades=smoothstep(.0,.131,age)*(1.-smoothstep(.88,.998,age));
	fades*=1.-smoothstep(34.,47.,length(local));
	float gust=.77+.22*cos(dot(p,vec2(.23,.13))-TAU*t*73.)+.106*rock;
	strength=density*fades*gust*min(1.,span/width)*(.54+.311*scale);
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 up=INV_VIEW_MATRIX[1].xyz;
	vec3 speed=vec3(1.+.27*curl,-cycles*(12.8/960.),.3+.41*rock);
	vec2 track=vec2(dot(right,speed),dot(up,speed));
	vec2 axis=track*inversesqrt(max(.001,dot(track,track)));
	vec2 q=mix(VERTEX.xy,vec2(-axis.y,axis.x)*VERTEX.x+axis*VERTEX.y,
		step(.001,dot(track,track)));
	q+=track*(VERTEX.y*.012/width);
	vec3 point=centre3+width*(right*q.x+up*q.y);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);
}
void fragment() {
	float r=length(UV-.5)*2.;
	ALBEDO=vec3(.96,.979,1.);
	ALPHA=(1.-smoothstep(.18,.985,r))*strength;
}
