#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Only the runner reads the T1 rule/context join. Learners get opaque handles.
set -eu
out=$1; map=$2
sort -k2,2 "$map" > "$out/context-order.tsv"
awk -F '\t' -v out="$out" '
function seed(w,kind,   i,s){s="";for(i=0;i<w;i++)s=s (kind==0?(i==int(w/2)?1:0):((i*i+3*i+7)%11<5?1:0));return s}
function bits5(k,  i,s){s="";for(i=0;i<5;i++){s=(k%2) s;k=int(k/2)}return s}
{idx[NR-1]=$2;ctx[$1]=$2}
END{
 if(NR!=256)exit 1
 widths[1]=23;widths[2]=64;widths[3]=127
 for(i=0;i<256;i++)for(w=1;w<=3;w++)for(k=0;k<2;k++)
  printf "long-%03d-%d-%d\t%s\t32\t%s\n",i,widths[w],k,seed(widths[w],k),idx[i] > out "/long.tsv"
 nr=split("22 30 45 54 90 105 110 150",stress," ")
 for(i=1;i<=nr;i++)for(k=0;k<2;k++)printf "stress-%d-%d\t%s\t128\t%s\n",i,k,seed(257,k),ctx[stress[i]] > out "/stress.tsv"
 for(i=0;i<256;i++)for(j=0;j<256;j++){
  id=sprintf("pair-%05d",i*256+j)
  printf "%s\t%s\t2\t%s,%s\n",id,seed(23,1),idx[i],idx[j] > out "/pairs.tsv"
  printf "%s\t%s\t%s\n",id,idx[i],idx[j] > out "/pair-map.tsv"
 }
 nr=split("0 15 30 60 90 110 150 204 240 255",selected," ")
 for(i=1;i<=nr;i++)for(j=1;j<=nr;j++)for(k=0;k<32;k++){
  id=sprintf("local-%02d-%02d-%02d",i,j,k)
  printf "%s\t%s\t2\t%s,%s\n",id,bits5(k),ctx[selected[i]],ctx[selected[j]] > out "/local.tsv"
  printf "%s\t%s\t%s\t%s\n",id,ctx[selected[i]],ctx[selected[j]],bits5(k) > out "/local-map.tsv"
 }
 cw[1]=37;cw[2]=73;cw[3]=129
 for(direction=0;direction<3;direction++){
  sched="";for(i=0;i<8;i++){j=(direction==0?i:(direction==1?7-i:(i+3)%8));sched=sched (i?",":"") ctx[stress[j+1]]}
  for(w=1;w<=3;w++)for(k=0;k<2;k++)printf "cycle-%d-%d-%d\t%s\t64\t%s\n",direction,cw[w],k,seed(cw[w],k),sched > out "/cycles.tsv"
 }
}' "$out/context-order.tsv"
