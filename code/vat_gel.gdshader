shader_type canvas_item;
render_mode unshaded;

uniform vec4 cavity;
uniform vec4 mouth;
uniform vec4 jade : source_color;
uniform vec4 meal : source_color;
uniform float tint;
uniform float seconds;
uniform float anticipation;
uniform float stretch;
uniform float sway;
uniform float age;
uniform float ice;
uniform bool smoke;
uniform int pops;
uniform bool quiet;
uniform vec2 vat_size;
varying vec2 at;

void vertex(){
	at=VERTEX/vat_size;
}

float grit(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float wash(vec2 p){
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p)), i=floor(p);
	return mix(mix(grit(i),grit(i+vec2(1.,0.)),f.x),mix(grit(i+vec2(0.,1.)),grit(i+1.),f.x),f.y)-.5;
}
float sq(float f){return f*f;}
float falloff(vec2 p){return exp(-dot(p,p));}
float lens(vec2 p,float aa){
	float r=length(p);
	float ring=1.-smoothstep(.04,.18+aa,abs(r-.83));
	float light=1.-smoothstep(.0,.42+aa,length(p+vec2(.29,.38)));
	return ring*(.54+.51*p.y)+light*.91-.23*(1.-smoothstep(.48,.9,r));
}
float arc(vec2 p, float width, float aa){
	return 1.-smoothstep(width,width+aa,length(p-vec2(clamp(p.x,-1.,1.),.38*sq(clamp(p.x,-1.,1.)))));
}

