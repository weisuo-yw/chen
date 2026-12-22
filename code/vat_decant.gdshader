shader_type canvas_item;
render_mode unshaded;
#include "res://code/cup_cavity.gdshaderinc"
uniform float tilt;
uniform float level;
uniform float drain;
uniform vec4 shade : source_color;
varying vec2 p;

void vertex(){
	p=VERTEX;
}

void fragment(){
	vec4 glass=texture(TEXTURE,UV);
	// Gravity remains screen-down as the illustration pivots around its mouth.
	float radius=cavity_radius(p.y);
	float dist=min(radius-abs(p.x-cx),min(p.y-wall[0].y,wall[wall_count-1].y-p.y));
	vec2 gravity=vec2(sin(tilt),cos(tilt));
	// A finite head above the lower lip keeps the last trickle attached
	// to the shoulder of round bottles as the pour angle increases.
	float head=max(wall[0].x*.50,(wall[wall_count-1].y-level)*.42);
	float mouth=dot(wall[0],gravity);
	float rest=mix(level,mouth-head,smoothstep(.06,1.90,tilt));
	float depth=dot(p-vec2(cx,0.),gravity)-mix(rest,mouth,drain*drain);
	float ink=1.-smoothstep(.48,.88,glass.g);
	float mask=smoothstep(.1,5.,dist)*smoothstep(-1.,1.,depth)*(1.-smoothstep(.75,1.,drain));
	float w=(p.x-cx)/radius;
	vec3 pigment=shade.rgb*(.92-.19*w*w+.10*cos(3.*w));
	pigment+=vec3(.96,.79,.52)*(.23*exp(-abs(depth)*.34)+.16*exp(-abs(w+.75)*16.));
	float a=mask*(.6+shade.a*.37)*(1.-ink*.9);
	COLOR=vec4(mix(glass.rgb,pigment,a),max(glass.a,a));
}
