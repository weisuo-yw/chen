shader_type canvas_item;

uniform vec2 origin;
uniform sampler2D eye_texture : filter_linear, repeat_disable;
uniform float gaze = 0.;

// Ink boundaries in student_b_v3. Preserve the upper and lower lids exactly
// while moving both irises, including the highlights, by the same amount.
float upper(float x, bool left_eye) {
    float delta = x-(left_eye ? 538. : 668.);
    return left_eye ? 383.8+.009*delta*delta : 379.8+.012*delta*delta;
}

float lower(float x, bool left_eye) {
    float delta = x-(left_eye ? 546. : 662.);
    return left_eye ? 406.3-.0042*delta*delta : 402.9-.0038*delta*delta;
}

void fragment() {
    vec2 p = origin+UV/TEXTURE_PIXEL_SIZE;
    bool left_eye = p.x<606.;
    float offset = 4.8*gaze;
    float src = clamp(p.x-offset,left_eye ? 526. : 647.,left_eye ? 562. : 682.);
    float lo = left_eye ? 521. : 641.;
    float hi = left_eye ? 569. : 688.;
    float sides = min(p.x-lo,hi-p.x);
    float margin = min(p.y-upper(p.x,left_eye),lower(p.x,left_eye)-p.y);
    float w = smoothstep(.0,1.3,margin)*smoothstep(.0,4.,sides);
    // Newly exposed slivers use the nearest visible iris just inside the lid.
    float white = smoothstep(11.,16.,abs(src-(left_eye ? 545. : 664.)));
    float y = max(upper(src,left_eye)+.6+2.*white,min(lower(src,left_eye)-.45-white,p.y));
    vec2 sample_uv = UV+(vec2(src,y)-p)*TEXTURE_PIXEL_SIZE;
    vec4 still = texture(TEXTURE,UV);
    vec4 look = texture(eye_texture,sample_uv);
    COLOR = mix(still,look,w*min(1.,abs(gaze)*16.));
}
