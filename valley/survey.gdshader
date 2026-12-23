shader_type canvas_item;
render_mode unshaded;
uniform sampler2D elevation : filter_linear, repeat_disable;
uniform sampler2D paths : filter_linear_mipmap, repeat_disable;
uniform sampler2D biome : filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

void fragment(){
	vec2 p=(UV-.5)*vec2(680.,450.);
	vec2 core=clamp(p,vec2(-80.),vec2(80.));
	vec2 q=.5+(core*6.4+(p-core)*2.)/float(textureSize(elevation,0).x);
	float h=texture(elevation,q).x;
	vec4 b=texture(biome,q);
	vec4 way=texture(paths,q);
	float flecks=texture(grain,p/66.).g-.5;
	float line=1.-smoothstep(.02,.095,abs(fract(h*.31)-.5));
	vec3 paper=mix(vec3(.77,.604,.37),vec3(.95,.82,.56),.39+.51*b.r);
	paper=mix(paper,vec3(.419,.294,.19),.77*b.g);
	paper*=1.-.16*line;
	paper=mix(paper,vec3(.34,.23,.16),way.r*.86);
	paper+=.16*flecks;
	vec3 river=vec3(.145,.368,.363)+.15*flecks;
	paper=mix(river,paper,smoothstep(-.5,.32,h));
	paper*=.89+.11*b.a;
	float d=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	COLOR=vec4(paper*(.75+.25*smoothstep(0.,.10,d)),1.);
}
