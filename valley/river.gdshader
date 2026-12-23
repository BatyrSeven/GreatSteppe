shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://valley/field.gdshaderinc"

uniform sampler2D shingle : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ripple : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D canopy : filter_linear_mipmap, repeat_disable;
uniform vec4 spans[3];
uniform vec4 fords[5];

void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

// Coordinates attached to each centre line, so a crest follows the bends.
// River equations and the bounds of both lakes come from tools/shu.py.
vec2 channel(vec2 p, out vec2 current, out float speed) {
	float x=p.x;
	float z=p.y;
	if(x>92. || (length((p-vec2(-142.,-155.))*vec2(.7246,1.))<8.4 && x> -154.)) {
		speed=.088;
		current=normalize(vec2(1.,.364));
		return vec2(-p.y*.95+p.x*.29,p.x*.95+p.y*.29);
	}
	if(x< -91. && x> -205. && z<58.) {
		float cross_axis=-148.+12.*sin(z*.055)-5.*sin(.12*z);
		float pitch=.66*cos(.055*z)-.6*cos(.12*z);
		current=-normalize(vec2(pitch,1.));
		speed=.497;
		return vec2(cross_axis-x,-z);
	}
	if(x< -35.) {
		float q=x+253.;
		float cross_axis=126.+.57*(x+240.)+5.*sin(.061*q)-3.*sin(.105*q);
		float pitch=.57+.305*cos(.061*q)-.315*cos(.105*q);
		current=-normalize(vec2(1.,pitch));
		speed=.557;
		return vec2(z-cross_axis,-x);
	}
	float axis=6.2*sin(.128*z)-3.65*sin(.237*z)-3.*sin(.063*z);
	float pitch=.7936*cos(.128*z)-.86505*cos(.237*z)-.189*cos(.063*z);
	current=normalize(vec2(pitch,1.));
	speed=.623;
	return vec2(x-axis,z);
}

// Wakes originate at the two rows of posts, including on the rotated crossing.
float piles(vec2 p, vec2 current, float ripple_height) {
	vec2 transverse=vec2(-current.y,current.x);
	float froth=0.;
	for(int i=0;i<3;i++) {
		vec2 near_bridge=p-spans[i].xy;
		if(any(greaterThan(abs(near_bridge),vec2(13.)))) continue;
		vec2 step_x=spans[i].zw;
		vec2 across=normalize(vec2(-step_x.y,step_x.x));
		float step_width=dot(transverse,step_x);
		if(abs(step_width)<.126) continue;
		for(int row=-1;row<=1;row+=2) {
			vec2 offset=near_bridge-across*1.055*float(row);
			float post=clamp(round(dot(transverse,offset)/step_width),-4.,4.);
			vec2 delta=offset-step_x*post;
			float along=dot(delta,current);
			float trace=abs(dot(delta,transverse)+ripple_height*along*.067);
			float ring=1.-smoothstep(.018,.10,abs(length(delta)-.116));
			float tail=1.-smoothstep(.023,.153,abs(trace-(.111+along*.178)));
			float decay=smoothstep(-.079,.048,along)*(1.-smoothstep(.017,1.46,along));
			froth=max(froth,.917*ring+decay*tail);
		}
	}
	return froth;
}

// The winter road crosses the shallows on foot. Keep broken pans along
// both sides of a churned ribbon instead of drawing ice over submerged legs.
float hoof_lane(vec2 p) {
	float d=3.;
	for (int i=0;i<5;i++) {
		vec2 v=p-fords[i].xy;
		if (any(greaterThan(abs(v),vec2(14.)))) continue;
		vec2 axis=fords[i].zw;
		float u=clamp(dot(v,axis)/dot(axis,axis),-5.,5.);
		d=min(d,length(v-axis*u));
	}
	return d;
}

