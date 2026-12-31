"use strict";
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Native benchmark driver. No numerical reference implementation here.
const fs=require("node:fs"), path=require("node:path"), cp=require("node:child_process"), crypto=require("node:crypto"), assert=require("node:assert/strict");
const root=path.resolve(__dirname,"../../../.."), frontend=path.dirname(__dirname);
const [preparedArg,archiveArg,tierArg,outArg]=process.argv.slice(2);
if(!outArg)throw Error("usage: run.js PREPARED NATIVE_CHECKPOINT TIER4 NEW_OUT");
const prepared=path.resolve(preparedArg), archive=path.resolve(archiveArg), tier=path.resolve(tierArg), out=path.resolve(outArg);
const sbcl=process.env.SBCL||"sbcl",gst=process.env.GST||"gst";
const read=p=>fs.readFileSync(p,"utf8");
const write=(p,s)=>fs.writeFileSync(p,s,{flag:"wx",mode:0o600});
const sha=p=>crypto.createHash("sha256").update(fs.readFileSync(p)).digest("hex");
const rows=[];
const now=()=>process.hrtime.bigint();
const measure=path.join(out,"measure");
let serial=0;
function row(metric,duration,ops=1,rss="",aux=""){rows.push([metric,rows.filter(r=>r[0]===metric).length+1,String(duration),ops,rss,aux]);}
function invoke(exe,args,cwd=root,env={}){
 const r=cp.spawnSync(exe,args,{cwd,env:{...process.env,...env},encoding:"utf8",stdio:["ignore","pipe","pipe"],timeout:180000,maxBuffer:8*1024*1024});
 if(r.error||r.status!==0)throw Error(exe+" exit="+r.status+" "+String(r.error||r.stderr||r.stdout).slice(-2000));
 return r.stdout;
}
function timed(metric,exe,args,ops=1,cwd=root,env={}){
 const file=path.join(out,"measure-"+(++serial)+".tsv"), result=invoke(measure,[file,exe,...args],cwd,env);
 const [ns,rss]=read(file).trim().split("\t");row(metric,ns,ops,rss);return result;
}
const world=path.join(prepared,"world"),plasma=path.join(prepared,"plasma");
const image=path.join(world,"smalltalk/symbolic-user.im");
const imagePin=read(path.join(world,"smalltalk/symbolic-user.expected.sha256")).trim();
assert.equal(sha(image),imagePin);
assert.equal(sha(path.join(world,"world.core")),read(path.join(world,"world.expected.sha256")).trim());
async function main(){
 const server=cp.spawn(process.execPath,[path.join(frontend,"host.js"),"serve",prepared,path.join(out,"session")],{cwd:root,env:process.env,stdio:["ignore","pipe","inherit"]});
 try{
  const url=await new Promise((resolve,reject)=>{let acc="";const timer=setTimeout(()=>reject(Error("host startup timeout")),180000);
   server.stdout.on("data",chunk=>{acc+=chunk;const m=acc.match(/http:\/\/127\.0\.0\.1:\d+/);if(m){clearTimeout(timer);resolve(m[0]);}});
   server.once("exit",code=>{clearTimeout(timer);reject(Error("host exited "+code));});
  });
  async function request(command,args,metric){
   const start=now(),response=await fetch(url+"/invoke",{method:"POST",headers:{"Content-Type":"application/json","X-Plumbline-Command":"1","Origin":url},body:JSON.stringify({command,args})});
   const data=await response.json(), elapsed=now()-start;assert.equal(response.status,200,data.error);if(metric)row(metric,elapsed);
   return data.result;
  }
  assert.equal(await request("lisp_eval",{expr:"(user ask LIVING SOCRATES)"}),"entailed");
  for(let i=0;i<20;i++)assert.equal(await request("lisp_eval",{expr:"(user ask LIVING SOCRATES)"},"cli_qa5_http"),"entailed");
  assert((await request("lisp_eval",{expr:"(agent status)"})).startsWith("VORTEX_STATUS"));
  for(let i=0;i<10;i++)assert((await request("lisp_eval",{expr:"(agent status)"},"cli_vortex_http")).includes("outstanding=0"));
  assert.equal(await request("lisp_eval",{expr:"(define x 3/4)"}),"ok");
  for(let i=0;i<10;i++)assert.equal(await request("lisp_eval",{expr:"(eval (mul x 4))"},"cli_symbolic_http"),"value 3");
  assert((await request("lisp_eval",{expr:"(orchestrator replay)"})).includes("ATS_LEASES=2/2 COMMITTED"));
  for(let i=1;i<=7;i++){
   assert((await request("lisp_checkpoint",undefined,"checkpoint_bundle")).includes("status=UNSEALED"));
   const dir=path.join(out,"session","checkpoint-"+i),manifest=JSON.parse(read(path.join(dir,"manifest.json")));
   let bytes=0;for(const item of manifest.components){const p=path.join(dir,item.name);assert.equal(sha(p),item.sha256);assert.equal(fs.statSync(p).size,item.bytes);bytes+=item.bytes;}
   rows[rows.length-1][5]=bytes;
  }
 }finally{server.kill();}
 // One fresh process per batch, warm OS page cache; all expected QA5 answers checked.
 const corpus=[["(user ask LIVING SOCRATES)","entailed"],["(user ask MORTAL PLATO)","entailed"],["(user ask LIVING ARISTOTLE)","unanswered"]];
 const batch=Array.from({length:40},()=>corpus).flat(),query=path.join(out,"qa5.sexp");
 write(query,batch.map(x=>x[0]).join("\n")+"\n");
 const expected=batch.map(x=>x.join("\t")).join("\n")+"\n";
 for(let i=0;i<7;i++)assert.equal(timed("qa5_batch",sbcl,["--noinform","--core",path.join(world,"world.core"),path.join(world,"math"),query],batch.length),expected);
 // Native signed cellular generation + independent reference comparison and log verification.
 for(let i=0;i<7;i++){
  const r=timed("cellular_process",path.join(out,"cellular"),[path.join(plasma,"generation-cases.tsv")],6144).trim().split("\t");
  assert.equal(r[1],"6");assert.equal(r[2],"6144");assert.equal(r[5],"32");
  row("cellular_signed",r[0],Number(r[2]),rows[rows.length-1][4],r[3]+"/"+r[4]);
 }
 // Replay actual authenticated registry evidence in isolated fresh registries.
 const registry=JSON.parse(read(path.join(archive,"manifest.json"))).registry;
 assert(/^[a-f0-9]{64}$/.test(registry));
 const objects=path.join(archive,"authority-registry/objects");
 const caps=read(path.join(archive,"authority-status.tsv")).trim().split("\n").filter(x=>x.startsWith("CAP\t")).map(x=>x.split("\t"));
 assert.equal(caps.length,2);
 const empty=crypto.createHash("sha256").update("").digest("hex");
 for(let i=0;i<10;i++){
  const dir=path.join(out,"lease-"+i);fs.mkdirSync(dir,{mode:0o700});
  const auth=path.join(plasma,"authority"),journal=path.join(plasma,"journal"),prefix=[journal,dir,registry];
  invoke(auth,[...prefix,"init","0","1",empty,empty,"-","-","-"]);
  for(const cap of caps){
   const [_,serial,epoch,state,digest,aux]=cap;assert.equal(state,"Committed");
   const payload=path.join(objects,digest),wire=path.join(objects,aux);assert.equal(sha(payload),digest);assert.equal(sha(wire),aux);
   timed("ats_issue",auth,[...prefix,"issue",serial,epoch,digest,aux,payload,wire,wire]);
  }
  for(const cap of caps){
   const [_,serial,epoch,state,digest,aux]=cap,payload=path.join(objects,digest),wire=path.join(objects,aux);
   timed("ats_commit",auth,[...prefix,"commit",serial,epoch,digest,aux,payload,wire,wire]);
  }
  assert(invoke(journal,["status",path.join(dir,registry,"journal"),registry]).startsWith("STATE\t1\t2\t0\t2\t0\n"));
 }
 for(let i=0;i<10;i++){
  assert.equal(sha(image),imagePin);
  assert(timed("vortex_fresh_process",gst,["-I",image,"-f",path.join(frontend,"vortex-status.st")],1,path.dirname(image),{LANG:"C.utf8",LC_ALL:"C.utf8"}).includes("VORTEX_STATUS"));
 }
 const memory=invoke(sbcl,["--script",path.join(__dirname,"memory.lisp"),path.join(tier,"relocated/sha256.so")]);
 for(const line of memory.trim().split("\n")){const [metric,ns]=line.split("\t");assert(["tier4_ingest","tier4_recall_top10"].includes(metric));assert(/^\d+$/.test(ns));row(metric,ns);}
 assert.equal(rows.filter(x=>x[0]==="tier4_ingest").length,1000);
 assert.equal(rows.filter(x=>x[0]==="tier4_recall_top10").length,200);
 const header="metric\tsample\telapsed_ns\toperations\tpeak_rss_kib\taux\n";
 write(path.join(out,"samples.tsv"),header+rows.map(x=>x.join("\t")).join("\n")+"\n");
 const summary=require("./summarize.js")(rows);
 write(path.join(out,"summary.tsv"),summary);
 process.stdout.write(summary);
}
main().catch(e=>{console.error(e);process.exitCode=1;});
