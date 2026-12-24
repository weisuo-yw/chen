shader_type canvas_item;
render_mode unshaded;
#include "res://code/cup_cavity.gdshaderinc"

uniform bool spoon_in_glass = false;
varying vec2 pane;

void vertex() {
	pane = VERTEX;
}

void fragment() {
	vec4 glass = texture(TEXTURE, UV);
	float x = pane.x - cx;
	float radius = cavity_radius(pane.y);
	float edge = radius - abs(x);
	float bottom = wall[wall_count-1].y - pane.y;

	// The whole sprite is already behind the drink. Keep the lip, thick
	// glass foot and warm metallic details in front, not a second pale wash.
	float border = 1.-smoothstep(.0, 8., edge);
	float foot = 1.-smoothstep(4., 10.5, bottom);
	float rim = (1.-smoothstep(6.,25.,pane.y-wall[0].y))*smoothstep(.52,.94,glass.a);
	float amber = smoothstep(.265,.426,glass.r-glass.b);
	float ink = 1.-smoothstep(.49,.78,glass.g);
	float etched = max(amber,ink);
	// Smooth the highlight mask, not the artwork. The pigment flecks in
	// the actual glass should not turn into pinholes in the reflection.
	vec2 step_uv = TEXTURE_PIXEL_SIZE*1.5;
	float light = glass.g*.36;
	light += .16*(texture(TEXTURE,UV+vec2(step_uv.x,0.)).g+texture(TEXTURE,UV-vec2(step_uv.x,0.)).g);
	light += .16*(texture(TEXTURE,UV+vec2(0.,step_uv.y)).g+texture(TEXTURE,UV-vec2(0.,step_uv.y)).g);
	float glint = smoothstep(.888,.963,light)*smoothstep(.77,.965,glass.a);
	glint *= smoothstep(.51,.79,abs(x)/radius);
	float coating = max(max(border,foot),max(rim,etched));
	float reflection = mix(.062,.91,max(coating,glint));
	if (spoon_in_glass) {
		// The painted rim projects as an ellipse. Its rear arc is already
		// on the back wall. Only the near arc may cross the brass handle.
		float arc = sqrt(max(0.,1.-x*x/(91.*91.)));
		float inner_lip = 11.+14.*arc;
		reflection *= smoothstep(inner_lip-3.,inner_lip+.5,pane.y);
	}
	COLOR = vec4(glass.rgb,glass.a*reflection);
}
