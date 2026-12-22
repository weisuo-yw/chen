// node checks/cut_drops.cjs — rebuild just the two user-supplied takes.
const fs = require("node:fs");
const path = require("node:path");
const root = path.join(__dirname, "..");
const rate = 44100;
const frames = seconds => Math.round(seconds * rate);

function chunk(src, name) {
  for (let p=12; p+8<=src.length;) {
    const size=src.readUInt32LE(p+4);
    if (src.toString("ascii",p,p+4)===name) return src.subarray(p+8,p+8+size);
    p+=8+size+(size&1);
  }
  throw Error("Missing WAV chunk "+name);
}

function readTake(name) {
  const src=fs.readFileSync(path.join(root,"raw_foley",name+".wav.wav"));
  const fmt=chunk(src,"fmt "), pcm=chunk(src,"data");
  const tag=fmt.readUInt16LE(0), hz=fmt.readUInt32LE(4), bytes=fmt.readUInt16LE(14)/8;
  const format=tag===0xfffe ? fmt.readUInt16LE(24) : tag;
  if(format!==1 || fmt.readUInt16LE(2)!==2 || ![2,3].includes(bytes) ||
     ![44100,48000].includes(hz) || pcm.length%(bytes*2)) throw Error("Unexpected master: "+name);
  const x=Float64Array.from({length:pcm.length/(bytes*2)},(_,i)=>{
    const p=2*i*bytes;
    return (pcm.readIntLE(p,bytes)+pcm.readIntLE(p+bytes,bytes))/2**(8*bytes);
  });
  // The last frame of drop_01 repeats its first frame after a quiet tail.
  const end=name==="drop_01" && Math.abs(x.at(-1)-x[0])<.0001 && Math.abs(x.at(-2))<.0001
    ? x.subarray(0,x.length-1) : x;
  return hz===rate ? end : resample(end,hz);
}

// Windowed sinc, for the 48 kHz bubble only. Band-limit at the output Nyquist.
function resample(x,hz) {
  const scale=rate/hz, radius=48;
  return Float64Array.from({length:Math.round(x.length*scale)},(_,i)=>{
    const t=i/scale;
    let sum=0,weight=0;
    for(let j=Math.max(0,Math.ceil(t-radius));j<=Math.min(x.length-1,t+radius);j++) {
      const d=Math.PI*(j-t), u=d*scale;
      const w=(u===0?1:Math.sin(u)/u)*(.42+.5*Math.cos(d/radius)+.08*Math.cos(2*d/radius));
      sum+=w*x[j]; weight+=w;
    }
    return sum/weight;
  });
}

function exportTake(name) {
  const x=readTake(name), k=Math.tan(Math.PI*220/rate);
  let prev=0, state=0, peak=0;
  for(let i=0;i<x.length;i++) {
    state=(x[i]-prev+(1-k)*state)/(1+k);
    prev=x[i];
    x[i]=state;
    peak=Math.max(peak,Math.abs(state));
  }
  const threshold=Math.max(10**(-61/20),peak*10**(-52/20));
  let a=0,b=x.length;
  while(a<b && Math.abs(x[a])<threshold) ++a;
  while(b>a && Math.abs(x[b-1])<threshold) --b;
  if(b-a<frames(.015)) throw Error("Silent take: "+name);
  a=Math.max(0,a-frames(.012));
  b=Math.min(x.length,b+frames(.018));
  const n=b-a, attack=frames(.005), release=frames(.008);
  peak=0;
  for(let i=0;i<n;i++) {
    x[a+i]*=.5-.5*Math.cos(Math.PI*Math.min(i/attack,(n-1-i)/release,1));
    peak=Math.max(peak,Math.abs(x[a+i]));
  }
  const gain=Math.min(10,10**(-3/20)/peak);
  const wav=Buffer.alloc(44+n*2);
  wav.write("RIFF",0); wav.writeUInt32LE(36+n*2,4); wav.write("WAVEfmt ",8);
  wav.writeUInt32LE(16,16); wav.writeUInt16LE(1,20); wav.writeUInt16LE(1,22);
  wav.writeUInt32LE(rate,24); wav.writeUInt32LE(rate*2,28);
  wav.writeUInt16LE(2,32); wav.writeUInt16LE(16,34);
  wav.write("data",36); wav.writeUInt32LE(n*2,40);
  for(let i=0;i<n;i++) wav.writeInt16LE(Math.round(32767*gain*x[a+i]),44+2*i);
  fs.writeFileSync(path.join(root,"assets","audio",name+".wav"),wav);
  console.log(name,n,"frames",(n/rate).toFixed(5),"s");
}
exportTake("drop_01");
exportTake("vat_bubble_01");
