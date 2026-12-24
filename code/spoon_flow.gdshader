shader_type canvas_item;
render_mode unshaded;
#include "res://code/cup_cavity.gdshaderinc"

varying vec2 local;
void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 liquid = COLOR.rgb;
	float opacity;
	float clear = 1.-smoothstep(.03,.2,liquid.r-liquid.b);
	liquid = mix(liquid,vec3(.56,.8,.84),clear*.69);
	if (UV.x<1.5) {
		// A single smoothly tapered pear. Both triangles evaluate the same
		// field; all shading is inside the silhouette, without an ink stroke.
		vec2 p = (UV-.5)*vec2(2.72,4.);
		float y = (p.y+.09)/1.45;
		float radius = .86+.41*y;
		vec2 q = vec2(p.x/radius,y);
		float d = length(q);
		float aa = max(.065,.7*fwidth(d));
		// Preserve the citrus hue against both light oak and dark linen.
		float rim = smoothstep(.6,1.,d);
		vec2 spot = (q+vec2(.36,.11))*vec2(1.,.76);
		float lens = exp(-15.*dot(spot,spot));
		float caustic = smoothstep(.28,.84,y)*(1.-smoothstep(.74,1.,d));
		liquid = mix(liquid,liquid*vec3(.57,.48,.32),rim*.78);
		liquid = mix(liquid,vec3(1.,.985,.85),.96*lens+.48*caustic);
		opacity = (.67+.16*rim+.32*lens+.11*caustic)*(1.-smoothstep(1.-aa,1.+aa,d));
	} else {
		// The strip has a soft cross-section and tapered ends. A broad
		// reflection in the fluid replaces the separate bright polyline.
		float u = (UV.x-2.5)*2.;
		float aa = clamp(fwidth(u),.06,.7);
		float silk = exp(-5.*(u+.23)*(u+.23));
		liquid = mix(liquid,vec3(.995,.968,.852),silk*.27);
		opacity = (.59+.1*silk)*(1.-smoothstep(.32-aa*.28,1.,abs(u)));
		opacity *= smoothstep(0.,.13,UV.y)*(1.-smoothstep(.86,1.,UV.y));
	}
	// Open mouth: clip laterally, never at a horizontal air/water seam.
	float edge = cavity_radius(local.y)-abs(local.x-cx);
	opacity *= mix(1.,smoothstep(.0,1.25,edge),smoothstep(0.,12.,local.y));
	opacity *= smoothstep(0.,1.,wall[wall_count-1].y-local.y);
	COLOR = vec4(liquid,opacity);
}
