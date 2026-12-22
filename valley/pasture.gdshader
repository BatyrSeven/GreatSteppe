shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
#include "res://valley/field.gdshaderinc"
uniform sampler2D canopy : filter_linear_mipmap, repeat_disable;
uniform sampler2D contact : filter_linear_mipmap, repeat_disable;
uniform vec4 herd[5];
uniform sampler2D biome : filter_linear_mipmap, repeat_disable;
uniform sampler2D paths : filter_linear_mipmap, repeat_disable;
uniform sampler2D reachable : filter_linear, repeat_disable;
uniform bool show_march = false;
uniform bool closed = false;
uniform int relations = 0;
uniform int control_state = 0;
uniform vec4 districts[5];
uniform vec4 allegiances[5];
uniform vec4 encampment;
uniform vec4 clan_camp;
uniform bool moving_camp = false;
uniform vec4 convoy_frame;
uniform vec4 pastures[30];
// Projected share of the herd that can feed here. Negative means no grazing right.
uniform float pasture_cover[30];
uniform float borders = 1.;
uniform float commerce = 0.;
varying vec3 normal_w;

void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 uv = grid_uv(world.xz);
	float texel = 1./float(textureSize(elevation,0).x);
	world.y = textureLod(elevation,uv,0.).r;
	vec2 plot=abs(world.xz-encampment.xy)-vec2(5.4,3.6);
	float clearing=encampment.w*(1.-smoothstep(0.,1.2,max(plot.x,plot.y)));
	world.y=mix(world.y,encampment.z,clearing);
	vec2 ring=abs(world.xz-clan_camp.xy)-vec2(3.85,2.65);
	world.y=mix(world.y,clan_camp.z,clan_camp.w*(1.-smoothstep(0.,.9,max(ring.x,ring.y))));
	VERTEX.y = world.y;
	vec2 a = vec2(texel,0.);
	float west = textureLod(elevation,uv-a.xy,0.).r;
	float east = textureLod(elevation,uv+a.xy,0.).r;
	float north = textureLod(elevation,uv-a.yx,0.).r;
	float south = textureLod(elevation,uv+a.yx,0.).r;
	vec2 step_size = mix(vec2(.3125),vec2(1.),step(vec2(80.),abs(world.xz)));
	normal_w = normalize(vec3((west-east)/step_size.x,1.,(north-south)/step_size.y));
	normal_w=normalize(mix(normal_w,vec3(0.,1.,0.),clearing));
	NORMAL = normal_w;
}
void fragment(){
	vec2 p = world.xz;
	vec2 uv = grid_uv(p);
	vec4 bio = texture(biome,uv);
	vec4 trail = texture(paths,uv);
	vec4 n = texture(grain,p/18.);
	vec4 d = texture(grain,vec2(p.x*.678+p.y*.21,p.y-p.x*.4)/7.6);
	vec3 norm = normalize(normal_w);
	float speckle = dot(n.yzw-.5,vec3(.22,.24,.25))+dot(d.xzw-.5,vec3(.09,.19,.23));
	float fertile = clamp(bio.r+.32*(n.x-.5)+.55*speckle,0.,1.);
	vec3 grass = mix(vec3(.83,.66,.35), vec3(.56,.60,.255),smoothstep(.04,.68,fertile));
	grass = mix(grass,vec3(.30,.488,.269),smoothstep(.65,1.,fertile));
	float cliff = smoothstep(.17,.91,bio.g+speckle*.96);
	vec3 rock = mix(vec3(.275,.30,.358),vec3(.65,.556,.438),n.x*.47+d.y*.3+n.y*.28);
	rock+=.1*(d.x-.5)+.11*(n.z-.5);
	vec3 ground = mix(grass,rock,cliff);
	vec4 crags = texture(grain, vec2(p.x*.77+p.y*.33,world.y*.71+p.y*.28)/14.0);
	rock = mix(rock,vec3(.285,.314,.369),.4*crags.x);
	rock += .24*(crags.y-.5)+.14*(crags.z-.5);
	ground=mix(ground,rock,cliff);
	float blanket = .47*n.x+.22*fertile+.30*norm.y+.3*d.x-.19*bio.g;
	float ice = max(bio.b, frost*(.19+.81*smoothstep(.64,.96,blanket)));
	ground = mix(ground,vec3(.925,.94,.988),smoothstep(.12,.85,ice+speckle*.82));
	// Two narrow wheel ruts and a broken centre ridge.
	float track = trail.g*4.+speckle*.84 + .31*(d.x-.5);
	float ruts = smoothstep(.06,.19,abs(track-.397));
	float upland=smoothstep(2.0,6.0,world.y);
	vec3 dust = mix(vec3(.748,.583,.374),vec3(.855,.706,.499),ruts);
	dust=mix(dust,vec3(.68,.56,.413)+speckle*.48,.85*upland);
	ground = mix(ground,dust,clamp(trail.r+(n.y-.5)*.46*trail.r,0.,1.)*.93);
	ground *= 1.+speckle*(1.-ice*.44);
	float clouds = smoothstep(.57,.92,texture(grain,p/204.+vec2(TIME*.0018,TIME*.0007)).x);
	ground *= mix(vec3(1.),vec3(.795,.843,.927),clouds);
	// Political tint and contours stay locked to the geography at every bearing.
	float edge = (trail.a-.5)*12.;
	float aa = max(.04,fwidth(edge));
	float hatch = abs(fract((p.x+p.y*.49)*.96+n.x*.21)-.5);
	float ring = abs(fract(world.y*.42)-.5);
	vec3 paper = mix(vec3(.92,.786,.558),vec3(.927,.58,.383),smoothstep(-aa,aa,edge)*borders);
	paper += .38*speckle+.097*(d.x-.5);
	paper *= 1.-.122*(1.-smoothstep(.018,.055+fwidth(world.y)*.45,ring))-.14*cliff*(1.-smoothstep(.05,.13,hatch));
	paper = mix(paper,vec3(.49,.30,.16),trail.r*.7);
	paper = mix(paper,vec3(1.,.93,.80),ice*.67);
	if (relations>0) {
		vec3 polity=relations==3 ? vec3(.98,.26,.18) : (relations==2 ? vec3(.32,.75,.59) : vec3(.96,.62,.28));
		paper=mix(vec3(.93,.825,.613),polity,smoothstep(-aa,aa,edge));
	}
	if(control_state==2) paper=mix(paper,vec3(.35,.77,.67),smoothstep(-aa,aa,edge)*.89);
	ground = mix(ground,paper,atlas);
	if(control_state==1 && edge>0.) {
		float stripes=1.-smoothstep(.075,.1,abs(fract((p.x+p.y)*.33)-.5));
		ground=mix(ground,mix(vec3(.16,.59,.51),vec3(.98,.46,.17),stripes),.085+.36*atlas);
	}
	ground = mix(ground, vec3(.48,.535,.642),smoothstep(5.,17.,world.y)*.23*(1.-atlas));
	float line=(1.-smoothstep(.15,.22+aa,abs(edge)))*borders*mix(.5,1.,atlas);
	ground=mix(ground,vec3(.44,.162,.082),line);
	ground=mix(ground,vec3(1.,.83,.43),line*(1.-smoothstep(.035,.09+aa*.25,abs(edge))));
	if(borders>0. && (abs(p.x)>75. || p.y>70.)) {
		// The surrounding oasis and two villages share the city's policy.
		vec2 warped=p+texture(grain,p/78.).xy*5.4-2.7+(d.xy-.5)*.58;
		for(int i=0;i<5;i++) {
			vec4 district=districts[i];
			vec2 dst=(warped-district.xy)/district.zw;
			float frontier=(length(dst)-1.)*district.w;
			float px=max(.08,fwidth(frontier));
			vec4 politics=allegiances[i];
			vec3 tint=politics.rgb;
			float inside=1.-smoothstep(-px,px,frontier);
			float thickness=.3+.48*px;
			float bound=1.-smoothstep(thickness*.4,thickness+px,abs(frontier));
			if(politics.a>.5) {
				float occupation=1.-smoothstep(.17,.24,abs(fract((p.x+p.y)*.097)-.5));
				tint=mix(tint,vec3(.18,.70,.61),occupation*.82);
			}
			ground=mix(ground,tint,inside*borders*mix(.07,.36,atlas));
			ground=mix(ground,tint*.64,bound*borders*.92);
			ground=mix(ground,vec3(1.,.80,.43),bound*bound*borders*.62);
		}
	}
	float route = (1.-smoothstep(.13,.28+aa,trail.b*4.))*commerce;
	route *= mix(.74,1.,sin((p.x-p.y)*4.8-TIME*2.0)*.5+.5);
	ground = mix(ground,vec3(.99,.695,.18),route);
	float shade=texture(contact,p/128.+.5).r;
	float trees=texture(canopy,p/1024.+.5).r;
	if (encampment.w>.5 && all(lessThan(abs(p-encampment.xy),vec2(5.8,3.9)))) trees=0.;
	if (clan_camp.w>.5 && all(lessThan(abs(p-clan_camp.xy),vec2(4.32,3.13)))) trees=0.;
	shade=max(shade,trees*.93);
	if (length(p-herd[2].xy)<9.) {
		for (int i=0;i<5;i++) {
			vec2 q=p-herd[i].xy;
			vec2 axis=herd[i].zw;
			float dist=length(vec2(dot(q,axis)*.82,dot(q,vec2(axis.y,-axis.x))*1.95));
			shade=max(shade,1.-smoothstep(.24,1.13,dist));
		}
	}
	ground *= 1.-shade*mix(.34,.19,atlas);
	if (show_march) {
		vec2 reach_uv=p/float(textureSize(reachable,0).x)+.5;
		float mask=texture(reachable,reach_uv).r;
		float line_width=.032+.49*fwidth(mask);
		float rim=1.-smoothstep(line_width,line_width+.068,abs(mask-.5));
		float tint=smoothstep(.36,.7,mask);
		ground=mix(ground*vec3(.78,.765,.82),ground*vec3(.87,1.05,1.03)+vec3(.006,.053,.083),tint);
		if (closed && edge>0.) ground=mix(ground,vec3(.72,.28,.205),.135);
		ground=mix(ground,vec3(.53,.98,.83),rim*.79);
	}
	if (moving_camp) {
		// Match the simulation's first matching meadow in the overlap.
		float available=1.;
		float footprint=max(length(dFdx(p)),length(dFdy(p)));
		for (int i=0;i<30;i++) {
			vec4 pasture=pastures[i];
			if(any(greaterThan(abs(p-pasture.xy),pasture.zw+4.*footprint))) continue;
			float area=length((p-pasture.xy)/pasture.zw);
			bool locked=pasture_cover[i]<0.;
			vec3 dye=locked ? vec3(1.,.37,.19) : (pasture_cover[i]<1. ? vec3(.99,.70,.20) : vec3(.57,.93,.57));
			float pixel=max(.006,footprint/pasture.w);
			float rim=1.-smoothstep(.9*pixel,1.9*pixel,abs(area-1.));
			float stripes=1.-smoothstep(.05,.11,abs(fract((p.x+p.y)*.29)-.5));
			float fill=locked ? .06+.17*stripes : .083;
			ground=mix(ground,dye,available*fill*(1.-smoothstep(1.-pixel,1.,area)));
			ground=mix(ground,vec3(.12,.16,.10),available*.53*(1.-smoothstep(1.45*pixel,2.7*pixel,abs(area-1.))));
			ground=mix(ground,dye,available*.95*rim);
			available*=smoothstep(1.,1.+2.7*pixel,area);
		}
	}
	if (show_march && moving_camp && dot(convoy_frame.zw,convoy_frame.zw)>.5) {
		vec2 delta=p-convoy_frame.xy;
		vec2 local=vec2(dot(delta,convoy_frame.zw)+1.29,dot(delta,vec2(-convoy_frame.w,convoy_frame.z)));
		float dist=abs(length(local/vec2(5.92,1.96))-1.);
		float pixel=max(.006,fwidth(dist));
		ground=mix(ground,vec3(.035,.055,.052),1.-smoothstep(1.48*pixel,2.38*pixel,dist));
		ground=mix(ground,vec3(1.,.73,.26),1.-smoothstep(.53*pixel,1.28*pixel,dist));
	}
	ALBEDO = ground*mix(bio.a,1.,.19*atlas);
	NORMAL=normalize(NORMAL+vec3(speckle,n.y-.5,d.z-.5)*.22*(1.-atlas));
}
void light(){
	float incidence=max(dot(NORMAL,LIGHT),0.);
	vec3 diffuse=vec3(.431,.509,.606)+vec3(.891,.768,.588)*incidence*ATTENUATION;
	DIFFUSE_LIGHT+=mix(diffuse,vec3(.94)+.14*incidence,atlas*.78);
}
