shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
uniform float phase;
uniform float exposure=1.;
uniform bool ochre=false;
uniform bool boztau=false;
uniform int crest=0;
varying float light_fold;
void vertex() {
	float billow=.8+.2*sin(1.43*TIME+phase);
	float t = TIME*3.9+phase-UV.x*9.2+UV.y*.66;
	float ripple=sin(t*1.49+UV.y*2.32);
	float hem=cos(12.5*UV.y+UV.x*4.+phase);
	VERTEX.z+=UV.x*(sin(t)*.275+ripple*.071)*billow;
	VERTEX.y+=UV.x*(sin(t+.5)*.103-.145+hem*.021);
	VERTEX.x-=smoothstep(.56,1.,UV.x)*(.49-abs(UV.y-.5)*.938)+UV.x*(1.-cos(t))*.066;
	light_fold=clamp(.96+.21*cos(t)*UV.x+.11*ripple+.066*hem,.61,1.2);
}
float line_distance(vec2 p,vec2 a,vec2 b) {
	vec2 d=b-a;
	return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.,1.));
}
void fragment() {
	vec2 p=abs((UV-vec2(.33,.50))*vec2(1.63,1.));
	float band = min(UV.y,1.-UV.y);
	float aa=clamp(fwidth(p.x)+fwidth(p.y),.006,.081);
	float lattice=abs(abs(p.x-.122)+abs(p.y-.122)-.124);
	float ink=max(1.-smoothstep(.022-aa*.5,.022+aa*.5,lattice),1.-smoothstep(.005,.022,abs(band-.039)));
	ink=max(ink,1.-smoothstep(.045,.066,p.x+p.y));
	vec3 field=ochre?vec3(.71,.22,.083):vec3(.037,.403,.478);
	if(boztau) {
		// A forked clan mark, legible from either side of the cloth.
		vec2 a=vec2(p.x,UV.y-.5);
		float mark=min(line_distance(a,vec2(0.,-.28),vec2(0.,.28)),
				line_distance(a,vec2(0.,.03),vec2(.235,-.16)));
		mark=min(mark,line_distance(a,vec2(.235,-.16),vec2(.235,-.28)));
		float edge=max(.01,.5*fwidth(mark));
		ink=max(1.-smoothstep(.04-edge,.04+edge,mark),1.-smoothstep(.014,.037,abs(band-.08)));
		field=vec3(.55,.077,.144);
	}
	if(crest>0) {
		// Six fictional line emblems painted on the same cloth in camp and in the field.
		vec2 a=vec2(p.x,UV.y-.5);
		float mark=line_distance(a,vec2(0.,.28),vec2(0.,.06));
		if(crest==1) {
			mark=min(mark,abs(length(a+vec2(0.,.102))-.166));
			field=vec3(.09,.30,.46);
		} else if(crest==2) {
			mark=line_distance(a,vec2(0.,.28),vec2(0.,-.27));
			mark=min(mark,line_distance(a,vec2(0.,-.24),vec2(.215,-.07)));
			mark=min(mark,line_distance(a,vec2(0.,-.045),vec2(.22,.127)));
			field=vec3(.07,.355,.185);
		} else if(crest==3) {
			mark=min(mark,line_distance(a,vec2(0.,.06),vec2(.25,-.173)));
			mark=min(mark,line_distance(a,vec2(.25,-.173),vec2(.05,-.1)));
			field=vec3(.48,.126,.049);
		} else if(crest==4) {
			mark=abs(abs(a.y)+.83*a.x-.212);
			mark=min(mark,line_distance(a,vec2(0.,.245),vec2(0.,-.245)));
			field=vec3(.197,.133,.365);
		} else if(crest==5) {
			mark=min(mark,line_distance(a,vec2(0.,.065),vec2(.219,.065)));
			mark=min(mark,line_distance(a,vec2(.219,.065),vec2(.115,-.234)));
			field=vec3(.38,.19,.077);
		} else {
			mark=line_distance(a,vec2(.119,.236),vec2(.119,-.236));
			mark=min(mark,line_distance(a,vec2(0.,0.),vec2(.247,0.)));
			field=vec3(.133,.238,.285);
		}
		float edge=max(.008,.43*fwidth(mark));
		ink=max(1.-smoothstep(.038-edge,.038+edge,mark),1.-smoothstep(.01,.035,abs(band-.08)));
	}
	vec3 stitch=vec3(1.,.8,.34);
	if (crest<0) {
		// Ochre wheel on linen identifies a public crossing.
		vec2 a=abs((UV-vec2(.328,.5))*vec2(1.845,1.));
		float wheel=abs(length(a)-.239);
		float spokes=min(abs(a.x-a.y)*.707,min(a.x,a.y));
		float line=min(wheel,max(length(a)-.241,spokes));
		float edge=max(.008,.36*fwidth(line));
		ink=1.-smoothstep(.026-edge,.032+edge,min(line,abs(band-.079)));
		field=vec3(.816,.726,.479);
		stitch=vec3(.446,.196,.066);
	}
	vec2 thread=UV*vec2(213.,113.);
	float clarity=1.-smoothstep(.21,.49,max(fwidth(thread.x),fwidth(thread.y)));
	float weave=clarity*.046*sin(thread.x*6.283)*sin(thread.y*6.283);
	ALBEDO=exposure*mix(field,stitch,ink)*(light_fold+weave);
}
void light() {
	float back=abs(dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT+=vec3(.671,.687,.703)+vec3(.44,.401,.35)*(.52+.48*back)*ATTENUATION;
}
