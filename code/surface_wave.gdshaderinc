// All surface effects sample the same cup-local spring field as the liquid.
// surface = centre x, mean level, horizontal radius, apparent vertical radius.
uniform vec4 surface;
uniform float half_span;
uniform float offsets[24];
uniform float wave_gain = 1.0;
uniform vec2 extent; // actual left and right wall intersections at this instant

float wave_y(float x) {
	float index = clamp(.5+.5*(x-surface.x)/half_span,0.,1.)*float(offsets.length()-1);
	int i = min(int(index),offsets.length()-2);
	return surface.y + wave_gain*mix(offsets[i],offsets[i+1],index-float(i));
}

float arc_at(float x) {
	float t = 2.*(x-extent.x)/max(.01,extent.y-extent.x)-1.;
	return surface.w*sqrt(max(0.,1.-t*t));
}

// x = contact on the floor, y = normalized wetting time. The glaze on ice
// and the liquid use the same advancing contact line.
uniform vec2 wetting = vec2(0.,1.);
float wet_coverage(vec2 p) {
	if (wetting.y>=1.) return 1.;
	float t = wetting.y;
	float reach = max(abs(extent.x-wetting.x),abs(extent.y-wetting.x));
	float front = 4.+(reach+4.)*(1.-pow(1.-t,1.47));
	float v = (p.y-wave_y(p.x))/max(1.,surface.w);
	float edge = abs(p.x-wetting.x)+1.7*abs(v-.44)+.65*sin(p.y*1.16);
	return (1.-smoothstep(front-3.,front+2.,edge))*smoothstep(.0,.16,t);
}
