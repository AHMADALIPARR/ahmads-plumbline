"use strict";
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
const fs=require("node:fs");
const header="metric\tsamples\tmedian_ms_per_operation\tp95_ms_per_operation\tops_per_second_at_median\tmax_peak_rss_kib\taux\n";
function summarize(rows){
 const summaries=[];
 const quantile=(a,p)=>a[Math.max(0,Math.ceil(p*a.length)-1)];
 for(const metric of [...new Set(rows.map(x=>x[0]))]){
  const group=rows.filter(x=>x[0]===metric), times=group.map(x=>Number(x[2])/x[3]/1e6).sort((a,b)=>a-b);
  const median=times.length%2?times[Math.floor(times.length/2)]:(times[times.length/2-1]+times[times.length/2])/2,
    p95=quantile(times,.95),rss=Math.max(0,...group.map(x=>Number(x[4])||0));
  summaries.push([metric,group.length,median.toFixed(6),p95.toFixed(6),median>0?(1000/median).toFixed(3):"NA",rss||"NA",group[0][5]||"-"]);
 }
 return header+summaries.map(x=>x.join("\t")).join("\n")+"\n";
}
if(require.main===module){
 const [file]=process.argv.slice(2);
 if(!file)throw Error("usage: summarize.js SAMPLES_TSV");
 process.stdout.write(summarize(fs.readFileSync(file,"utf8").trimEnd().split("\n").slice(1).map(line=>line.split("\t"))));
}
module.exports=summarize;
