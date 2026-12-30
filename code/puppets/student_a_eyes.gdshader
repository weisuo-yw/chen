shader_type canvas_item;
uniform vec2 origin;
uniform float gaze = 0.0;
uniform sampler2D eye_texture : filter_linear, repeat_disable;

// Measured upper and lower ink lines of the two open eyes in student_a_v4.
// Translate only the visible iris and sclera, leaving the lids stationary.
vec2 aperture(float x, bool left) {
    if (left) return vec2(372.2 + .065*x + .013*x*x, 390.6 - .067*x - .006*x*x);
    // The inner corner of the right eye curves down much more sharply.
    float upper = 370.0 - .045*x + (x < 0. ? .0205 : .0075)*x*x;
    return vec2(upper, 386.8 + .02*x - .0048*x*x);
}

void fragment() {
    vec2 p = origin + UV/TEXTURE_PIXEL_SIZE;
    bool left = p.x < 570.;
    float dx = p.x - (left ? 519.6 : 621.1);
    float offset = 4.45*gaze;
    vec2 lid = aperture(dx,left);
    float sample_x = clamp(dx-offset,left ? -20. : -18.,20.);
    vec2 source = aperture(sample_x,left);
    float margin = min(p.y-lid.x,lid.y-p.y);
    float edge = 23. - abs(dx);
    float visible = smoothstep(-.25,1.2,margin)*smoothstep(0.,4.,edge);
    vec2 sample_pos = p+vec2(sample_x-dx,0.);
    sample_pos.y = clamp(p.y,source.x+1.65,source.y-1.45);
    vec4 original = texture(TEXTURE,UV);
    vec4 shifted = texture(eye_texture,(sample_pos-origin)*TEXTURE_PIXEL_SIZE);
    COLOR = mix(original,shifted,visible*smoothstep(0.,1.25,abs(offset)));
}
