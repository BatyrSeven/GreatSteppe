shader_type canvas_item;
render_mode unshaded;

uniform float phase = -1.;
uniform float stroke = 1.;

void fragment() {
	vec2 d = vec2(0.00245,0.00364)*stroke;
	vec4 face = texture(TEXTURE,UV);
	float edge = texture(TEXTURE,UV-d*vec2(1.03,2.32)).a;
	edge += texture(TEXTURE,UV-d*vec2(-.46,1.54)).a;
	edge += texture(TEXTURE,UV-d*vec2(.25,.86)).a;
	edge += texture(TEXTURE,UV-d*vec2(-1.0,2.92)).a;
	float alpha = (1.-face.a)*edge*.162;
	float a = alpha+face.a;
	vec3 rgb = face.rgb;
	float x = UV.x - .27*(1.-UV.y);
	float shine = 1.-smoothstep(.0,.147,abs(x-phase));
	rgb += vec3(.167,.124,.081)*shine*face.g;
	COLOR = vec4((rgb*face.a+vec3(.016,.023,.019)*alpha)/max(.001,a),a);
}
