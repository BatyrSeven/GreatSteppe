shader_type sky;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float frost=0.;

void sky() {
	vec3 eye=EYEDIR;
	vec3 sun=normalize(vec3(-.227,.161,-1.));
	float radius=distance(sun,eye);
	float noon=smoothstep(.0,.284,eye.y);
	vec3 blue=mix(vec3(.134,.406,.576),vec3(.29,.428,.584),frost);
	vec3 amber=mix(vec3(1.,.814,.579),vec3(.91,.844,.778),frost);
	vec3 sky=mix(amber,blue,sqrt(noon));
	vec2 q=eye.xz/max(.056,eye.y+.031);
	float clouds=texture(grain,q*vec2(.054,.046)).r;
	clouds+=texture(grain,q*vec2(.03,.012)).g*.182;
	clouds+=texture(grain,q*.17).r*.153;
	float cloud=smoothstep(.638,.987,clouds)*smoothstep(.028,.16,eye.y);
	sky=mix(sky,mix(vec3(1.,.862,.706),vec3(.934,.938,.899),frost),.72*cloud);
	sky=mix(sky,vec3(1.,.862,.616),.85*exp(-radius*7.));
	sky=mix(sky,vec3(1.,.99,.868),.37*exp(-radius*33.));
	sky=mix(sky,vec3(1.,1.,.903),1.-smoothstep(.026,.028,radius));
	COLOR=mix(vec3(.289,.239,.172),sky,smoothstep(-.5,-.006,eye.y));
}
