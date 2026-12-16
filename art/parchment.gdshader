shader_type canvas_item;
render_mode unshaded;
varying vec2 pos;
uniform bool occupied = false;
uniform vec3 occupying;
void vertex(){
	pos = VERTEX;
}
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031,0.1030,0.0973));
	q += dot(q,q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}
float wash(vec2 p) {
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec2 a = floor(p);
	return mix(mix(hash(a),hash(a+vec2(1,0)),f.x),mix(hash(a+vec2(0,1)),hash(a+vec2(1)),f.x),f.y);
}
void fragment(){
	vec2 p = pos + vec2(1000);
	float n = 0.15*(wash(p/57.)-0.5) + 0.10*(wash(p/14.)-0.5) + 0.08*(wash(p/4.)-0.5);
	float grain = hash(floor(p*1.8));
	n += 0.078*(grain-0.5) + 0.032*(hash(floor(p*vec2(0.28,2.)))-0.5);
	if(occupied && fract((p.x+p.y)/11.)<0.35) COLOR.rgb = occupying*0.72;
	COLOR.rgb = clamp(COLOR.rgb * (1.0+n) + vec3(0.023,0.012,0.),vec3(0.),vec3(1.));
}
