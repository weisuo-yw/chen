shader_type canvas_item;
render_mode unshaded;
#include "res://code/cup_cavity.gdshaderinc"
#include "res://code/surface_wave.gdshaderinc"
uniform bool lit;
uniform vec4 surface_tint : source_color;
uniform bool opaque_mug;

uniform vec4 tint : source_color;
uniform vec4 centers[12];
uniform vec3 pigments[12]; // In OKLab, no implicit sRGB conversion
uniform float juice = 0.;
uniform int count = 0;
uniform float foam = 0.0;
uniform float fill_height = 0.0;
uniform float base_height = 162.0;
uniform vec4 layer_color : source_color;
uniform int layer_mode = 0;
uniform float layer_feather = 0.22;
uniform float layer_part = 0.2;
uniform float layer_alpha = 1.;
uniform float reveal = 1.;
varying vec2 inside;

void vertex() {
	inside = VERTEX;
}

// Stable paper grain in cup coordinates. No per-frame noise on a still drink.
float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float wash(vec2 p) {
	vec2 cell = floor(p), f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(cell),grain(cell+vec2(1,0)),f.x),
		mix(grain(cell+vec2(0,1)),grain(cell+vec2(1,1)),f.x),f.y);
}

// Smoothly turned sheets of juice, in local pixels below the moving surface.
float fbm(vec2 p) {
	float a = .56;
	float f = 0.;
	for (int k=0; k<4; k++) {
		f += a*(wash(p)-.5);
		p = mat2(vec2(1.61,1.22),vec2(-1.22,1.61))*p + vec2(5.3,2.7);
		a *= .49;
	}
	return f;
}

// In Compatibility's non-HDR 2D pass, canvas colours are sRGB.
vec3 to_lab(vec3 c) {
	c = pow(max((c+.055)/1.055,vec3(0.)),vec3(2.4));
	vec3 lms = mat3(vec3(.412221,.211903,.088302),
		vec3(.536333,.680700,.281719),vec3(.051446,.107397,.629979))*c;
	lms = pow(lms,vec3(1./3.));
	return mat3(vec3(.210454,1.977998,.025904),vec3(.793618,-2.428592,.782772),
		vec3(-.004072,.450594,-.808676))*lms;
}

vec3 from_lab(vec3 c) {
	vec3 v = c.xxx+c.y*vec3(.396338,-.105561,-.089484)+c.z*vec3(.215804,-.063854,-1.291486);
	vec3 rgb = mat3(vec3(4.076742,-1.268438,-.004196),vec3(-3.307712,2.609758,-.703419),
		vec3(.230970,-.341320,1.707615))*(v*v*v);
	return clamp(1.055*pow(max(vec3(0.),rgb),vec3(1./2.4))-.055,0.,1.);
}

float plume(vec2 p, vec4 spot) {
	float t = clamp(spot.y/.9,0.,1.);
	float envelope = smoothstep(.018,.13,t)*(1.-smoothstep(.39,1.,t));
	if (envelope<=0. || p.y < -1. || abs(p.x)>74.) return 0.;
	float descend = 1.-pow(1.-t,1.75);
	float depth = 3.+descend*55.;
	float reach = 3.+descend*32.;
	float seed = spot.z;
	vec2 coord = p*.051+vec2(seed,t*(-1.55));
	vec2 drift = vec2(fbm(coord),fbm(coord.yx+vec2(seed,3.1)));
	vec2 q = p + drift*(4.5+t*12.);
	q.x += 3.7*sin(seed+q.y*.135+t*2.)*descend;
	// Advect the two lobes around opposite vortices. Their thin folds and
	// centre streak have independent noise, with no geometric stamp boundary.
	float side = tanh(q.x*.23);
	float asymmetry = sin(seed*4.62+.53*t);
	vec2 arm = vec2(abs(q.x)-reach*(.68+side*.08*asymmetry),
		q.y-depth*(.74+side*(.103+.039*asymmetry)));
	arm += vec2(.18,.29)*reach*drift;
	float radius = 6.5+reach*.53;
	float turn = (.71+4.1*descend+side*(.56+.17*asymmetry))*exp(-dot(arm,arm)/(radius*radius*1.7));
	vec2 curl = mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*arm;
	float veil = fbm(curl*.118+drift+vec2(seed*.6,-1.7*t));
	float thread = (curl.y+.28*radius+veil*radius*.78)/(.17*radius+.54);
	float billow = exp(-thread*thread*.59 - .53*pow(abs(curl.x)/radius,2.));
	float core = q.x/(3.6+descend*5.4+drift.y*3.);
	float stem = exp(-core*core)*smoothstep(-1.,6.,q.y)*(1.-smoothstep(.62*depth,1.32*depth,q.y));
	float mist = exp(-.48*dot(arm,arm)/(radius*radius));
	float filaments = smoothstep(-.37,.31,veil+.11*sin(.56*curl.y+11.*veil));
	float eddy = exp(-pow(abs(thread+2.25+2.*veil),2.)*.96)*mist;
	float streak = smoothstep(-.19,.26,drift.y+veil);
	float amount = (.32*stem+.51*billow+.18*mist+.20*eddy)*(.31+.79*filaments+.31*streak);
	return (.6*(1.-exp(-amount*2.65)))*envelope*spot.w*smoothstep(-.8,3.,p.y);
}

