shader_type canvas_item;
// Lamplight as in code/lit.gdshader, gentler because this drawing is already bright, laid over the finished figure so no seam shows.
uniform float rise = 26.; uniform float power = 1.; uniform float nib = 2.;
// The ring of gold he comes through, the same as in code/lit.gdshader but read off the joined figure.
uniform vec3 ring = vec3(400.,0.,-900.); uniform float seat = 960.;
uniform vec2 origin; uniform float zoom = 1.;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform bool supersampled = false;
varying float down; varying vec2 at;
void vertex(){
	down=clamp(1.+VERTEX.y/1298.,0.,1.);
	at=((MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy-origin)/zoom;
}
float ink(vec4 c){ return dot(c.rgb,vec3(.3,.55,.15)); }
void fragment(){
	vec4 c=textureLod(TEXTURE,UV,0.);
	if(supersampled){
		// Average the jointed portrait before unpremultiplying its silhouette.
		vec2 p=.24*fwidth(UV);
		c=.25*(textureLod(TEXTURE,UV-p,0.)+textureLod(TEXTURE,UV+p,0.)
			+textureLod(TEXTURE,UV+vec2(p.x,-p.y),0.)+textureLod(TEXTURE,UV+vec2(-p.x,p.y),0.));
	}
	if(c.a>.0001) c.rgb/=c.a;
	float edge=c.a-textureLod(TEXTURE,UV-vec2(0.,rise*TEXTURE_PIXEL_SIZE.y),0.).a;
	c.rgb=c.rgb*mix(1.03,1.,down)*vec3(1.02,1.,.96)+vec3(1.,.62,.3)*max(edge,0.)*.10*power;
	if(ring.z>-800.){
		float x=(at.x-seat)/ring.x;
		float cut=ring.z+ring.y*sqrt(max(0.,1.-x*x))
			+(texture(noise,at*.0011).r-.5)*150.+(texture(noise,at*.0042+.3).g-.5)*46.+20.;
		float d=at.y-cut;
		vec2 e=nib*TEXTURE_PIXEL_SIZE;
		float gx=ink(textureLod(TEXTURE,UV+vec2(e.x,0.),0.))-ink(textureLod(TEXTURE,UV-vec2(e.x,0.),0.));
		float gy=ink(textureLod(TEXTURE,UV+vec2(0.,e.y),0.))-ink(textureLod(TEXTURE,UV-vec2(0.,e.y),0.));
		float line=smoothstep(.10,.34,length(vec2(gx,gy)));
		float far=1.-smoothstep(60.,360.,-d);
		vec4 drawn=vec4(mix(vec3(.95,.56,.14),vec3(1.,.93,.66),line*far),line*far*(.55+.45*far));
		c.rgb+=c.rgb*vec3(1.,.66,.26)*exp(-max(d,0.)/50.)*.42;
		float there=smoothstep(-24.,34.,d);
		float grey=dot(c.rgb,vec3(.3,.55,.15));
		// A shade paler than in the game, or his white hair goes yellow.
		vec4 wash=vec4(mix(vec3(.34,.15,.06),vec3(1.,.90,.72),smoothstep(.08,.85,grey)),c.a*smoothstep(-190.,-10.,d));
		wash.rgb=mix(wash.rgb,drawn.rgb,drawn.a);
		wash.a=max(wash.a,drawn.a);
		vec4 o=vec4(mix(wash.rgb,c.rgb,there),mix(wash.a,c.a,there));
		float hem=exp(-d*d/90.)*c.a*.30;
		c=mix(o,vec4(1.,.90,.60,1.),hem);
	}
	COLOR=c;
}
