shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float frost=0.;
uniform float strength=1.;
varying flat vec4 stamp;

void vertex() {
	stamp=INSTANCE_CUSTOM;
	float t=stamp.x;
	float seed=stamp.y;
	float size=stamp.z;
	vec3 at=MODEL_MATRIX[3].xyz;
	vec3 dir=MODEL_MATRIX[0].xyz;
	vec3 side=MODEL_MATRIX[2].xyz;
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 up=INV_VIEW_MATRIX[1].xyz;
	vec3 centre=at;
	vec3 x=right;
	vec3 y=up;
	if(stamp.w<.25) {
		centre+=vec3(.634,.421+.282*seed,.219)*t-dir*t*.316;
		centre.y+=.067+sin(t*3.14)*.239*size;
		float width=(.614+2.612*t)*(.593+.745*size)*(.731+.56*seed);
		x*=width;
		y*=width*.73;
	} else if(stamp.w<.75) {
		float diameter=(.617+1.434*t)*(.527+.526*size)*(.835+.316*seed);
		centre-=dir*t*.273;
		x=dir*diameter*(1.028+t*.215);
		y=side*diameter;
	} else {
		// Ballistic arc through a 0.371 second flight. Sizes are in map units.
		float angle=seed*6.283185;
		float seconds=t*.371;
		vec3 spray=side*sin(angle)*1.482-dir*(1.16+cos(angle)*1.203);
		float vertical=1.825+cos(angle)*.413;
		centre+=(spray*size+vec3(.0,vertical-4.905*seconds,.0))*seconds;
		x*=.038+.061*size;
		y*=.047+.097*size*abs(1.-t*2.);
	}
	vec3 point=centre+x*VERTEX.x+y*VERTEX.y;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);
}

void fragment() {
	float age=stamp.x;
	float seed=stamp.y;
	float force=stamp.z;
	float fade=smoothstep(.0,.061,age)*(1.-age);
	vec2 q=UV-.5;
	vec4 noise=texture(grain,.214*UV+vec2(seed,age*.061));
	float r=length(q)*2.;
	if(stamp.w<.25) {
		float silhouette=1.-smoothstep(.014,.917,r+.614*(noise.x-.5)+.24*(noise.y-.5));
		ALBEDO=mix(vec3(.967,.798,.593),vec3(.884,.884,.923),frost);
		ALPHA=silhouette*(.684+.371*noise.x)*fade*(1.-.68*age)*force*strength;
	} else if(stamp.w<.75) {
		float turbulence=texture(grain,.097*UV+vec2(seed,.413+age*.032)).g;
		float radius=r+.438*(noise.x-.5)+.264*(turbulence-.5)+.25*(noise.y-.5);
		float rim=abs(.712-radius);
		float ring=(1.-smoothstep(.015,.146,rim))*smoothstep(.182,.634,turbulence);
		float foam=(1.-smoothstep(.18,.918,radius))*smoothstep(.342,.712,noise.y+.287*(noise.b-.5))*(1.-age);
		ALBEDO=vec3(.773,.918,.898);
		ALPHA=max(ring*.684,foam*1.12)*(.78+.34*noise.x)*fade*strength*(1.-smoothstep(.78,1.,r));
	} else {
		ALBEDO=vec3(.814,.949,.922);
		ALPHA=(1.-smoothstep(.37,.96,r))*fade*strength;
	}
}
