// Rebuild with Node and FFmpeg (set FFMPEG if it isn't on PATH).
// Rebuild the four sloshes only. Use --fizz separately for the soda assets.
const fs = require("node:fs");
const path = require("node:path");
const {execFileSync} = require("node:child_process");
const root = path.resolve(__dirname, "..");
const hz = 44100;
const frame = s => Math.round(s*hz);
const db = x => 20*Math.log10(x);
function decode(file, filters) {
  const b = execFileSync(process.env.FFMPEG || "ffmpeg", [
    "-v","error","-i",path.join(root,"raw_foley",file),"-af",
    "aformat=sample_fmts=fltp,pan=mono|c0=0.5*c0+0.5*c1,"+filters,
    "-ar",String(hz),"-f","f32le","-"
  ],{maxBuffer:24*1024*1024});
  return new Float32Array(b.buffer,b.byteOffset,b.length/4);
}
function peak(x) {
  let p=0;
  for(const a of x) p=Math.max(p,Math.abs(a));
  return p;
}
function take(src,start,end,attack=.008,release=.008) {
  if (start<0 || end<=start || end*hz>src.length) throw Error("Invalid take");
  const x=src.slice(frame(start),frame(end));
  for(let i=0;i<x.length;i++) {
    const t=Math.min(i/frame(attack),(x.length-1-i)/frame(release),1);
    x[i]*=.5-.5*Math.cos(Math.PI*t);
  }
  return x;
}
// A seam for stop/start pours that overlap the release. The player itself
// runs only from the first real soda impact to the end of the timed tail.
function joinEnds(src,start,end,seconds) {
  const a=frame(start), b=frame(end), n=frame(seconds);
  const x=src.slice(a+n,b);
  for(let i=0;i<n;i++) {
    const w=i/(n-1)*Math.PI/2;
    x[x.length-n+i]=src[b-n+i]*Math.cos(w)+src[a+i]*Math.sin(w);
  }
  return x;
}
function save(name,x,adjustDb) {
  const orig=peak(x);
  if(!orig || !Number.isFinite(orig)) throw Error("Invalid source "+name);
  const gain=10**(adjustDb/20), n=x.length;
  const w=Buffer.alloc(44+n*2);
  w.write("RIFF",0); w.writeUInt32LE(36+n*2,4); w.write("WAVEfmt ",8);
  w.writeUInt32LE(16,16); w.writeUInt16LE(1,20); w.writeUInt16LE(1,22);
  w.writeUInt32LE(hz,24); w.writeUInt32LE(hz*2,28);
  w.writeUInt16LE(2,32); w.writeUInt16LE(16,34);
  w.write("data",36); w.writeUInt32LE(n*2,40);
  let power=0, top=0;
  for(let i=0;i<n;i++) {
    const s=Math.round(x[i]*gain*32768);
    if(Math.abs(s)>=32767) throw Error("Clipped "+name);
    w.writeInt16LE(s,44+2*i);
    top=Math.max(top,Math.abs(s)); power+=s*s;
  }
  fs.writeFileSync(path.join(root,"assets","audio",name+".wav"),w);
  console.log(name,(n/hz).toFixed(4)+"s","peak before gain",db(orig).toFixed(2),
    "gain",db(gain).toFixed(2),"dB, peak",db(top/32768).toFixed(3),"RMS",db(Math.sqrt(power/n)/32768).toFixed(2));
}

// EBU R128 after the fades. Preserve each take's dynamics with one constant gain.
function integratedLufs(x) {
  const meter=require("node:child_process").spawnSync(process.env.FFMPEG||"ffmpeg",[
    "-nostats","-hide_banner","-f","f32le","-ac","1","-ar",String(hz),"-i","-",
    "-af","ebur128","-f","null","-"
  ],{input:Buffer.from(x.buffer,x.byteOffset,x.byteLength),encoding:"utf8"});
  if (meter.error) throw meter.error;
  const log=meter.stderr;
  const level=Number(log.split("Summary:").pop().match(/I:\s+(-?[\d.]+) LUFS/)?.[1]);
  if (meter.status || !Number.isFinite(level) || level<=-70) throw Error(log.slice(-600));
  return level;
}

function bakeSloshes() {
  const master=decode("slosh_raw.wav","highpass=f=220:p=1");
  const cuts=[
    ["slosh_01",34.20,35.10],
    ["slosh_02",55.50,56.30],
    ["slosh_03",45.50,46.50],
    ["slosh_04",73.89,74.60]
  ];
  const target=-32;
  const takes=cuts.map(([name,from,to])=>{
    const x=take(master,from,to,.060,.140);
    const adjustment=target-integratedLufs(x);
    if (db(peak(x))+adjustment>-1.5) throw Error("Not enough peak headroom: "+name);
    return [name,x,adjustment];
  });
  for (const params of takes) save(...params);
}

function bakeFizz() {
  const fizz=decode("sparkling_fizz_01.wav","highpass=f=290:p=1,treble=f=7600:g=-3");
  const writePeak=(name,x,target)=>save(name,x,target-db(peak(x)));
  writePeak("sparkling_fizz_01",joinEnds(fizz,7.08,11.48,.16),-8);
  writePeak("sparkling_swirl_01",take(fizz,20.91,21.29,.046,.17),-9);
  writePeak("sparkling_swirl_02",take(fizz,28.42,28.76,.055,.14),-9);
}
if (process.argv.includes("--fizz")) bakeFizz();
else bakeSloshes();
