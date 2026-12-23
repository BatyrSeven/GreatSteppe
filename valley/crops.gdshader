shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

uniform float growth = .66;
uniform float ripeness = 0.;
uniform float atlas = 0.;
uniform float frost = 0.;
varying float h;
varying flat float leaf;
varying flat float ear;

void vertex() {
	// Wheat, leaves and ears meet at the same point even under a gust.
	ear=float(COLOR.a<.48);
	leaf=float(COLOR.a>=.48 && COLOR.a<.85);
	if(ear>.5){
		float fill=smoothstep(.341,.881,ripeness)*smoothstep(.339,.82,growth);
		// The head follows its stem when turning from seedling to grain.
		VERTEX-=(COLOR.rgb-.5)*((1.-fill)/1.718);
		if(fill<.001) VERTEX=vec3(0.);
	}
	h=max(0.,VERTEX.y-.14);
	vec2 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	float gust=sin(dot(p,vec2(1.609,.565))-TIME*2.2)+.42*cos(p.x*2.51-p.y*2.37-TIME*3.1);
	VERTEX.y=.112+h*growth;
	VERTEX.xz+=h*h*growth*gust*vec2(.193,.091);
}
void fragment() {
	vec2 uv=clamp((fract(UV*4.)-.03125)/.9375,vec2(0.),vec2(1.));
	float blade=abs(uv.x-.5)*2.;
	float maturity=clamp(ripeness,0.,1.);
	float plot=dot(COLOR.rgb,vec3(.424,.478,.098));
	vec3 seedling=mix(vec3(.241,.40,.086),vec3(.591,.762,.228),plot);
	vec3 straw=mix(COLOR.rgb,vec3(.783,.586,.236),.537);
	vec3 color=mix(seedling,straw,maturity);
	float leaves=.99-.227*leaf+.119*leaf*(1.-uv.y);
	float exposure=smoothstep(.0,.355,h*growth);
	color*=leaves*(.552+.446*exposure)*(.923+.108*blade);
	color+=vec3(.039,.098,.056)*(1.-maturity)*(.8+leaf*.23);
	if(ear>.5){
		float stripe=1.-uv.y;
		float bands=1.-smoothstep(.059,.139,fwidth(stripe));
		float nodes=cos((stripe*5.-blade*.381)*6.28318);
		vec3 head=mix(vec3(.734,.624,.243),vec3(.972,.755,.412),(COLOR.a-.064)/.372);
		color=head*(.934+.071*stripe+.134*nodes*bands);
	}
	color=mix(color, vec3(.615,.681,.778),frost*.821);
	ALBEDO=mix(color,color*.64+vec3(.33,.242,.202),atlas*.6);
}
void light() {
	float illumination=.571+.429*abs(dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT+=vec3(.491,.529,.586)+vec3(.86,.723,.541)*illumination*ATTENUATION;
}
