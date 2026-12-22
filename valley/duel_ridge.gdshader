shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float frost=0.;
varying vec3 p;

float mountain(vec2 a) {
	float v=textureLod(grain,a*.006,0.).r;
	float ridge=1.-abs(2.*v-1.);
	float e=textureLod(grain,a*.017,0.).r;
	float fine=textureLod(grain,a*.0045,0.).g;
	return (.26+.47*ridge*ridge+.29*e+.123*fine);
}

varying vec3 slope;
float height_at(vec2 q) {
	float k=-q.y;
	float zone=.59*exp(-pow(abs((k-28.)/11.),2.))+.88*exp(-pow(abs((k-57.)/18.),2.))+exp(-pow(abs((k-106.)/21.),2.));
	float crest=.74-.28*exp(-pow(abs((q.x+5.)/12.),2.))+.19*cos(q.x*.196);
	float h=mountain(q+vec2(37.,.0))*(.093+.151*crest)*k*zone;
	return h*smoothstep(12.,25.,k)-.124;
}
void vertex() {
	vec2 q=VERTEX.xz;
	VERTEX.y=height_at(q);
	slope=normalize(vec3(height_at(q-vec2(.318,0.))-height_at(q+vec2(.318,0.)),.636,
		height_at(q-vec2(0.,.318))-height_at(q+vec2(0.,.318))));
	p=VERTEX;
}
void fragment() {
	vec3 n=normalize(cross(dFdx(p),dFdy(p)));
	if(n.y<0.) n=-n;
	n=normalize(mix(n,slope,.814));
	float d=-p.z;
	float g=texture(grain,p.xz*.052).r;
	float sunlight=dot(n,normalize(vec3(-.821,.16,.283)));
	vec2 face=vec2(p.x+.244*p.z,p.y-.21*p.z);
	vec4 rock=texture(grain,face*vec2(.071,.032));
	vec4 grainy=texture(grain,face*vec2(.026,.017));
	float w=smoothstep(-.07,.61,sunlight+g*.167+.351*rock.r+.181*grainy.g-.286);
	vec3 stone=mix(vec3(.101,.194,.304),vec3(.513,.422,.351),w);
	vec3 meadow=mix(vec3(.11,.205,.175),vec3(.421,.413,.175),w);
	vec3 tones=mix(meadow,stone,smoothstep(2.,7.,p.y+g));
	float high=9.34-frost*7.142;
	float snow=smoothstep(high,high+2.,p.y+g*2.6+n.y*2.-(1.-n.y)*1.23);
	tones=mix(tones,mix(vec3(.341,.446,.528),vec3(.921,.802,.691),w),snow);
	tones*=.716+.351*rock.r+.107*rock.g+.121*grainy.g;
	float haze=1.-exp(-d*.009);
	vec3 dust=mix(vec3(.806,.672,.507),vec3(.558,.635,.694),smoothstep(26.,93.,d));
	dust+=vec3(.123,.066,.0)*max(0.,1.-abs(p.x/d+.26)*2.);
	float low=exp(-abs(p.y)*.516);
	dust=mix(dust,vec3(.739,.773,.83),frost*.67);
	ALBEDO=mix(tones,dust,min(.84,haze+low*.416));
}
