// Painted cavity in vessel-local pixels. Atlas UVs are only for sampling art.
uniform int wall_count;
uniform vec2 wall[16];
uniform float cx;

float cavity_radius(float y) {
	float half_width = wall[0].x;
	for (int j = 1; j < 16; j++) {
		if (j >= wall_count) break;
		vec2 a = wall[j-1], b = wall[j];
		half_width = mix(a.x, b.x, clamp((y-a.y)/max(.01, b.y-a.y), 0., 1.));
		if (y <= b.y) break;
	}
	return max(half_width, 0.001);
}

float inner_clearance(vec2 p) {
	return min(min(p.y-wall[0].y,wall[wall_count-1].y-p.y),cavity_radius(p.y)-abs(p.x-cx));
}
