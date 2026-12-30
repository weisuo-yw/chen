shader_type canvas_item;

// Lids sit above the glasses. Shift the two iris samples inside each
// painted opening, never the frame, lash line or corners of the eyes.
uniform vec2 origin;
uniform float gaze = 0.0;
uniform sampler2D eye_texture : filter_linear, repeat_disable;

vec2 lids(float dx, bool left) {
    if(left) {
        return vec2(344.5 - 0.115*dx + .016*dx*dx, 367.15 - .075*dx - .006*dx*dx);
    }
    return vec2(334.0 - .20*dx + .018*dx*dx, 357.30 - .165*dx - .009*dx*dx);
}

void fragment() {
    vec2 p = origin + UV / TEXTURE_PIXEL_SIZE;
    bool left = p.x < 580.;
    float dx = p.x - (left ? 511. : 647.);
    float offset = gaze*(left ? 4.15 : 3.95);
    vec2 a = lids(dx,left);
    vec2 b = lids(dx-offset,left);
    float margin = min(p.y-max(a.x,b.x),min(a.y,b.y)-p.y);
    float weight = smoothstep(0.,1.55,margin)*(1.-smoothstep(20.,26.,abs(dx)));
    vec4 still = texture(TEXTURE, UV);
    vec4 iris = texture(eye_texture, UV - vec2(offset * TEXTURE_PIXEL_SIZE.x, 0.));
    COLOR = mix(still,iris,weight*smoothstep(0.,1.,abs(offset)));
}
