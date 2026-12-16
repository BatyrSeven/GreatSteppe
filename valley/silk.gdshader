shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float phase;
uniform bool ochre=false;
void vertex() {
	float t = TIME*3.4+phase-UV.x*7.;
	VERTEX.z+=UV.x*(sin(t)*.19+sin(t*1.64+UV.y*2.)*.055);
	VERTEX.y+=UV.x*(sin(t+.5)*.065-.1);
	VERTEX.x-=smoothstep(0.67,1.,UV.x)*(.40-abs(UV.y-.5)*.8);
}
void fragment() {
	vec2 p=abs((UV-vec2(.33,.50))*vec2(1.63,1.));
	float band = min(UV.y,1.-UV.y);
	float diamond = abs(p.x+p.y-.24);
	float ink = max(1.-smoothstep(.018,.037,diamond),1.-smoothstep(.012,.036,abs(band-.08)));
	ink = max(ink,1.-smoothstep(.068,.09,p.x+p.y));
	ALBEDO=mix(ochre?vec3(.71,.22,.083):vec3(.03,.36,.382),vec3(.995,.82,.35),ink);
	EMISSION=ALBEDO*.19;
}
