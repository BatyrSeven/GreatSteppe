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