vec3 engraved(vec2 p,vec2 lane,vec4 grain_map,vec4 large,float depth,float pool) {
	// A pen line follows the current. The lash fades with depth on
	// approach to the bridge. No scrolling noise in the printed chart.
	vec2 page=mix(lane,vec2(p.x+.214*p.y,p.y-.157*p.x),pool*.83);
	float stroke=page.x+.57*(large.x-.5)+.243*(grain_map.x-.5);
	float curl=texture(grain,vec2(stroke*.289,page.y*.099)).x;
	float pressure=smoothstep(.537,.772,curl+.231*(grain_map.x-.5));
	float gold=quill(stroke*1.236,.046)*pressure;
	float silver=quill(stroke*.579+.31,.042)*smoothstep(.557,.792,large.x-.653*(curl-.5));
	float edge=max(fwidth(depth),.017);
	float strand=1.-smoothstep(.027,.137+edge*.353,depth);
	float gleam=1.-smoothstep(.031,.079+edge*.449,abs(depth-.339));
	vec3 deep=vec3(.137,.419,.415);
	vec3 water=mix(vec3(.102,.271,.276),deep,smoothstep(.167,.708,depth));
	water+=vec3(.093,.184,.16)*(curl-.42)+.091*(grain_map.g-.5)+.069*(large.x-.5);
	water=mix(water,vec3(.594,.798,.718),.527*silver);
	water=mix(water,vec3(1.147,.835,.39),.81*gold+gleam*(.139+.481*pressure));
	water=mix(water,vec3(.117,.108,.083),strand*.541);
	// A ford is a shallow, disturbed passage. Reserve the dark
	// line for the banks even when the whole stream is ankle deep.
	float near_ford=hoof_lane(p);
	float ford=1.-smoothstep(.652,2.33,near_ford+1.19*(large.g-.5));
	float breakers=smoothstep(.484,.793,curl*.627+grain_map.g*.429);
	vec3 shelf=mix(vec3(.219,.519,.499),vec3(.928,.864,.662),breakers);
	water=mix(water,shelf,ford*(.624+.374*breakers));
	return water;
}

