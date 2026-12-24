shader_type canvas_item;
render_mode unshaded;
#include "res://code/cup_cavity.gdshaderinc"
uniform bool allow_air = false;
varying vec2 position_in_glass;
void vertex() {
	position_in_glass = VERTEX;
}
void fragment() {
	if (allow_air) {
		// The opening has no horizontal cap. Only the side walls and foot
		// can clip a handle crossing the mouth.
		vec2 p = position_in_glass;
		float side = cavity_radius(p.y)-abs(p.x-cx);
		COLOR.a *= mix(1.,smoothstep(0.,.72,side),smoothstep(0.,12.,p.y));
		COLOR.a *= smoothstep(0.,.72,wall[wall_count-1].y-p.y);
	} else {
		COLOR.a *= smoothstep(0.,.72,inner_clearance(position_in_glass));
	}
}
