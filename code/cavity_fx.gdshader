shader_type canvas_item;
render_mode unshaded;
#include "res://code/cup_cavity.gdshaderinc"
uniform bool allow_air = false;
varying vec2 position_in_glass;
void vertex() {
	position_in_glass = VERTEX;
}
void fragment() {
	if (!allow_air || position_in_glass.y >= wall[0].y) {
		COLOR.a *= smoothstep(0.,.72,inner_clearance(position_in_glass));
	}
}
