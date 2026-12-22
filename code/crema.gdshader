shader_type canvas_item;
render_mode blend_mix, unshaded;
#include "res://code/surface_wave.gdshaderinc"

uniform vec4 dye : source_color;
uniform vec2 cling;
uniform float head;
uniform float phase;
uniform float opacity;
uniform bool mug;
uniform bool lit;
varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

vec3 hash_cell(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031,.11369,.13787));
	q += dot(q,q.yzx+19.19);
	return fract((q.xxy+q.yzz)*q.zyx);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 s = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash_cell(i).x,hash_cell(i+vec2(1.,0.)).x,s.x),
		mix(hash_cell(i+vec2(0.,1.)).x,hash_cell(i+vec2(1.)).x,s.x),s.y)-.5;
}

// Jittered cells in the moving liquid frame. Each lens has an amber foot,
// a soft centre and a very short catch of light on the upper-left bevel.
float pores(vec2 p, float density, float aa) {
	vec2 f = fract(p)-.5;
	vec2 cell = floor(p);
	float value = 0.;
	for(int j=-1;j<=1;j++) {
		for(int i=-1;i<=1;i++) {
			vec2 shift = vec2(float(i),float(j));
			vec3 seed = hash_cell(cell+shift);
			vec2 q = f-shift-(seed.xy-.5)*.61;
			float size = .09+.32*seed.z*seed.z;
			float dist = length(q);
			float ring = 1.-smoothstep(.0,.062+aa,abs(dist-size));
			float belly = 1.-smoothstep(.0,size+aa,dist);
			float glint = smoothstep(-.05,.20,dot(q,vec2(-.48,-.87)));
			float weight = smoothstep(1.-density-.16,1.-density+.12,seed.y);
			value += (ring*(glint*1.9-.89)-belly*.32)*weight*size/(size+aa);
		}
	}
	return value;
}

vec4 foam(vec2 local, float pixel) {
	float x = local.x-surface.x;
	float t = clamp(x/surface.z,-1.,1.);
	float wall = pow(abs(t),5.);
	float y = wave_y(local.x);
	float arc = arc_at(local.x);
	float elevation = local.y-y;
	float growth = smoothstep(.018,.54,head);
	float scale = mug ? .69 : 1.;
	float height = (3.6+12.8*head)*scale;
	float lift = max(0.,y-surface.y-mix(cling.x,cling.y,step(0.,x)));
	float wick = wall*(3.1+min(lift*.78,6.))*scale;
	float mound = wash(vec2(x*.047+phase*.21,3.61+phase*.11))+
		.34*wash(vec2(x*.15-phase*.12,phase*.14));
	float scallop = wash(vec2(x*.37,phase*.12));
	float crest = -(height*(.67+.39*mound)+wick+.37*arc+scallop*1.3)*growth;
	float foot = (mug ? arc*2.8 : arc)*mix(.15,1.,growth)+scale*(height*(.21+.13*mound)+1.7*scallop)-wick*.42;
	// Reject invisible fragments before evaluating the fine bubble fields.
	if(lit || head<.025 || elevation<crest-2.*pixel || elevation>foot+2.*pixel) return vec4(0.);
	float z = clamp((elevation-crest)/max(1.,foot-crest),0.,1.);
	vec2 p = vec2(x+phase*.43,elevation-crest*.52-mound);
	float fine = wash(p*.63);
	float paper = hash_cell(floor(local*1.35)).b-.5;
	float rim = 1.-smoothstep(.04,.49,z);
	float density = clamp(.19+wall*.53+rim*.47+z*z*.23+mound*.28,.12,.98);
	float bubbles = pores(p/6.45,density,pixel*.095);
	bubbles += .56*pores((p+vec2(9.1,1.2))/2.65,density*.90,pixel*.18);
	float foot_fade = smoothstep(.42,.99,z+.16*fine);
	float cover = smoothstep(-pixel*.85,pixel*.8,elevation-crest+fine*.85);
	cover *= 1.-smoothstep(foot-max(pixel*1.4,height*.45),foot+pixel,elevation+fine);
	vec3 cream = vec3(1.,.937,.795);
	vec3 syrup = mix(vec3(.91,.62,.34),dye.rgb,.43);
	vec3 shade = mix(cream,syrup,.18+.58*foot_fade+.14*wall+.07*t);
	vec3 froth = mix(shade,cream,.84*rim+.12*(1.-z));
	froth += vec3(.075,.069,.047)*(1.-smoothstep(.0,.25,abs(z-.19)));
	froth += (.25*bubbles+.064*fine+.043*paper+.062*mound)*vec3(.81,1.,1.);
	float volume = .94-.26*foot_fade+.04*bubbles;
	return vec4(clamp(froth,0.,1.),cover*volume*smoothstep(.04,.38,head));
}

void fragment() {
	float pixel = max(.36,fwidth(pos.y));
	vec4 top = foam(pos,pixel);
	if(mug) {
		// In an opaque vessel the drink is only visible through the mouth.
		// The opening polygon clips both layers, even during the gauge fade.
		float x = (pos.x-surface.x)/surface.z;
		float height = pos.y-wave_y(pos.x)+arc_at(pos.x)*.48;
		float detail = wash(pos*.28)+.4*(hash_cell(floor(pos*1.2)).x-.5);
		float wet = smoothstep(-1.9,lit?4.5:1.7,height+detail);
		float scatter = exp(-abs(height)*.30);
		vec3 liquid = dye.rgb*(.96-.26*pow(abs(x),3.)+.10*detail);
		liquid = mix(liquid,vec3(1.,.77,.43),scatter*(lit?.58:.27));
		float a = mix(.44,.94,wet);
		vec3 behind = mix(vec3(.14,.08,.04),liquid,wet);
		float coverage = top.a+a*(1.-top.a);
		top.rgb = (top.rgb*top.a+behind*a*(1.-top.a))/coverage;
		top.a = coverage;
	}
	COLOR = vec4(top.rgb,top.a*opacity);
}
