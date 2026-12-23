uniform sampler2D elevation : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float extent;
uniform float atlas = 0.;
uniform float frost = 0.;
varying vec3 world;

vec2 grid_uv(vec2 p) {
	float n = float(textureSize(elevation, 0).x);
	vec2 core=clamp(p,vec2(-80.),vec2(80.));
	return (core*6.4+(p-core)*2.)/n + .5;
}

// Thin bands drawn in world space. Integrate the subpixel width and fade
// the pattern before it reaches the sampling limit at a grazing angle.
float quill(float s, float width) {
	float a=clamp(fwidth(s),.002,1.);
	float distance_to_ink=abs(fract(s)-.5);
	float reach=max(.0,width-.46*a);
	float end=width+.58*a;
	float line=1.-smoothstep(reach,end,distance_to_ink);
	return line*min(1.,width/(.46*a))*(1.-smoothstep(.24,.6,a));
}
