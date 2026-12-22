shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec4 pigment : source_color;
uniform vec4 pool_tint : source_color;
uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_linear;
uniform float motion;
uniform float landing;
uniform float clock_s;
uniform float start_s;
uniform float end_s;
uniform float viscosity;
uniform float sparkle;
uniform float pulp;
uniform int wall_count;
uniform vec2 wall[16];
uniform float cx;
varying vec2 local;

void vertex(){
	local = VERTEX;
}

float silk(float u, float center, float width, float aa) {
	float span = sqrt(width*width + .12*aa*aa);
	float q = (u-center) / span;
	return (width/span)*exp(-q*q);
}

void fragment(){
	float u = UV.x;
	float side = abs(u);
	float age = UV.y;
	float aa = clamp(fwidth(u),.03,.58);
	float w = 1.0-smoothstep(1.0-aa*1.4,1.0,side);
	float phase = clock_s*motion-age;
	float glass = smoothstep(wall[0].y-1.0,wall[0].y+14.0,local.y);
	if(local.y >= wall[0].y){
		float width = wall[0].x;
		for(int j=1;j<16;j++){
			if(j>=wall_count) break;
			vec2 a=wall[j-1], b=wall[j];
			width = mix(a.x,b.x,clamp((local.y-a.y)/max(.01,b.y-a.y),0.0,1.0));
			if(local.y<=b.y) break;
		}
		float clearance = min(width-abs(local.x-cx),wall[wall_count-1].y-local.y);
		w *= smoothstep(0.0,1.1,clearance);
	}
	float neck = smoothstep(0.0,start_s>0.0 ? .009 : .022,age-start_s);
	float end_fade = smoothstep(0.0,mix(.009,.010,landing),end_s-age);
	float wet = landing*(1.0-smoothstep(.0,.030,end_s-age));
	// 'age' is the flight time carried by the existing ballistic ribbon.
	// Advect all optical detail with the liquid, without changing the mesh.
	float flow = phase;
	float warp = sin(flow*29.3 + .67*sin(15.7*flow));
	float roll = sin(flow*65.7 + 1.17*warp);
	float fold = sin(flow*106.4 + .85*sin(flow*46.7));
	float fine = sin(flow*146.0 + roll);
	float mobility = 1.-.64*viscosity;
	float lean = (.65+.35*mobility)*(.22*roll+.14*fold+.06*fine);
	float fac = clamp(u-lean*(1.-u*u),-1.,1.);
	float chord = sqrt(max(0.,1.-fac*fac));
	float head = 1.-smoothstep(.018,.208,age);
	float clear = (1.-smoothstep(.35,.52,pigment.a))*(1.-smoothstep(.03,.29,abs(pigment.r-pigment.b)));
	vec3 dye = mix(pigment.rgb,pool_tint.rgb,wet*.73);

	// Sample the local background through the moving facets. Limit displacement
	// around the opening and in the wet transition so no rim colour bleeds in.
	vec2 grad = vec2(dFdx(u),dFdy(u));
	float radius_px = 1./max(.04,length(grad));
	vec2 normal = grad*radius_px;
	vec2 tangent = vec2(-normal.y,normal.x);
	float ripple = mobility*(.50*roll+.33*fold+.17*fine);
	vec2 offset = -normal*(fac*(1.58+.51*warp)+.36*ripple) + tangent*(ripple+.28*warp);
	float refract_gain = neck*(1.-.6*wet)*(.54+.46*smoothstep(0.,9.,abs(local.y-wall[0].y)));
	vec3 lens = textureLod(behind,SCREEN_UV+offset*refract_gain*radius_px*SCREEN_PIXEL_SIZE,0.).rgb;

	// Only transmit background light through the pigment. Two passes of
	// unfiltered wood or glass here used to bleach the jet before blending.
	float peak = max(.01,max(dye.r,max(dye.g,dye.b)));
	vec3 filter_rgb = dye/peak;
	float whirl = sin(86.*flow+warp+fac*2.75);
	float pale = smoothstep(.54,.88,dot(dye,vec3(.30,.59,.11)));
	float amber = pale*smoothstep(.03,.24,dye.r-dye.b)*smoothstep(.54,.84,dye.g);
	vec3 core = vec3(peak)-(vec3(peak)-dye)*(1.14+.14*pale);
	core.gb *= vec2(1.-.19*amber,1.-.42*amber);
	core = mix(core,vec3(.31,.65,.72),clear);
	float shade = smoothstep(-.38,.88,.72*whirl-.34*fold+.34*roll+.13*fac);
	float window = smoothstep(-.54,.87,sin(59.*flow+1.55*fac+.72*roll)-.36*whirl);
	vec3 absorption = mix(filter_rgb,core,.52);
	vec3 transmit = lens*mix(vec3(1.),absorption,.93-.27*clear);
	float path = (.10+.21*window+.11*(1.-chord))*(1.-.4*viscosity);
	vec3 body = mix(core,transmit,path+.15*clear);
	float edge = smoothstep(.56,.96,abs(fac));
	body *= 1.04+.09*warp+.12*ripple+.06*head-shade*(.22+.11*pale)-edge*.25;
	vec3 sun = mix(vec3(1.,.95,.80),vec3(.84,.97,.99),clear);
	// Thin, advected specular threads. Preserve the colour of the core
	// even where the projected stream is just a few screen pixels wide.
	float a = sin(85.3*flow+warp+.39*fold+fac*.9);
	float b = sin(48.8*flow+1.47*roll+1.25);
	float key = smoothstep(-.47,.95,a)*(.81+.19*b);
	float fill = smoothstep(.14,1.,b)*(.63-.37*roll);
	float line = silk(u,-.47+lean+.13*warp+.085*roll,.058+.043*key,aa)*key;
	line += silk(u,.51+lean-.14*roll,.052+.034*fill,aa)*fill*.63;
	float gleam = silk(u,.29*warp-lean,.17,aa)*(.5+.5*fold);
	body += (.135+.11*clear)*gleam*mix(filter_rgb,sun,.21);
	body = mix(body,sun,min(.85,line*(.98+.34*clear)));
	float rate = sparkle+pulp*14.;
	float mote = 0.;
	if(rate>.1){
		float cell = floor(phase*rate);
		float lane = .33*sin(cell*13.1);
		vec2 q = vec2((u-lane)*4.6,(fract(phase*rate)-.5)/max(fwidth(age)*rate*1.32,.031));
		mote = 1.-smoothstep(.20,1.20,length(q));
		body = mix(body,pulp>.0?mix(dye,sun,.44):sun,mote*.83);
	}
	// The feathered sides let the wood grain come through, while catches
	// of light are narrow enough to read separately at normal play scale.
	float opacity = pigment.a*(1.-.35*pow(1.-chord,2.))+.08*line+.11*mote;
	opacity *= (1.-mix(.125,.205,clear)*glass)*neck*end_fade;
	COLOR = vec4(clamp(body,0.,1.),w*min(opacity,.94));
}
