shader_type spatial;
render_mode diffuse_burley, specular_disabled;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float frost=0.;
varying vec3 p;
void vertex() {
	p=VERTEX;
}
void fragment() {
	vec2 q=p.xz;
	vec4 grass=texture(grain,q*.122);
	vec4 silt=texture(grain,q*vec2(.038,.131));
	vec4 grainy=texture(grain,q*.28);
	float verge=abs(q.y)+.5*grass.r+.52*silt.r+.24*grass.g;
	float edge=smoothstep(1.81,2.86,verge);
	float straw=smoothstep(.22,.836,silt.x*.637+grass.x*.59);
	vec3 field=mix(vec3(.318,.347,.131),vec3(.691,.548,.246),straw);
	vec3 sand=mix(vec3(.446,.319,.192),vec3(.796,.637,.432),.726*silt.g+.296*grass.g);
	vec3 color=mix(sand,field,edge);
	float flakes=texture(grain,q*vec2(.105,.282)).b;
	color=mix(color,vec3(.334,.283,.214),smoothstep(.69,.794,flakes)*.43);
	float path=1.-smoothstep(.15,.476,abs(abs(q.y)-.584)+silt.g*.163);
	color*=1.-.18*path;
	color=mix(color,vec3(.817,.861,.923),frost*(.59+edge*.262+.14*silt.x-.349*path));
	float track=sin(25.*p.z+silt.g*1.67)*.019;
	float marks=texture(grain,q*vec2(.013,.056)).b;
	float stones=smoothstep(.586,.742,marks+.094*grainy.a);
	float layers=.569+.218*grass.g+.196*grainy.b+.164*grass.x+.163*grass.a+track;
	ALBEDO=color*mix(.744,.571,frost)*layers*(1.-stones*.218);
	ROUGHNESS=.945;
}
