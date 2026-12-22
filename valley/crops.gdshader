shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

uniform float growth = .66;
uniform float ripeness = 0.;
uniform float atlas = 0.;
uniform float frost = 0.;
varying float h;

void vertex() {
	h = max(0.,VERTEX.y-.156);
	vec2 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	float gust=sin(dot(p,vec2(1.609,.565))-TIME*2.2)+.42*cos(p.x*2.51-p.y*2.37-TIME*3.1);
	VERTEX.y=.134+h*growth;
	VERTEX.xz+=h*h*growth*gust*vec2(.269,.071);
}
void fragment() {
	float maturity=clamp(ripeness,0.,1.);
	vec3 seedling=vec3(.36,.504,.116)+COLOR.rgb*vec3(.166,.211,.078);
	vec3 straw=mix(COLOR.rgb,vec3(.841,.635,.297),.338);
	vec3 color=mix(seedling,straw,maturity)*mix(.706,1.083,smoothstep(.012,.365,h));
	color=mix(color, vec3(.615,.681,.778),frost*.821);
	ALBEDO=mix(color,color*.64+vec3(.33,.242,.202),atlas*.6);
}
void light() {
	float illumination=.493+.507*abs(dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT+=vec3(.526,.559,.611)+vec3(.91,.752,.569)*illumination*ATTENUATION;
}