void fragment() {
	// One signed distance field for coverage, both arcs, ink and glints.
	// The geometry itself is the inset cavity, in the same rotating frame.
	float y = wave_y(inside.x);
	float arch = arc_at(inside.x);
	float back = inside.y - (y-arch);
	float front = inside.y - (y+arch);
	if (back < 0.) discard;
	float density = tint.a;
	float sheen = 0.;
	vec3 color = tint.rgb;
	float depth = clamp((inside.y - fill_height) / max(1.0, base_height-fill_height), 0.0, 1.0);
	if (layer_mode != 0) {
		float location = layer_mode == 1 ? depth : 1.0-depth;
		location += sin(inside.x*0.045)*0.025;
		float spread = layer_feather*0.5;
		float blend = 1.0-smoothstep(layer_part-spread, layer_part+spread, location);
		color = mix(color, layer_color.rgb, blend*0.93);
		density = mix(density,layer_alpha,blend);
	}
	// Preserve the mixed hue, with stronger colour in the body and a cool
	// transmitted tint for clear drinks. The drink, not the cup, sets the hue.
	float radius = cavity_radius(inside.y);
	float x = (inside.x-cx)/radius;
	float edge = max(0.,radius-abs(inside.x-cx));
	float clear = 1.-smoothstep(.43,.62,density);
	float bright = max(color.r,max(color.g,color.b));
	float pale = smoothstep(.62,.96,bright);
	float warmth = smoothstep(.03,.24,color.r-color.b);
	vec3 water = mix(vec3(.35,.667,.71),vec3(.92,.75,.44),smoothstep(.008,.085,color.r-color.b));
	// Keep the originally cool glass highlights while the dilute juice warms.
	water = mix(water,vec3(.985,.951,.595),juice);
	float strength = bright-min(color.r,min(color.g,color.b));
	color = mix(color,vec3(bright)-(vec3(bright)-color)*(1.095+.38*pale),.79);
	color = mix(color,water,clear*.95*(1.-smoothstep(.09,.33,strength)));

	if (count>0) {
		vec3 lab = to_lab(color);
		for (int j=0; j<count; j++) {
			vec4 spot = centers[j];
			float amount = plume(vec2(inside.x-spot.x,inside.y-y),spot);
			lab = mix(lab,pigments[j],amount);
			sheen += amount;
		}
		color = from_lab(lab);
	}

	float fleck = grain(floor(inside*1.28))-.5;
	float bloom = wash(inside*.062)+.46*wash(inside*.211)-.73;
	float tooth = fleck*.073+bloom*.075;
	// Warm light through pale gold pushes the shadow towards amber.
	float gold = pale*warmth*smoothstep(.54,.84,tint.g);
	color.gb *= vec2(1.-.17*gold,1.-.46*gold);
	float pool = smoothstep(.04,.80,depth+.06*bloom);
	float concave = smoothstep(.54,1.,abs(x));
	float outline = 1.-smoothstep(.5,3.8,edge+bloom);
	color *= 1.-.17*pool-.13*concave-.135*outline;
	float shade = smoothstep(.015,.06,depth)*(1.-smoothstep(.075,.35,depth));
	color *= 1.-.13*shade;
	color += tooth*(.56+.44*bright);

	// Light entering from upper left catches the lower right of the bowl.
	float caustic = depth+.155*x*x+.105*x+.061*bloom;
	float bounce = smoothstep(.62,.96,caustic)*(1.-smoothstep(.98,1.15,caustic));
	float streak = smoothstep(.778,.839,caustic)*(1.-smoothstep(.854,.908,caustic));
	streak *= smoothstep(-.59,.55,x+.46*bloom);
	vec3 warm = mix(vec3(1.,.65,.30),vec3(.87,.98,1.),clear);
	vec3 sun = mix(color,warm,.43);
	color += sun*(.38*bounce+.21*streak)*smoothstep(2.,12.,edge);
	float uv_light = (x+.75+.04*depth+.018*bloom)*8.;
	float window = exp(-uv_light*uv_light);
	color += mix(vec3(1.,.76,.55),vec3(.76,.94,1.),clear)*window*(.16+.06*bloom);

	// Warm transmission inside each fold, after the depth shading.
	color += vec3(.32,.29,.11)*sheen;
	float alpha = .14*sheen+mix(density+.12*gold,.50,clear)+.064*pool+.056*concave+.08*outline;
	alpha -= .06*window+.065*bounce;
	float coverage = clamp(alpha+foam*.04,.39,.954)*reveal;
	float aa = max(.42,fwidth(front));
	coverage *= smoothstep(0.,max(.6,fwidth(back)),back);
	if(lit) {
		float below = back+.95*bloom;
		float scatter = 1.-smoothstep(.0,13.,below);
		color = mix(color,vec3(1.,.56,.16),scatter*.61);
		coverage *= smoothstep(.0,8.,below);
	} else if(!opaque_mug) {
		float u = (inside.x-extent.x)/max(.01,extent.y-extent.x);
		float rim = smoothstep(.0,2.5,inner_clearance(inside));
		float exposed = 1.-smoothstep(.06,.35,foam);
		float visible = rim*exposed*smoothstep(.0,1.25,arch);
		vec3 cream = vec3(1.,.971,.906);
		vec3 hue = surface_tint.rgb;
		float top = 1.-smoothstep(-aa*.5,aa*.5,front);
		color = mix(color,mix(hue,cream,.18),top*.49*exposed);
		float ink = 1.-smoothstep(.13,.25+aa*.62,abs(front));
		color = mix(color,hue*.72,ink*.44*visible);
		float edge_glint = 1.-smoothstep(.0,aa*.69,abs(front+aa*.78));
		float far_glint = 1.-smoothstep(.0,aa*.85,abs(back-aa*.53));
		float light = .17+.54*exp(-pow(abs(u-.14)*14.,2.))+.37*exp(-pow(abs(u-.84)*20.,2.));
		color = mix(color,mix(cream,hue,.19),visible*(edge_glint*light+.30*far_glint));
		coverage += visible*(1.-coverage)*(.27*top+.31*edge_glint);
	}
	COLOR = vec4(clamp(color,0.,1.),coverage*wet_coverage(inside));
}
