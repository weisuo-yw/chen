// node checks/cut_ice.cjs — re-cut only stevielematt's supplied CC0 recording.
// Seconds refer to the unmodified master. Keep the first strike and the decay.
const fs = require("node:fs");
const path = require("node:path");
const root = path.join(__dirname, "..");
const src = fs.readFileSync(path.join(root, "raw_foley", "ice_pack_01.wav"));
const dir = path.join(root, "assets", "audio");
const rate = 44100;

function chunk(name) {
  for (let p=12; p+8<=src.length;) {
    const len=src.readUInt32LE(p+4);
    if (src.toString("ascii",p,p+4)===name) return src.subarray(p+8,p+8+len);
    p+=8+len+(len&1); // BWF metadata and alignment padding
  }
  throw Error("Missing WAV chunk "+name);
}
const fmt=chunk("fmt "), raw=chunk("data");
if (fmt.readUInt16LE(0)!==1 || fmt.readUInt16LE(2)!==1 ||
    fmt.readUInt32LE(4)!==rate || fmt.readUInt16LE(14)!==24 || raw.length%3)
  throw Error("Expected the mono 44.1 kHz PCM24 master");
const samples=Float64Array.from({length:raw.length/3},(_,i)=>raw.readIntLE(i*3,3)/8388608);
const frames=seconds=>Math.round(seconds*rate);
const cuts=[
  ["ice_drop_empty_01",0,.60],
  ["ice_drop_empty_02",.60,1.9],
  ["ice_stir_01",1.9,2.885],
  ["ice_stir_02",2.885,4.0],
  ["pour_over_ice",6.60,10.90],
  ["ice_shake_01",8.70,9.25],
  ["ice_shake_02",9.25,9.845],
  ["ice_shake_03",9.845,11.00],
];

function extract(name,from,to) {
  const lo=frames(from), hi=frames(to);
  if (lo<0 || hi<=lo || hi>samples.length) throw Error("Bad range for "+name);
  // Single-pole 220 Hz high pass. No low pass, pitch shift or synthetic layer.
  const x=samples.slice(lo,hi), k=Math.tan(Math.PI*220/rate);
  let prev=0, state=0, peak=0;
  for (let i=0;i<x.length;i++) {
    state=((x[i]-prev)+(1-k)*state)/(1+k);
    prev=x[i];
    x[i]=state;
    peak=Math.max(peak,Math.abs(state));
  }
  // Retain quiet tails, transient headroom and all pauses within a take.
  const threshold=Math.max(10**(-61/20),peak*10**(-52/20));
  let a=0,b=x.length;
  while(a<b && Math.abs(x[a])<threshold) ++a;
  while(b>a && Math.abs(x[b-1])<threshold) --b;
  if (b-a<frames(.015)) throw Error("Silent selection for "+name);
  a=Math.max(0,a-frames(.012));
  b=Math.min(x.length,b+frames(.018));
  const n=b-a, ramp=frames(.008);
  const gain=Math.min(10**(20/20),10**(-3/20)/peak);
  const wav=Buffer.alloc(44+n*2);
  wav.write("RIFF",0); wav.writeUInt32LE(36+n*2,4); wav.write("WAVEfmt ",8);
  wav.writeUInt32LE(16,16); wav.writeUInt16LE(1,20); wav.writeUInt16LE(1,22);
  wav.writeUInt32LE(rate,24); wav.writeUInt32LE(rate*2,28);
  wav.writeUInt16LE(2,32); wav.writeUInt16LE(16,34);
  wav.write("data",36); wav.writeUInt32LE(n*2,40);
  for (let i=0;i<n;i++) {
    const fade=.5-.5*Math.cos(Math.PI*Math.min(i,n-1-i,ramp)/ramp);
    wav.writeInt16LE(Math.round(32767*gain*fade*x[a+i]),44+2*i);
  }
  fs.writeFileSync(path.join(dir,name+".wav"),wav);
  console.log(name,((lo+a)/rate).toFixed(4),((lo+b)/rate).toFixed(4),(n/rate).toFixed(4),n);
}
for(const row of cuts) extract(...row);
