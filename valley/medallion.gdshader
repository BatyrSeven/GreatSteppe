shader_type canvas_item;
render_mode unshaded;

uniform vec4 square = vec4(0.0, 0.0, 0.3333333, 0.3333333);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Derivatives give the gilt rim a smooth one-pixel edge on all HUD scales.
	vec2 local = UV * 2.0 - 1.0;
	float dist = length(local);
	float aa = max(0.001, fwidth(dist)) * 0.55;
	float line = 0.024 + aa * 1.1;
	float inset = 0.99 - line;
	vec4 portrait = texture(TEXTURE, square.xy + (0.5 + local * 0.49) * square.zw);
	vec3 face = mix(vec3(.09,.215,.219) * (1.2-.5*dist),portrait.rgb,portrait.a);
	vec3 brass = mix(vec3(0.72, 0.47, 0.235), vec3(1.0, 0.92, 0.69),
			clamp(0.55 - 0.37 * local.x - 0.48 * local.y, 0.0, 1.0));
	float metal = smoothstep(inset - aa, inset + aa, dist) * (1.0 - smoothstep(0.99 - aa, 0.99 + aa, dist));
	vec3 inset_color = mix(face, vec3(0.069, 0.126, 0.132), smoothstep(inset - 0.021 - aa, inset - 0.021 + aa, dist));
	COLOR = tint * vec4(mix(inset_color, brass, metal), 1.0 - smoothstep(1.0 - aa, 1.0 + aa, dist));
}
