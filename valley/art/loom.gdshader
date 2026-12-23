shader_type canvas_item;
render_mode unshaded;

uniform vec2 span = vec2(1440.,810.);
uniform bool curtain = false;

// Small diamonds woven from stepped threads. The central part of the
// field is kept clear behind the title and its narrow secondary strokes.
float braid(vec2 p) {
	vec2 a = abs(fract(p / 54. + 0.5) - 0.5)*54.;
	float d = dot(a,vec2(1.0));
	float edge = min(abs(d-22.),abs(d-24.8));
	float arm = min(abs(abs(a.x-a.y)-6.),abs(d-12.));
	float join = min(arm,abs(min(a.x,a.y)-3.));
	float crossbar = max(join,abs(d-12.)-5.);
	return 1.-smoothstep(.36,1.38,min(min(edge,crossbar),abs(d-3.)));
}

void fragment() {
	vec2 p = UV * span;
	vec2 room = vec2(0.);
	if (curtain) room = vec2((p.x-277.)/460., (UV.y-.38)*1.6);
	else room = (UV-.5)*vec2(2.5,1.88);
	float radius = dot(room,room);
	vec2 q = curtain ? p : abs(p-span*.5);
	float facet = braid(q);
	float primary = braid(q*0.5);
	float thread = sin(p.x*1.93+p.y*2.23)*sin(p.x*1.57-p.y*.57);
	float shade = smoothstep(.0,1.82,radius);
	vec3 base = mix(vec3(.057,.194,.194),vec3(.019,.056,.075),shade);
	base += vec3(.138,.132,.078) * (.26*facet+.45*primary)*smoothstep(.035,1.08,radius);
	base += thread*.005;
	float opacity = 1.;
	if (curtain) {
		opacity = (.935+.061*shade)*(1.-smoothstep(.31,1.,UV.x));
		base *= .86;
	} else {
		float seam = min(min(p.x,p.y),min(span.x-p.x,span.y-p.y));
		base = mix(vec3(.02353,.0549,.07059),base,smoothstep(5.,86.,seam));
	}
	COLOR = vec4(base,opacity);
}
