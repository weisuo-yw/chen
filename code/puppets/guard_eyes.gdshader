shader_type canvas_item;

// The near and far eye have different apertures. Only translate the iris
// sample inside the open lids. The eye contour and scales remain stationary.
uniform vec2 origin;
uniform float gaze = 0.0;
uniform sampler2D eye_texture : filter_linear, repeat_disable;

void fragment() {
    vec2 p = origin + UV / TEXTURE_PIXEL_SIZE;
    bool far_eye = p.x < 510.;
    float dx = p.x - (far_eye ? 453. : 613.);
    float top = far_eye ? 296.9 + .19*dx + .009*dx*dx : 294.7 + .0039*dx*dx;
    float bottom = far_eye ? 315.5 - .028*dx*dx : 317.1 - .0135*dx*dx;
    float limits = far_eye ? min(p.x - 433., 465. - p.x) : min(p.x - 581.,643. - p.x);
    float offset = gaze*(far_eye ? 2.6 : 4.8);
    float local_x = dx-offset;
    float source_top = far_eye ? 296.9+.19*local_x+.009*local_x*local_x : 294.7+.0039*local_x*local_x;
    float source_bottom = far_eye ? 315.5-.028*local_x*local_x : 317.1-.0135*local_x*local_x;
    // Do not pull the dark outside corner into the sclera on a left glance.
    limits = min(limits, (far_eye ? 465. : 642.) - (p.x-offset));
    float margin = min(p.y-max(top,source_top),min(bottom,source_bottom)-p.y);
    float weight = smoothstep(0.,2.,margin)*smoothstep(0.,far_eye ? 4.:7.,limits);
    vec4 rest = texture(TEXTURE,UV);
    vec4 shifted = texture(eye_texture,UV-vec2(offset*TEXTURE_PIXEL_SIZE.x,0.));
    COLOR = mix(rest,shifted,weight*smoothstep(0.,1.,abs(offset)));
}
