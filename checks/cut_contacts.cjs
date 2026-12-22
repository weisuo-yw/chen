// node checks/cut_contacts.cjs. FFMPEG can point to an offline FFmpeg binary.
// Only these new takes are written. Never run the previous ice pack cutter here.
const fs = require("node:fs");
const path = require("node:path");
const {execFileSync} = require("node:child_process");
const root = path.resolve(__dirname, "..");
const rate = 44100;
const frame = t => Math.round(t*rate);
const db = x => 20*Math.log10(x);
const ff = process.env.FFMPEG || "ffmpeg";

function loadPCM(name) {
  const b=fs.readFileSync(path.join(root,"raw_foley",name+".wav"));
  let fmt, data;
  for(let i=12;i+8<=b.length;){
    const length=b.readUInt32LE(i+4), tag=b.toString("ascii",i,i+4);
    if(tag==="fmt ") fmt=b.subarray(i+8,i+8+length);
    if(tag==="data") data=b.subarray(i+8,i+8+length);
    i+=8+length+(length&1);
  }
  if (!fmt || !data || fmt.readUInt16LE(0)!==1 || fmt.readUInt16LE(14)!==24)
    throw Error("Expected original 24-bit PCM: "+name);
  const channels=fmt.readUInt16LE(2), hz=fmt.readUInt32LE(4);
  // The cocktailpour data chunk includes one alignment byte after its last frame.
  const input=data.subarray(0,data.length-data.length%(3*channels));
  const filter="aformat=sample_fmts=fltp,highpass=f=200:p=1,aresample=44100:filter_size=64";
  const r=execFileSync(ff,["-v","error","-f","s24le","-ar",String(hz),"-ac",String(channels),
    "-i","-","-af",filter,"-ac","1","-f","f32le","-"],{input,maxBuffer:16*1024*1024});
  return new Float32Array(r.buffer,r.byteOffset,r.length/4);
}

function take(src,start,end,rise=.008,fall=.008) {
  const a=frame(start), b=frame(end);
  if(a<0 || b>src.length || b<=a) throw Error("Invalid interval");
  const x=src.slice(a,b);
  for(let i=0;i<x.length;i++){
    const t=Math.min(i/frame(rise),(x.length-1-i)/frame(fall),1);
    x[i]*=.5-.5*Math.cos(Math.PI*t);
  }
  return x;
}

// Retain the entire 880 ms first pass. On wrap, Godot skips the first 100 ms
// since that audio is already carried by the equal-power crossfade in the tail.
function pourLoop(src) {
  const x=src.slice(frame(.35),frame(1.23)), n=frame(.1);
  for(let i=0;i<n;i++){
    const angle=i/(n-1)*Math.PI/2, j=x.length-n+i;
    x[j]=x[j]*Math.cos(angle)+x[i]*Math.sin(angle);
  }
  return x;
}

function write(name,x) {
  let peak=0;
  for (const sample of x) peak=Math.max(peak,Math.abs(sample));
  if(!Number.isFinite(peak)||peak<=0) throw Error("Silent or invalid "+name);
  const n=x.length, gain=10**(-1.5/20)/peak;
  const wav=Buffer.alloc(44+n*2);
  wav.write("RIFF",0); wav.writeUInt32LE(36+n*2,4); wav.write("WAVEfmt ",8);
  wav.writeUInt32LE(16,16); wav.writeUInt16LE(1,20); wav.writeUInt16LE(1,22);
  wav.writeUInt32LE(rate,24); wav.writeUInt32LE(rate*2,28);
  wav.writeUInt16LE(2,32); wav.writeUInt16LE(16,34);
  wav.write("data",36); wav.writeUInt32LE(n*2,40);
  let energy=0;
  for(let i=0;i<n;i++){
    const v=Math.round(32768*gain*x[i]);
    if(Math.abs(v)>=32767) throw Error("Clipped "+name);
    wav.writeInt16LE(v,44+i*2);
    energy+=v*v;
  }
  fs.writeFileSync(path.join(root,"assets","audio",name+".wav"),wav);
  console.log(name,n,(n/rate).toFixed(4),"seconds, RMS",db(Math.sqrt(energy/n)/32768).toFixed(1));
}

const mix=loadPCM("ice_mix_01"), wall=loadPCM("ice_wall_01"), pour=loadPCM("pour_01");
write("ice_drop_water",take(mix,.12,.29,.004,.020));
const clinks=[.83,1.211,1.343,1.565,1.90];
for(let i=0;i<4;i++){
  const x=take(mix,clinks[i],clinks[i+1]);
  // The second strike sustains much longer relative to its peak.
  // Ease down its ring without flattening the transient.
  if(i===1) for(let j=0;j<x.length;j++){
    const t=Math.max(0,Math.min(1,(j-frame(.016))/frame(.030)));
    x[j]*=1-.55*t*t*(3-2*t);
  }
  write("ice_clink_ice_0"+(i+1),x);
}
const glass=[[2.106,2.333],[3.496,3.68],[6.244,6.43],[6.636,6.788]];
glass.forEach(([a,b],i)=>write("ice_clink_wall_0"+(i+1),take(wall,a,b)));
write("pour_liquid",pourLoop(pour));
write("vat_pour",take(pour,.35,.672,.035,.095));