void fragment(){
	vec2 p=world.xz;
	vec2 uv=grid_uv(p);
	float depth=max(.0,-texture(elevation,uv).r);
	vec2 flow;
	float rate;
	vec2 lane=channel(p,flow,rate);
	vec4 fixed_noise=texture(grain,p/7.6);
	vec4 large=texture(grain,p/19.3);
	// At the two pools the current spreads across the inlet. Use two
	// independently advected phases so a slow eddy never stretches over time.
	float pool=smoothstep(59.,81.,p.y)*(1.-smoothstep(100.,121.,p.y))
		*(1.-smoothstep(24.,33.,abs(p.x)));
	vec2 upstream=lane-vec2(.0,TIME*rate);
	vec4 swell=texture(grain,upstream*vec2(.101,.052));
	vec4 a=texture(ripple,(upstream+vec2(.27*swell.x,.141*swell.y))/11.46);
	vec4 b=texture(ripple,vec2(-p.x+.063*TIME,p.y-.081*TIME)/7.8);
	if(pool>0.) {
		vec2 q=vec2(.93*p.x+.37*p.y,.93*p.y-.37*p.x)+1.24*(large.xy-.5);
		vec4 swirl=texture(grain,(q-vec2(.075,.127)*TIME)*vec2(.071,.091));
		vec4 crosswind=texture(ripple,(q+vec2(.13,-.173)*TIME+.763*swirl.xy)/11.3);
		swell=mix(swell,swirl,pool*.924);
		a=mix(a,crosswind,.774*pool);
	}
	vec2 wave=(a.rg-.5)*vec2(.574,.455);
	vec2 drift=vec2(flow.y,-flow.x)*wave.x+flow*wave.y+vec2(.22,-.297)*(b.rg-.5);
	vec2 bed=p/5.7+drift*(.078*min(depth,.62));
	vec4 rock=texture(shingle,bed);
	vec4 relief=texture(gravel,bed);
	float still=large.x-.5;
	float motion=(swell.x-.5)*(1.-pool*.572);
	float fine=fixed_noise.y-.5;
	// The collision channel has a flat ford. Scatter the optical depth around
	// the shelf so that the transition to exposed gravel can break into bars.
	vec2 shoal=vec2(still*1.25+fine*.38,(fixed_noise.x-.5)*1.866+fine*.26);
	float shifted=max(0.,-texture(elevation,grid_uv(p+shoal)).r);
	float shelf=mix(depth,shifted,.684);
	float trough=clamp(shelf+.426*still+.496*(fixed_noise.x-.5)+.261*fine,.0,1.);
	float shallows=1.-smoothstep(.029,.732,trough);
	float shallows_glass=1.-smoothstep(.13,.584,trough);
	float wake=piles(p,flow,a.w-.5);
	vec2 fall=vec2(relief.r-.5,relief.g-.5);
	float stone=clamp(dot(fall,vec2(-.743,.389))+.92,0.,1.32);
	vec3 bank=rock.rgb*vec3(.589,.81,.974)*stone;
	vec3 water=mix(vec3(.082,.224,.257),vec3(.114,.334,.321),
		smoothstep(-.266,.466,.636*motion+.646*still+.39*(fixed_noise.x-.5)));
	water=mix(water,mix(vec3(.136,.347,.316),bank,.44*shallows_glass),shallows*.719);
	water=mix(water,vec3(.031,.173,.223),pool*.37*smoothstep(.2,.948,shelf-.729*still));
	water+=.043*(a.w-.5)+.047*(b.w-.5)+.055*motion;
	// Approximate the dark bank seen in grazing reflections from the field and grove masks.
	vec3 view_direction=INV_VIEW_MATRIX[2].xyz;
	vec2 mirror=p-view_direction.xz*1.81+drift*1.81;
	float forest=texture(canopy,mirror/1024.+.5).r;
	float cut=smoothstep(.0,.994,texture(elevation,grid_uv(mirror)).r);
	float dark=clamp(.548*cut+.53*forest,0.,1.);
	water=mix(water,vec3(.079,.126,.119),dark*.631);
	float glitter=smoothstep(.29,.538,a.w*.462+b.w*.332+.312*drift.x-.293);
	float rip=1.-smoothstep(.009,.096,abs(shelf-.21+.212*motion+.24*fine));
	float surf=clamp(rip*.47+shallows*(.153+.891*abs(fine))+wake,.0,1.);
	float broken=smoothstep(.294,.89,a.z*.754+b.z*.243+.142*motion+.128*still);
	float foam=clamp(surf*(.123+broken*.949)+glitter*.517,.0,1.);
	float frozen=0.;
	if(frost>.0) {
		vec2 drift_ice=texture(grain,(p+vec2(37.,21.))/71.).xy-.5;
		vec2 patch=vec2(.898*p.x+.416*p.y,.868*p.y-.416*p.x);
		vec4 pan=texture(ice,patch/11.6+.147*vec2(drift_ice.x,still)+vec2(.005*fine,.015*drift_ice.y));
		float free=clamp(-.076+depth*.135+.216*still+.113*fine+.29*drift_ice.x,-.172,.273);
		float body=smoothstep(free,free+.098,pan.r);
		float edge=body*(1.-smoothstep(free+.098,free+.26,pan.r));
		float thin=mix(shelf,depth,.6)+.092*fine-.58*still-.685*(pan.g-.5);
		float freeze=rate<.1 ? .081+.938*drift_ice.x+.274*drift_ice.y : .36*drift_ice.x;
		float cold=1.-smoothstep(.161,.587,thin-freeze);
		vec3 surface=mix(vec3(.166,.253,.309),vec3(.539,.611,.682),pan.b);
		surface*=.873+.048*fine+.113*pan.g+.141*drift_ice.x;
		surface*=mix(vec3(.644,.761,.891),vec3(1.),cold);
		surface+=vec3(.078,.083,.113)*edge+.123*pan.a;
		float across=hoof_lane(p);
		float ford=1.-smoothstep(1.22,2.18,across+.55*fine+.69*still+.41*drift_ice.y);
		frozen=body*smoothstep(.25,.658,cold)*frost*(1.-ford);
		vec3 winter=vec3(.11,.217,.302)+.046*(fine+motion+still);
		water=mix(water,winter,frost*.868);
		water=mix(water,water*vec3(1.061,1.145,1.12)+.072*broken,frost*ford*shallows);
		water=mix(water,surface,frozen);
		drift*=1.-.946*frozen;
		foam*=1.-(.829-.209*ford)*frost;
	}
	water=mix(water,vec3(.691,.741,.741),foam);
	vec3 ink=vec3(.0);
	if(atlas>.0) ink=engraved(p,lane,fixed_noise,large,depth,pool);
	drift*=1.-atlas;
	vec3 surface_normal=normalize(vec3(drift.x,1.,drift.y));
	NORMAL=normalize((VIEW_MATRIX*vec4(surface_normal,0.)).xyz);
	ALBEDO=mix(water,ink*.208,atlas);
	EMISSION=ink*.804*atlas;
	ROUGHNESS=mix(.337+.126*shallows+.242*foam,.532,frozen);
	SPECULAR=(.148+.086*dark)*(1.-.8*atlas);
}
