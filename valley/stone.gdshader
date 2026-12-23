shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://valley/clearance.gdshaderinc"
uniform vec4 encampment;
uniform vec4 clan_camp;
uniform sampler2D pigment : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D strata : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cleavage : filter_linear_mipmap, repeat_enable;
uniform float atlas = 0.;
uniform float frost = 0.;
varying vec3 world;
varying vec3 normal_w;
varying float local_height;
varying flat float dye;

void vertex() {
	vec2 p=MODEL_MATRIX[3].xz;
	VERTEX.y-=company_cover(p,.12)*1.29;
	vec2 dx=abs(p-encampment.xy);
	vec2 dz=abs(p-clan_camp.xy);
	if((encampment.w>.5 && dx.x<5.7 && dx.y<3.8) ||
		(clan_camp.w>.5 && dz.x<4.2 && dz.y<3.)) VERTEX.y-=120.;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_w=MODEL_NORMAL_MATRIX*NORMAL;
	local_height=VERTEX.y;
	dye=fract(sin(dot(p,vec2(.632,1.841)))*637.29);
}
void fragment() {
	// The same mineral veins continue over the top and the sheared faces.
	// Fine chips use a smaller grain than the cliff behind the bank.
	vec3 norm=normalize(normal_w);
	vec3 w=norm*norm;
	w*=w;
	w/=dot(w,vec3(1.));
	// Lower banks are worn smooth, with fewer exposed angular chips.
	float erosion=1.-smoothstep(1.45,5.14,world.y);
	vec3 q=world*.294+vec3(.423,.674,.157)*dye;
	vec2 x=vec2(q.z,-q.y);
	vec2 y=q.xz;
	vec2 z=vec2(q.x,-q.y)+vec2(.31,.74);
	vec4 rock=texture(strata,x)*w.x+texture(strata,y)*w.y+texture(strata,z)*w.z;
	vec4 a=texture(cleavage,x);
	vec4 b=texture(cleavage,y);
	vec4 c=texture(cleavage,z);
	vec3 ridge=2.*vec3((b.r-.5)*w.y+(c.r-.5)*w.z,
		(.5-a.g)*w.x+(.5-c.g)*w.z,
		(a.r-.5)*w.x+(b.g-.5)*w.y);
	float rough=dot(w,vec3(a.a,b.a,c.a));
	float wet=1.-smoothstep(.032,.281,world.y+.096*ridge.y+.16*(rock.a-.82));
	float shelf=smoothstep(.058,.361,local_height+.078*ridge.z);
	float snow=smoothstep(.281,.865,norm.y+(rock.a-.782)*.375+ridge.y*.264)*frost;
	vec3 shade=mix(vec3(.818,.918,.998),vec3(1.142,1.039,.934),dye);
	vec3 sand=texture(pigment,UV).rgb;
	sand=mix(vec3(dot(sand,vec3(.26,.529,.211))),sand,.537);
	vec3 col=mix(rock.rgb,sand,.184+.271*erosion)*shade*mix(COLOR.rgb,vec3(1.),.382);
	// Slightly warmer weathering on the higher dry faces. A wet skirt
	// reaches up from the water across both dry and shaded rocks.
	float crust=smoothstep(.594,.833,rock.r+ridge.x*.253+.149*dye)*shelf;
	col=mix(col,vec3(.555,.467,.248),crust*.321);
	col*=mix(.671,.964,shelf)*(1.-.474*wet);
	col=mix(col,vec3(.619,.657,.711)*(.71+.29*rock.a),snow);
	float light=smoothstep(.093,.794,norm.y+.51*(rock.a-.849)+.15*ridge.y);
	vec3 ink=mix(vec3(.436,.28,.149),vec3(.891,.727,.542),light);
	ALBEDO=mix(col,ink*.572,atlas);
	EMISSION=atlas*ink*.438;
	AO=mix(rock.a,.971,snow);
	ROUGHNESS=mix(mix(rough,.231,wet),.756,snow);
	NORMAL=normalize((VIEW_MATRIX*vec4(norm+ridge*(.518-.178*erosion)*(1.-snow*.81)*(1.-atlas),0.)).xyz);
}
