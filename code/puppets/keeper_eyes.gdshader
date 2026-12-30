shader_type canvas_item;
uniform vec2 origin;
uniform float gaze = 0.;
uniform sampler2D eye_texture : filter_linear, repeat_disable;

// The measured opening is fixed in the skull. Translate the painted iris,
// extending the last clean sclera sample where the eyelid obscures its rim.
vec2 opening(float x, bool left) {
    float u = left ? x - 540.4 : 670.0 - x;
    float upper = 289.85 + .009*u*u + .034*u;
    float lower = 306.05 - .0053*u*u;
    return vec2(upper,lower);
}
void fragment() {
    vec2 p = origin + UV / TEXTURE_PIXEL_SIZE;
    bool left = p.x < 605.;
    float center = left ? 540.4 : 670.;
    vec2 aperture = opening(p.x,left);
    float margin = min(p.y-aperture.x, aperture.y-p.y);
    float travel = gaze*4.55;
    float t = smoothstep(.0,1.5,margin) * smoothstep(18.,23.,41.-abs(p.x-center));
    float x = center+clamp(p.x-center-travel,-19.,19.);
    vec2 interval = opening(x,left);
    float y = clamp(p.y,interval.x+1.9,interval.y-1.7);
    vec4 rgb = texture(eye_texture,(vec2(x,y)-origin)*TEXTURE_PIXEL_SIZE);
    COLOR = mix(texture(TEXTURE,UV),rgb,t*smoothstep(0.,1.5,abs(travel)));
}