void fragment(){
	vec2 p=at;
	float pixel=max(.002,fwidth(p.y));
	vec3 gold=vec3(1.,.82,.38);
	vec3 cream=vec3(1.,.957,.734);
	float t=seconds;
	float a=anticipation;
	float k=stretch;
	float x=p.x-.5;
	// A displaced superellipse clipped by a second, fixed glass wall.
	vec2 wall=abs((p-cavity.xy)/cavity.zw);
	float mask=1.-smoothstep(.93,1.,pow(wall.x,2.55)+pow(wall.y,2.55));
	float hit=quiet ? 0. : exp(-age*5.8);
	float wave=hit*cos(abs(x)*28.-age*21.)*.036;
	float wobble=.009*sin(t*2.65+10.*x)+.006*cos(x*25.-1.4*t);
	float height=max(.20,.447+k);
	float h=(.832-p.y)/height;
	float offset=sway*smoothstep(.02,.94,h);
	float radius=.396-.22*k+.039*sin(h*4.4)+.014*cos(t*1.7+2.7*h);
	float u=(x-offset)/radius;
	float v=(p.y-.832+height*.42+wobble+wave)/(.58*height);
	float cap=pow(abs(u),2.4)+pow(abs(v),2.12);
	float crest=1.-smoothstep(.93,1.03,cap);
	vec3 color=mix(jade.rgb,meal.rgb,tint);
	float light=clamp(.68-.42*u-.31*v,.0,1.);
	float grain=grit(floor(p*195.))-.5;
	float bloom=wash(p*13.)+.35*wash(p*39.);
	vec3 dark=mix(color*.36,vec3(.19,.185,.083),.27);
	vec3 flesh=mix(color*.72,color*1.07,light);
	flesh=mix(flesh,dark,.64*smoothstep(.49,1.04,cap)+.23*smoothstep(.70,.828,p.y));
	// Deep body, amber reflected light near the foot, broken window light.
	flesh+=mix(color,gold,.44)*(.24*falloff(vec2((u-.27)*1.7,(v-.19)*3.4)));
	flesh+=cream*.28*exp(-sq((cap-.8+.058*bloom)*9.))*light;
	flesh+=cream*(.70*falloff(vec2((u+.51)*6.,(v+.69-.22*u)*14.))
		+.63*falloff(vec2((u+.73)*22.,(v+.42)*16.)));
	flesh+=vec3(.098*grain+.079*bloom);
	float face_y=.826-height*.49;
	vec2 f=vec2((x-offset*.82)*1.25,p.y-face_y);
	for(int i=0;i<6;i++){
		float n=float(i);
		float side=mod(n,2.)*2.-1.;
		float row=floor(n*.5);
		vec2 q=vec2(.5+side*(.248+.051*cos(n*2.55)+.016*sin(t+n))+.012*cos(t*1.85+n),
			.745-height*(.114+.189*row+.028*sin(n*2.84)+.066*cos(t*(.60+.065*n)+n)));
		q.y=min(q.y,.719-.013*sin(t+n));
		float r=.017+.014*(.5+.5*sin(n*2.21));
		flesh+=cream*lens((p-q)*vec2(1.26,1.)/r,pixel/r)*.58;
	}
	if(ice>0. && age<1.48){
		for(int i=0;i<2;i++){
			if(float(i)>=ice) break;
			float dir=i==0 ? -1. : 1.;
			vec2 q=p-vec2(.5+dir*(.213+.036*sin(2.7*age)),.49+.22*(1.-exp(-4.*age))+.024*sin(dir+age*6.));
			q=mat2(vec2(.92,.39*dir),vec2(-.39*dir,.92))*q;
			vec2 corner=abs(q*vec2(1.26,1.))-vec2(.034);
			float d=length(max(corner,vec2(0.)))+min(max(corner.x,corner.y),0.)-.024;
			float melt=(1.-smoothstep(.32,1.45,age))*(1.-smoothstep(-pixel,pixel,d));
			flesh=mix(flesh,vec3(.82,.94,.89),melt*(.46+.32*smoothstep(-.02,0.,d)));
		}
	}
	// Liquid eyes track the crown. A closed smiling arc replaces each eye
	// at impact. No deformation of the eye shapes during a blink.
	float pleased=smoothstep(.035,.125,age)*(1.-smoothstep(.49,.68,age));
	float blink=max(pleased,quiet?0.:1.-smoothstep(.045,.097,abs(mod(t,4.9)-3.4)));
	vec3 ink=vec3(.19,.18,.098);
	vec2 eye=vec2(abs(f.x)-.113,f.y+.012+.025*a);
	float eye_open=1.-smoothstep(.87,1.+pixel*19.,length(eye/vec2(.035,.045)));
	float eye_line=arc(eye/.039,.244,pixel*22.);
	flesh=mix(flesh,ink,mix(eye_open,eye_line,blink));
	flesh+=cream*(1.-blink)*.99*falloff((eye+vec2(.009,.017))/.012);
	flesh=mix(flesh,vec3(.98,.586,.295),.48*falloff((vec2(abs(f.x),f.y)-vec2(.176,.04))/vec2(.05,.022)));
	float opening=max(a*.73,hit);
	float smile=arc(vec2(f.x,-f.y+.05)/.048,.166,pixel*18.);
	float gulp=1.-smoothstep(.8,1.07,length((f-vec2(0.,.043))/vec2(.042,.052)));
	flesh=mix(flesh,ink,mix(smile,gulp,smoothstep(.21,.52,opening)));
	float ring=length(vec2(x*1.07,(p.y-.862+height)*3.3));
	flesh+=gold*hit*exp(-sq((ring-age*.92)*32.));
	float halo=exp(-sq((length((p-mouth.xy)/mouth.zw)-1.)*3.2));
	flesh+=gold*a*smoothstep(.72,.98,cap)*.32;
	float alpha=crest*mask*(.84+.13*smoothstep(.45,1.,cap));
	vec3 rgb=mix(gold,flesh,alpha>.003?1.:0.);
	alpha=max(alpha,halo*.25*a);
	// Four fizz beads rise and pop in sequence. The little plume only
	// follows hot drinks. Nothing with a persistent lifetime is allocated.
	if(!quiet && age<1.55) {
		for(int i=0;i<pops;i++){
			float n=float(i);
			float life=(age-.105*n)/(.58+.064*mod(n,3.));
			if(life>0. && life<1.){
				float px=.5+.221*sin(n*2.33+.36)+.029*sin(life*6.+n);
				float py=.43-(.49+.13*cos(2.*n))*life;
				float radius_b=(.035+.012*cos(n*4.))*(.65+.48*life+.68*smoothstep(.78,1.,life));
				vec2 b=(p-vec2(px,py))*vec2(1.26,1.)/radius_b;
				float r=length(b);
				float beads=smoothstep(.0,.12,life)*(1.-smoothstep(.82,1.,life));
				float op=beads*(1.-smoothstep(.81,1.+pixel*14.,r));
				float glint=lens(b,pixel/radius_b);
				rgb=mix(rgb,mix(color,cream,.45)+glint*.63,smoothstep(.03,.22,op));
				alpha=max(alpha,op*(.5+.47*abs(glint)));
			}
		}
		if(smoke && p.y<mouth.y){
			float z=mouth.y-p.y;
			float curl=x-.049*sin(z*19.-age*5.)-.05*z;
			float vapor=exp(-sq(curl/(.02+.114*z)))*exp(-sq((z-age*.37)*6.))*(1.-smoothstep(.52,1.42,age));
			rgb=mix(rgb,vec3(.90,.865,.705),smoothstep(.0,.24,vapor));
			alpha=max(alpha,.44*vapor);
		}
	}
	COLOR=vec4(rgb,alpha);
}
