shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://valley/field.gdshaderinc"
uniform sampler2D strata : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cleavage : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sward : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shingle : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float summer = 0.;
uniform float autumn = 0.;
uniform sampler2D canopy : filter_linear_mipmap, repeat_disable;
uniform sampler2D contact : filter_linear_mipmap, repeat_disable;
uniform vec4 footprints[26];
uniform int footprint_count=0;
uniform float footprint_fade=1.;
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
	// All relief maps carry the slope along U and V. Blend surface gradients in
	// world space, then project onto the real terrain instead of flattening cliffs.
	vec3 norm=normalize(normal_w);
	float speckle=dot(n.yzw-.5,vec3(.18,.19,.14))+dot(d.xzw-.5,vec3(.1,.11,.137));
	float fertile=clamp(bio.r+.33*(n.x-.5)+.61*speckle,0.,1.);
	float cliff=smoothstep(.095,.78,bio.g+speckle*1.35);
	float blanket=.47*n.x+.22*fertile+.30*norm.y+.3*d.x-.19*bio.g;
	float ice=max(bio.b,frost*(.19+.81*smoothstep(.64,.96,blanket)));
	vec3 ground=vec3(.0);
	float roughness=.923;
	float occlusion=1.;
	float shade=0.;
	vec2 ddx=dFdx(p);
	vec2 ddy=dFdy(p);
	for (int i=0;i<footprint_count;i++) {
		vec4 site=footprints[i];
		vec2 q=(p-site.xy)*site.z;
		if (abs(q.x)>10.24 || abs(q.y)>7.82) continue;
		float part=floor(site.w);
		vec2 origin=vec2(mod(part,3.),floor(part/3.));
		vec2 factor=vec2(1./64.,1./32.);
		vec2 pos=(origin+.5)/vec2(3.,2.)+q*factor;
		vec4 local=textureGrad(contact,pos,ddx*site.z*factor,ddy*site.z*factor);
		float rank=fract(site.w)*1.6;
		float animal=local.b*step(local.a,local.b*rank)*step(.01,rank);
		shade=max(shade,max(local.r,animal)*footprint_fade);
		trail.r=max(trail.r,local.g*footprint_fade);
	}
	float luster=.156;
	vec3 relief=vec3(0.);
	if(atlas<1.) {
		vec2 bend=(n.xy-.5)*vec2(.163,.074);
		vec2 uv_sod=p/7.6+bend*.135;
		vec4 lawn=texture(sward,uv_sod);
		vec4 stems=texture(litter,uv_sod);
		float thatch=(lawn.r-lawn.g)*.66+.91*(lawn.b-.231);
		float dry=clamp(.22*summer+.497*autumn+.32*thatch,0.,1.);
		float growth=clamp(fertile-dry*(.61-.27*fertile),.0,1.);
		vec3 grass=mix(vec3(.789,.628,.354),vec3(.525,.556,.247),smoothstep(.026,.662,growth));
		grass=mix(grass,vec3(.305,.461,.224),smoothstep(.67,1.,growth));
		grass=mix(grass,grass*vec3(1.112,.964,.901),.57*autumn);
		grass*=mix(vec3(1.),lawn.rgb*vec3(1.93,1.846,3.78),.46);
		grass+=thatch*vec3(.126,.075,.021);
		grass+=.041*(d.x-.5)+.097*speckle;
		grass*=vec3(.749,.747,.776);
		grass=mix(grass,vec3(.477,.405,.345)*(.904+.342*lawn.r)+vec3(thatch*.281+speckle*.28),frost*.939);
		// Horizontal and both vertical projections meet on the same outcrop.
		vec3 q=world/9.46;
		q.x+=.026*(d.x-.5);
		q.z+=.019*(n.x-.5);
		q.y+=.017*sin(q.x*3.1+q.z*4.17);
		// Take gradients before the branch to keep mip selection continuous at edges.
		vec3 dx=dFdx(q);
		vec3 dy=dFdy(q);
		vec4 strata_map=vec4(1.);
		vec3 rock=grass;
		float stone_roughness=stems.a;
		vec3 stone_slope=vec3(.0);
		if (bio.g>.0) {
			vec3 w=norm*norm;
			w*=w;
			w/=dot(w,vec3(1.));
			vec2 face_x=vec2(q.z,-q.y);
			vec2 face_z=vec2(q.x,-q.y)+vec2(.31,.74);
			vec4 cliff_x=textureGrad(strata,face_x,vec2(dx.z,-dx.y),vec2(dy.z,-dy.y));
			vec4 cliff_y=textureGrad(strata,q.xz,dx.xz,dy.xz);
			vec4 cliff_z=textureGrad(strata,face_z,vec2(dx.x,-dx.y),vec2(dy.x,-dy.y));
			vec4 seam_x=textureGrad(cleavage,face_x,vec2(dx.z,-dx.y),vec2(dy.z,-dy.y));
			vec4 seam_y=textureGrad(cleavage,q.xz,dx.xz,dy.xz);
			vec4 seam_z=textureGrad(cleavage,face_z,vec2(dx.x,-dx.y),vec2(dy.x,-dy.y));
			strata_map=cliff_x*w.x+cliff_y*w.y+cliff_z*w.z;
			stone_slope=vec3((seam_y.r-.5)*w.y+(seam_z.r-.5)*w.z,
				(.5-seam_x.g)*w.x+(.5-seam_z.g)*w.z,
				(seam_x.r-.5)*w.x+(seam_y.g-.5)*w.y)*2.;
			stone_roughness=dot(w,vec3(seam_x.a,seam_y.a,seam_z.a));
			rock=strata_map.rgb*mix(vec3(.629,.769,.929),vec3(.989,.976,1.),n.x);
			rock*=.882+.28*(d.x-.5)+.271*speckle;
		} else {
			cliff=0.;
		}
		ice=clamp(ice+.293*(norm.y-.77)+.132*stone_slope.y+.112*(n.y-.5),0.,1.);
		float ledge=smoothstep(.262,.756,norm.y+.146*stone_slope.y+.59*(n.x-.5));
		float drift=.26*(d.y-.5)+.39*(n.y-.5)+.709*thatch;
		float snow=smoothstep(.126,.722,ice*ledge+speckle*.911+frost*(drift-.139));
		snow=mix(snow,1.,smoothstep(9.4,15.3,world.y)*ledge*frost);
		ground=mix(grass,rock,cliff);
		roughness=mix(stems.a,stone_roughness,cliff);
		occlusion=mix(lawn.a,strata_map.a,cliff);
		relief=mix(vec3(stems.r-.5,0.,stems.g-.5)*.727,stone_slope*.729,cliff);
		vec3 powder=vec3(.592,.631,.704)+speckle*.049+.049*(n.x-.5);
		ground=mix(ground,powder,snow);
		roughness=mix(roughness,.732,snow);
		occlusion=mix(occlusion,.972,snow);
		relief=mix(relief,relief*.213,snow);
		// The same river gravel crosses the waterline and is ground finer on roads.
		vec2 pebble_uv=p/5.7;
		vec2 sx=dFdx(pebble_uv);
		vec2 sy=dFdy(pebble_uv);
		float bank=1.-smoothstep(.075,.51,world.y+speckle*.69+(n.x-.5)*.179);
		bank*=1.-snow*.92;
		float road=smoothstep(.077,.928,trail.r+(n.y-.5)*.143+speckle*.815)*step(.001,trail.r);
		road*=.946-.183*snow;
		if (max(bank,road)>.0) {
			vec4 beach=textureGrad(shingle,pebble_uv,sx,sy);
			vec4 sand=textureGrad(gravel,pebble_uv,sx,sy);
			float wet=1.-smoothstep(.018,.194,world.y+speckle*.284);
			float track=trail.g*4.+speckle*.472+.169*(d.x-.5);
			float ruts=smoothstep(.051,.174,abs(track-.397));
			float upland=smoothstep(2.,6.,world.y);
			vec3 dust=mix(vec3(.728,.541,.333),vec3(.838,.689,.472),ruts);
			dust=mix(dust,vec3(.681,.556,.398)+speckle*.39,.85*upland);
			dust*=mix(vec3(1.),beach.rgb*vec3(1.546,1.82,2.38),.439)*.728;
			dust=mix(dust,dust*vec3(.713,.793,.927),frost);
			ground=mix(ground,dust,road);
			vec3 stones=beach.rgb*vec3(.678,.702,.785);
			ground=mix(ground,stones*(1.-wet*.33),bank);
			roughness=mix(roughness,sand.a,road);
			roughness=mix(roughness,mix(sand.a,.242,wet),bank);
			occlusion=mix(occlusion,beach.a,max(road,bank));
			luster+=wet*.184;
			relief=mix(relief,vec3(sand.r-.5,0.,sand.g-.5)*(.861+1.48*bank),max(road,bank));
		}
		float clouds=smoothstep(.57,.92,texture(grain,p/204.-vec2(TIME*.0018,TIME*.00054)).x);
		ground*=mix(vec3(1.),vec3(.795,.843,.927),clouds);
	}
	// Political tint and contours stay locked to the geography at every bearing.
	float edge = (trail.a-.5)*12.;
	float aa = max(.04,fwidth(edge));
	float scale_px=max(length(dFdx(p)),length(dFdy(p)));
	float pencil=(p.x+p.y*.461)*1.91+1.56*n.x+.129*n.y+d.x*.56+world.y*.288;
	float hatch=abs(fract(pencil)-.5);
	float ring=abs(fract(world.y*.57)-.5);
	float stride=fwidth(world.y)*.57;
	float ridge=smoothstep(.14,.91,bio.g+.28*speckle);
	vec3 paper=mix(vec3(.966,.803,.57),vec3(.941,.627,.416),smoothstep(-aa,aa,edge)*borders);
	paper+=.317*speckle+.066*(d.x-.5);
	float west=dot(norm,normalize(vec3(-.786,.559,-.273)));
	float crayon=1.-smoothstep(.036,.116+.5*scale_px,hatch);
	float dark=1.-smoothstep(-.65,.61,west);
	float sketch=(1.-smoothstep(.09,.251,scale_px))*(.07+.769*dark)*smoothstep(.18,.7,d.x+.48*speckle);
	float line_h=1.-smoothstep(.008,.038+stride*.5,ring);
	paper*=1.-.122*(1.-.87*ridge)*line_h*(1.-smoothstep(.074,.48,stride))-.357*ridge*crayon*sketch;
	paper*=1.-ridge*dark*.339;
	paper=mix(paper,vec3(1.,.939,.809),smoothstep(.58,.992,west)*ridge*.489);
	paper=mix(paper,vec3(.623,.379,.18),trail.r*.497);
	paper=mix(paper,vec3(1.,.93,.80),ice*.59);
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
	float mist=(.059+.117*frost+smoothstep(3.84,13.14,world.y)*.241)*(1.-atlas);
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
	// Outer tiles cover .5 per texel. Preserve the centre of a narrow trail
	// where the other axis still samples on the finer inner lattice.
	float gap=textureLod(paths,uv,0.).b*4.;
	float softness=clamp(scale_px,.064,1.6);
	float halo=1.-smoothstep(.164+softness*.38,.318+softness*1.64,gap);
	float route=1.-smoothstep(.108+softness*.237,.213+softness*.822,gap);
	float light=.5+.5*sin((p.x-p.y)*1.79-TIME*1.41);
	ground=mix(ground,vec3(.459,.179,.048),halo*commerce*.86);
	ground=mix(ground,mix(vec3(.932,.493,.077),vec3(1.,.943,.53),light),route*commerce);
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
	float plains=1.-atlas;
	// Paper retains a small part of the lighting for contact shadows.
	vec3 pigment=ground*mix(bio.a,1.,.126+.51*atlas);
	ALBEDO=pigment*(plains*(1.-mist)+.316*atlas);
	EMISSION=pigment*atlas*vec3(.55,.588,.604)+vec3(.584,.657,.787)*mist;
	AO=mix(occlusion,1.,.284);
	AO_LIGHT_AFFECT=.72;
	ROUGHNESS=roughness;
	SPECULAR=luster*plains;
	vec3 final_slope=relief-norm*dot(relief,norm);
	NORMAL=normalize((VIEW_MATRIX*vec4(mix(norm+final_slope,vec3(.0,1.,.0),atlas*.961),0.)).xyz);
}
