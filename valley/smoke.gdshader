shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D eddies : filter_linear_mipmap, repeat_enable;
uniform float opacity = .469;
uniform float visibility = 1.;
varying float seed;

void vertex() {
	vec3 origin=MODEL_MATRIX[3].xyz;
	float size=length(MODEL_MATRIX[0].xyz);
	seed=dot(origin,vec3(.733,.089,.51));
	vec3 across=normalize(INV_VIEW_MATRIX[0].xyz);
	float h=1.-UV.y;
	vec3 point=origin+size*(across*VERTEX.x+vec3(1.,0.,.29)*(h*h*1.53+.15*h*sin(seed-TIME*1.4+h*8.)));
	point.y+=size*2.82*h;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);
}

void fragment() {
	float h=1.-UV.y;
	vec2 heat=vec2(UV.x*.42+seed, h*.91-TIME*.281);
	vec4 a=texture(eddies,heat);
	vec4 b=texture(eddies,heat*1.341+vec2(.41,-TIME*.146));
	float width=mix(.112,.442,h)*(.726+a.g*.622);
	float drift=(a.r+b.g-1.)*.33*h;
	float edge=abs(UV.x-.5+drift);
	float wisps=smoothstep(.321,1.352,a.b*.727+b.r*.712+.37*a.a);
	float density=(1.-smoothstep(.0,width,edge))*smoothstep(.0,.076,h)*(1.-smoothstep(.212,1.,h));
	ALBEDO=mix(vec3(.416,.404,.394),vec3(.917,.919,.889),h*.81+b.b*.291);
	ALPHA=density*opacity*visibility*(.438+.712*wisps);
}
