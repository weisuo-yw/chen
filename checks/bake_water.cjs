// Lime squeeze only. All other water sounds use the cut_*.cjs recording cutters. Run node checks/bake_water.cjs from the project root.
// Source material: CC0 glass-bowl pour (see CREDITS.md). No runtime dependency.
const fs = require("node:fs");
const folder = "assets/audio/";
const source = fs.readFileSync(folder + "pour.wav");
const hz = 48000;
if (source.readUInt32LE(24)!==hz || source.readUInt16LE(22)!==1 ||
    source.readUInt16LE(34)!==16 || source.toString("ascii",36,40)!=="data")
  throw Error("Expected mono 48k PCM16 in pour.wav");
const water = new Float64Array((source.length-44)/2);
for(let i=0;i<water.length;i++) water[i]=source.readInt16LE(44+2*i)/32768;
const block = ms=>new Float64Array(ms*48);
const fade = n=>.5-.5*Math.cos(Math.PI*Math.min(1,Math.max(0,n)));

// Butterworth biquads remove cabinet rumble without smearing the little crests.
function filter(x,f,high=false){
  const w=2*Math.PI*f/hz, c=Math.cos(w), a=Math.sin(w)/Math.SQRT2;
  const b0=(1+(high?c:-c))*.5, b1=high?-2*b0:2*b0;
  let x1=0,x2=0,y1=0,y2=0;
  for(let i=0;i<x.length;i++){
    const y=(b0*x[i]+b1*x1+b0*x2+2*c*y1-(1-a)*y2)/(1+a);
    x2=x1;x1=x[i];y2=y1;x[i]=y1=y;
  }
  return x;
}
function wash(out,start,len,offset,rate,level,attack,low,high){
  const w=block(len);
  if (start*48+w.length>out.length || offset*48+w.length*rate+1>water.length) throw Error("Window out of bounds");
  for(let i=0;i<w.length;i++){
    const u=offset*48+i*rate,j=Math.floor(u);
    w[i]=water[j]+(water[j+1]-water[j])*(u-j);
  }
  filter(filter(w,low,true),high);
  for(let i=0;i<w.length;i++){
    const t=i/48;
    out[48*start+i]+=w[i]*level*fade(t/attack)*fade((len-t)/(len-attack));
  }
}
function save(name,x,target,top=3850){
  filter(filter(x,155,true),top);
  const out=Buffer.alloc(44+x.length*2);
  source.copy(out,0,0,44);
  out.writeUInt32LE(out.length-8,4);
  out.writeUInt32LE(out.length-44,40);
  let peak=0,energy=0;
  x.forEach((s,i)=>{
    s*=fade((x.length-1-i)/700);
    peak=Math.max(Math.abs(s),peak);
    energy+=s*s;
    x[i]=s;
  });
  const gain=Math.min(.66/peak,Math.pow(10,target/20)/Math.sqrt(energy/x.length));
  x.forEach((s,i)=>out.writeInt16LE(Math.round(32767*s*gain),44+2*i));
  fs.writeFileSync(folder+name+".wav",out);
}
const squeeze=block(81);
wash(squeeze,0,79,56,1.06,.71,27,716,3400);
wash(squeeze,19,58,656,.97,.42,14,590,2870);
save("pulp",squeeze,-25);
