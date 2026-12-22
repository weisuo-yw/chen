shader_type canvas_item;
render_mode unshaded;

#include "res://code/surface_wave.gdshaderinc"
uniform vec4 wine_color : source_color = vec4(0.88, 0.51, 0.57, 1.0);
uniform float floor_height = 48.0;
varying vec2 cup_pos;

void vertex() {
	cup_pos = VERTEX;
}

void fragment() {
	float depth_under = cup_pos.y-wave_y(cup_pos.x)+arc_at(cup_pos.x);
	float art_mask = texture(TEXTURE, UV).a*smoothstep(0.,1.,depth_under);
	float depth = smoothstep(0.0, 50.0, cup_pos.y - floor_height);
	COLOR = vec4(wine_color.rgb, art_mask * wet_coverage(cup_pos) * mix(0.35, 0.45, depth));
}
