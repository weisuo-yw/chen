shader_type canvas_item;
render_mode unshaded;
uniform vec4 window;
uniform vec4 mouth;
uniform vec4 cavity;
uniform bool front;
uniform bool split;
uniform float lantern;
void fragment(){
	vec2 p = (UV-window.xy)/window.zw;
	vec4 art = texture(TEXTURE,UV);
	float u = (p.x-mouth.x)/mouth.z;
	float rim_line = mouth.y+mouth.w*sqrt(max(0.,1.-u*u));
	float rim = 1.-smoothstep(.02,.065,abs(p.y-rim_line));
	rim *= 1.-smoothstep(1.,1.09,abs(u));
	float lip = smoothstep(rim_line-.01,rim_line+.006,p.y);
	if(!split){
		// The combined illustration has a translucent pane. Put its empty
		// chamber behind the gel and isolate just the specular glaze in front.
		vec2 d = abs((p-cavity.xy)/cavity.zw);
		float bevel = smoothstep(.85,1.04,pow(d.x,2.5)+pow(d.y,2.5));
		float glint = smoothstep(.78,.99,art.g)*smoothstep(.40,.98,art.a);
		float metal = smoothstep(.27,.39,art.r-art.b);
		float band = (1.-smoothstep(.046,.077,p.y-rim_line))*(1.-smoothstep(.99,1.06,abs(u)));
		float frame = max(max(bevel,band),max(metal,glint));
		if(front){
			art.a *= lip*mix(.13,1.,frame);
		} else {
			art.a *= 1.-lip*smoothstep(.89,1.,frame)*.95;
		}
	}
	art.rgb = mix(art.rgb,vec3(1.,.827,.396),rim*lantern*.44);
	art.a *= smoothstep(.035,.16,art.a);
	COLOR=art;
}
