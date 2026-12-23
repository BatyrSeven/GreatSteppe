shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

#include "res://valley/clearance.gdshaderinc"
uniform vec4 encampment;
uniform vec4 clan_camp;
uniform sampler2D foliage : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float atlas = 0.;
uniform float frost = 0.;
uniform float autumn = 0.;
uniform float bloom = 1.;
uniform float meadow = 1.;
uniform float summer = 0.;
varying flat float screen;
varying flat float dye;
varying flat int tile;
varying float top;
varying flat float floret;
varying vec3 crown_normal;

void vertex() {
	vec2 pivot=MODEL_MATRIX[3].xz;
	ivec2 cell=ivec2(floor(UV*4.));
	tile=cell.y*4+cell.x;
	screen=(tile<8 || tile>11) ? company_cover(pivot,1.96) : 0.;
	dye=fract(sin(dot(pivot,vec2(.433,1.768)))*398.23);
	// Keep the joint at the ground. Each stem has a prevailing lean and
	// a slightly different crown, shared by the three mesh resolutions.
	float spire=float(tile==3 || tile==13);
	float crown_height=mix(1.35,2.21,spire);
	vec2 habit=vec2(dye-.5,fract(dye*12.084)-.5);
	float rise=smoothstep(.12,3.73,VERTEX.y);
	vec3 crown=vec3(VERTEX.x,(VERTEX.y-crown_height)*mix(.61,.254,spire)+.211,VERTEX.z);
	crown_normal=(MODELVIEW_MATRIX*vec4(crown,0.)).xyz;
	VERTEX.xz+=habit*rise*(.426+.249*smoothstep(2.72,4.16,VERTEX.y));
	VERTEX.xz*=1.+habit.yx*rise*.41;
	floret=float(tile==7 && COLOR.a<.85);
	float tip=mix(1.-fract(UV.y*4.),.883,floret);
	float tuft=float(tile>=8 && tile<12);
	float leaf=float(tile!=0);
	float phase=dot(pivot,vec2(.471,.96));
	float breeze=sin(phase+TIME*1.176)+sin(phase*.42+TIME*2.4+VERTEX.y)*.232;
	float sweep=sin(phase*1.6+TIME*2.79+VERTEX.x*.37);
	vec2 tangent=vec2(MODEL_MATRIX[0].x,MODEL_MATRIX[2].x);
	float flex=max(0.,VERTEX.y)*breeze*.012+leaf*tip*(.021+tuft*.049)*sweep;
	if (tile==10 || tile==11) {
		// Short stalks sink under drifting snow. Only the heads of dry grass protrude.
		float buried=(tile==10 ? .86 : mix(.19,.66,dye))*frost;
		VERTEX.y=(VERTEX.y-buried)*meadow*(1.-.896*atlas);
		VERTEX.xz*=1.-.24*frost;
		flex*=1.-.56*frost;
	}
	if (tile==9) {
		// In the wind only the upper, exposed parts of water plants bend.
		flex*=smoothstep(.0,.76,VERTEX.y)*.684;
		VERTEX.y-=.078*frost;
	}
	if (tile==8) VERTEX.y=(VERTEX.y-.19*frost)*meadow*(1.-.77*atlas);
	// A leafless crown catches less wind, the smaller branch stays attached.
	if (tile<9) flex*=1.-.538*frost*float(tile>=3);
	VERTEX.xz+=tangent*flex*(1.-.81*atlas);
	if (tile!=0) {
		vec3 axis=vec3(VERTEX.x, mix(.456+.22*VERTEX.y,.492,tuft), VERTEX.z);
		// Preserve a soft, rounded crown under both sides of a leaf cluster.
		vec3 surface=sign(NORMAL.y+.00001)*NORMAL;
		NORMAL=normalize(mix(normalize(axis),surface,.23));
	}
	top=clamp(NORMAL.y,0.,1.);
	vec2 d=abs(pivot-encampment.xy);
	vec2 q=abs(pivot-clan_camp.xy);
	if(clan_camp.w>.5 && q.x<4.2 && q.y<3.) VERTEX.y-=50.;
	if(encampment.w>.5 && d.x<5.7 && d.y<3.8) VERTEX.y-=50.;
}
void fragment() {
	vec4 leaf=texture(foliage,UV);
	vec4 map=texture(relief,UV);
	float span=max(length(dFdx(UV)),length(dFdy(UV)))*2048.;
	float small=smoothstep(9.,104.,span);
	float conifer=float(tile==1 || tile==2 || tile==12);
	float deciduous=(1.-conifer)*float(tile!=0);
	float stem=float(tile==0);
	float winter=frost*deciduous;
	float herb=float(tile>=8 && tile<=11);
	float threshold=mix(.498,.419,small)+winter*(.11+.051*small)+herb*.078;
	threshold+=.104*float(tile==6 || tile==7)*(1.-small);
	float bare=frost*float(tile>=3 && tile<=8);
	float wood=clamp((map.a-.03137)*1.03239,0.,1.);
	float drop=smoothstep(dye*.36,.57+dye*.42,bare);
	float cover=mix(leaf.a,wood,drop);
	threshold=mix(threshold,mix(.362,.217,small),drop);
	// Sparse twigs can occupy less than a pixel. Keep the denser mip silhouette.
	float distance_loss=clamp((span-1.5)/17.,0.,1.);
	threshold*=1.-distance_loss*.51*drop;
	// Projected hanging twigs need a little extra width below one pixel.
	if (tile==4 || tile==5) threshold*=1.-.39*drop*smoothstep(1.9,8.4,span);
	if (tile==9) {
		float thin=1.-smoothstep(.19,.72,fract(UV.y*4.));
		threshold=mix(.422,.221,thin)*mix(1.,.672,smoothstep(3.,14.,span));
	}
	float stipple=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584))));
	if (floret>.5) {
		if (bloom<=stipple) discard;
	} else if (cover<threshold) discard;
	if (stipple<smoothstep(.11,.731,screen)) discard;
	if (!FRONT_FACING && tile!=0) NORMAL=-NORMAL;
	vec3 color=leaf.rgb*mix(COLOR.rgb,vec3(1.),.29+herb*.653);
	float pink=smoothstep(.07,.193,leaf.r-leaf.g)*float(tile==7 || tile==15 || tile==10);
	vec3 green=vec3(.232,.397,.105)*(.847+dye*.231);
	color=mix(color,green,pink*(1.-bloom));
	// Grey-green willows, warm poplars and a cooler understorey.
	// Avoid tinting the pale spring blossoms or the woody winter twigs.
	float tree=float((tile>=3 && tile<=7) || tile>12);
	float willow=float(tile==4 || tile==5 || tile==14);
	float scrub=float(tile==8);
	float flowers=pink*bloom*smoothstep(.347,.683,leaf.b);
	float tone=dot(color,vec3(.317,.592,.091));
	vec3 lime=mix(vec3(.836,.932,.94),vec3(1.027,.978,.827),dye);
	vec3 sap=mix(color,tone*vec3(.962,1.067,.653),.191+.287*willow+.189*scrub)*lime;
	sap=mix(sap,vec3(.897,.679,.764)*color+vec3(.077,.04,.049),flowers);
	sap*=1.-smoothstep(.472,.954,tone)*(.132+.068*scrub)*(1.-flowers);
	sap*=1.-(.164*scrub+.063*tree)*smoothstep(.161,.689,tone)*(1.-flowers);
	color=mix(color,sap,(tree+scrub)*(1.-bare));
	float brightness=dot(color,vec3(.338,.552,.11));
	color*=mix(vec3(.753,.813,.821),vec3(1.098,1.071,.984),dye);
	color*=mix(vec3(1.),vec3(.894,.982,.776),summer*deciduous);
	vec3 ochre=mix(vec3(1.644,.55,.174),vec3(1.289,1.058,.309),dye);
	color=mix(color,brightness*ochre,autumn*deciduous*.954);
	float snow=clamp(frost*(.221+.554*top-.216*stem+.286*(map.g-.5)),0.,1.);
	color=mix(color,vec3(.343,.287,.212)*(.482+brightness),winter*.984);
	color=mix(color,vec3(.199,.14,.102)*(.493+.639*dye),drop);
	snow*=1.-drop*.23;
	color=mix(color,vec3(.613,.643,.687)*(.687+brightness*.63),snow);
	ALBEDO=mix(color*.945,color*vec3(.571,.556,.531)+vec3(.235,.196,.143),atlas*.83);
	vec3 grass=mix(vec3(.454,.443,.213),vec3(.631,.623,.272),dye);
	vec3 dry=mix(grass,vec3(.767,.68,.342),smoothstep(.38,.795,leaf.r));
	float seed=step(.71,leaf.r)*step(.55,leaf.g);
	if (tile==11) {
		ALBEDO=mix(mix(ALBEDO,dry,.612),vec3(.923,.826,.639),seed*.417);
	} else if (tile==10) {
		ALBEDO=mix(mix(ALBEDO,grass,.681),leaf.rgb,pink*bloom);
	}
	if (tile==9) {
		float height=1.-fract(UV.y*4.);
		float head=smoothstep(.013,.096,leaf.r-leaf.g)*smoothstep(.57,.71,height);
		float strand=clamp(dot(leaf.rgb,vec3(.431,.497,.072)),.0,.835);
		vec3 wax=mix(vec3(.157,.245,.086),vec3(.597,.649,.226),strand*1.419);
		vec3 dried=mix(vec3(.246,.154,.081),vec3(.711,.634,.492),strand*1.358);
		vec3 reed=mix(wax,dried,clamp(.133+autumn*.638+frost+.217*dye+.23*summer,.0,1.));
		reed=mix(reed,vec3(.268,.143,.071)*(.873+.248*dye),head);
		float ice=smoothstep(.731,.883,height+.077*(leaf.g-.5));
		reed=mix(reed,vec3(.813,.834,.87),frost*ice*(.19+.283*top));
		ALBEDO=reed*mix(.434,1.079,smoothstep(.19,.756,height))*(.819+.172*dye);
		EMISSION=ALBEDO*.041;
	} else if (tile==10 || tile==11) ALBEDO=mix(ALBEDO*mix(.671,.834,dye),vec3(.411,.375,.341),frost*.831);
	// Dark boundaries around the crown survive the mip level change.
	float cartography=smoothstep(.09,.98,atlas);
	float edge=1.-smoothstep(threshold-.012,threshold+.319,cover);
	float light=clamp(.279*dye+brightness*.94+top*.243+.21*(map.r-.5),.0,1.);
	vec3 umber=vec3(.204,.134,.063);
	vec3 cool=mix(vec3(.144,.224,.122),vec3(.547,.557,.276),light);
	vec3 warm=mix(vec3(.293,.213,.073),vec3(.902,.749,.231),light);
	vec3 print_color=mix(warm,cool,conifer*.941);
	print_color=mix(print_color,umber,max(.48*edge,stem));
	// Reduce contrast below roughly 5 pixels per tree. Otherwise dense
	// woods turn into salt and pepper on the political map.
	float distant=smoothstep(72.,222.,span);
	print_color=mix(print_color,vec3(.733,.616,.388),distant*.787);
	print_color=mix(print_color,vec3(.849,.686,.419),herb*.793);
	EMISSION=mix(ALBEDO*(mix(.078,.041,herb)+small*.05),print_color*.56,cartography);
	ALBEDO=mix(ALBEDO,print_color*.474,cartography);
	NORMAL_MAP=vec3(map.rg,1.);
	NORMAL_MAP_DEPTH=mix(.39,.253,tree)*(1.-.63*small);
	// The branches still catch light individually. A shared outward
	// component softens the abrupt flips of a two-sided spray of leaves.
	float diffuse=(.48+.147*willow+.261*float(tile==6 || tile==7))*tree*(1.-drop)*(1.-cartography);
	vec3 outward=crown_normal*inversesqrt(max(.0001,dot(crown_normal,crown_normal)));
	NORMAL=normalize(mix(NORMAL,outward,diffuse));
	ROUGHNESS=mix(map.b,.902,snow);
	SPECULAR=.242-.096*(tree+scrub);
	if (floret>.5) {
		// A single material also draws the small folded spring corollas.
		float radius=length(fract(UV*4.)-.5)/.421875;
		float pollen=1.-smoothstep(.09,.21,radius);
		vec3 petal=mix(vec3(.713,.366,.397),vec3(.865,.647,.651),smoothstep(.036,.692,radius));
		ALBEDO=mix(petal,vec3(.958,.619,.227),pollen);
		EMISSION=ALBEDO*vec3(.136,.083,.087);
		ROUGHNESS=.81;
		NORMAL_MAP_DEPTH=.0;
	}
}
