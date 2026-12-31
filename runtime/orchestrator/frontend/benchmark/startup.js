"use strict";
// Linux fresh native CLI process to first prompt; warm cache and clean sessions.
const fs=require('node:fs'), path=require('node:path'), {spawn}=require('node:child_process'), assert=require('node:assert/strict');
const [host,prepared,output]=process.argv.slice(2);
const pulse=(i)=>new Promise((resolve,reject)=>{
    const start=process.hrtime.bigint(), child=spawn(process.execPath,[host,'cli',prepared,path.join(output,'startup-'+i)],{stdio:['pipe','pipe','pipe']});
    let stdout='', stderr='', elapsed;
    const timer=setTimeout(()=>{child.kill();reject(Error('startup timeout'));},180000);
    child.stdout.on('data',part=>{stdout+=part.toString(); if(elapsed===undefined&&stdout.includes('λ> ')){elapsed=process.hrtime.bigint()-start;child.stdin.end('quit\n');}});
    child.stderr.on('data',part=>stderr+=part.toString());
    child.on('error',reject);
    child.on('exit',code=>{clearTimeout(timer);if(code!==0||elapsed===undefined||stderr.length) reject(Error('startup failed: '+code+': '+stderr));else resolve(String(elapsed));});
});
(async()=>{await pulse(0);for(let i=1;i<=10;i++){const ns=await pulse(i);assert(BigInt(ns)>0n);console.log(['cli_process_first_prompt',i,ns,1,'','warm_page_cache'].join('\t'));}})().catch(e=>{console.error(e);process.exitCode=1;});
