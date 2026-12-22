shader_type canvas_item;
render_mode unshaded;
uniform vec2 start;
uniform vec2 finish;
uniform vec4 colorant : source_color;
uniform float time;
uniform float duration;
uniform float flight;
uniform float radius;
varying vec2 q;
void vertex(){q=VERTEX;}
void fragment(){
	float span=max(1.,finish.y-start.y);
	float y=clamp((q.y-start.y)/span,0.,1.);
	float fall=(sqrt(y+.018)-sqrt(.018))/(sqrt(1.018)-sqrt(.018));
	float phase=time-fall*flight;
	float gate=smoothstep(0.,.041,phase)*(1.-smoothstep(duration-.068,duration,phase));
	float center=mix(start.x,finish.x,fall)+(1.88*sin(phase*29.)+.7*cos(phase*48.))*y;
	float r=max(.25,radius*gate*(1.-.39*fall)*(.89+.10*sin(phase*45.)+.044*cos(phase*74.)));
	float u=(q.x-center)/r;
	float cover=(1.-smoothstep(.80,1.1,abs(u)))*gate*smoothstep(-1.,2.,q.y-start.y)*(1.-smoothstep(.91,1.,y));
	vec3 shade=colorant.rgb*(1.05-.22*u*u+.079*sin(phase*36.));
	float key=exp(-abs(u+.48+.16*sin(phase*25.))*9.)*(.50+.42*sin(phase*37.));
	key+=exp(-abs(u-.68+.08*cos(phase*58.))*9.)*(.16+.16*cos(phase*60.));
	COLOR=vec4(mix(shade,vec3(1.,.95,.73),key),cover*(.29+.59*colorant.a));
}
