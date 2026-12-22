shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float phase;
uniform bool ochre=false;
uniform bool boztau=false;
uniform int crest=0;
void vertex() {
	float t = TIME*3.4+phase-UV.x*7.;
	VERTEX.z+=UV.x*(sin(t)*.19+sin(t*1.64+UV.y*2.)*.055);
	VERTEX.y+=UV.x*(sin(t+.5)*.065-.1);
	VERTEX.x-=smoothstep(0.67,1.,UV.x)*(.40-abs(UV.y-.5)*.8);
}
float line_distance(vec2 p,vec2 a,vec2 b) {
	vec2 d=b-a;
	return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.,1.));
}
void fragment() {
	vec2 p=abs((UV-vec2(.33,.50))*vec2(1.63,1.));
	float band = min(UV.y,1.-UV.y);
	float diamond = abs(p.x+p.y-.24);
	float ink = max(1.-smoothstep(.018,.037,diamond),1.-smoothstep(.012,.036,abs(band-.08)));
	ink = max(ink,1.-smoothstep(.068,.09,p.x+p.y));
	vec3 field=ochre?vec3(.71,.22,.083):vec3(.03,.36,.382);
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
	ALBEDO=mix(field,vec3(.995,.82,.35),ink);
	EMISSION=ALBEDO*.19;
}
