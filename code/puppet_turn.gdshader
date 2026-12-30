shader_type canvas_item;
// The hair behind the head hangs back a little when the head moves; under the jaw a soft shadow falls on the neck.
uniform vec2 origin; uniform vec2 sheet; uniform bool trunk = false;
uniform vec2 back; uniform vec2 slip;
uniform sampler2D jaw : filter_linear_mipmap, repeat_disable;
uniform vec4 jaw_rect;
void vertex(){
	if(!trunk) VERTEX+=back;
}
void fragment(){
	vec2 p=origin+UV*sheet;
	if(trunk && p.y<615. && p.y>440. && abs(p.x-612.)<102.){
		vec2 uv=(p-vec2(5.,26.)-slip-jaw_rect.xy)/jaw_rect.zw;
		float shade=textureLod(jaw,uv,3.).a*(1.-smoothstep(552.,603.,p.y));
		COLOR.rgb*=mix(vec3(1.),vec3(.86,.75,.71),shade);
	}
}
