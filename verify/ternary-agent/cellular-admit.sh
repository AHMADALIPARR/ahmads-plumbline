#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" -eq 2 ] || exit 2
out=$(realpath "$1");pueir=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd);cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent
hash(){ sha256sum "$1"|cut -d' ' -f1; }
cand=$(sha256sum "$d/grammar/life.c" "$d/cellular/canonicalization/cellular.c" "$out/programs.c.tsv"|awk '{print $1}'|sha256sum|cut -d' ' -f1)
ref=$(sha256sum "$d/cellular/reversible/reference.f90" "$d/cellular/curriculum/original/reference.pl"|awk '{print $1}'|sha256sum|cut -d' ' -f1)
r="$out/admission";mkdir "$r"
printf 'CELLULAR_C99\t%s\nCELLULAR_FORTRAN\t%s\nCELLULAR_NEGATIVE\t%s\n' "$cand" "$ref" "$cand" > "$r/sources.tsv"
records(){
 awk -F '\t' -v OFS='\t' -v backend="$3" -v digest="$4" '
 function emit(key,n,v,op){print "SYMBOLIC_TRANSFER",n,"INT",op,"I_"key,v,"EXACT","0",key,backend,digest}
 function vector(s,  v,i,x){v="";for(i=1;i<=length(s);i++){x=substr(s,i,1);if(x=="x")x=-1;v=v (i==1?"":",") x}return v}
 FILENAME==ARGV[1]{
   if(NF!=3||($1!="B"&&$1!="T")||length($3)!=($1=="B"?8:64)||$3!~/^[012x]+$/)exit 1
   emit($1 "_" $2,length($3),vector($3),"CELLULAR_TABLE");next
 }
 {if(NF!=5||length($4)!=3||length($5)!=3||$4!~/^[012]+$/||$5!~/^[012]+$/)exit 1
  emit("P_" $1 "_" $2 "_" $3,6,vector($4 $5),"CELLULAR_PAIRED")}
 ' "$1" "$2"
}
records "$out/outputs.c.tsv" "$out/paired.c.tsv" CELLULAR_C99 "$cand" > "$r/candidates.tsv"
records "$out/outputs.f.tsv" "$out/paired.f.tsv" CELLULAR_FORTRAN "$ref" > "$r/reference.tsv"
test "$(wc -l < "$r/reference.tsv")" -eq 5359
awk -F '\t' -v OFS='\t' 'NR==1{$5="I_NEG_TABLE";$9="NEG_TABLE";print} NR==257{$5="I_NEG_ENCODING";$9="NEG_ENCODING";print} NR==2444{$5="I_NEG_PAIRED";$9="NEG_PAIRED";print}' "$r/reference.tsv" > "$r/negative-reference.tsv"
cat "$r/negative-reference.tsv" >> "$r/reference.tsv"
awk -F '\t' -v OFS='\t' -v digest="$cand" '{split($6,a,",");if($9=="NEG_ENCODING"){if(!sub(/-1,/,"0,",$6))exit 1}else{sub(/^-?[0-9]+,/,a[1]+1 ",",$6)};$10="CELLULAR_NEGATIVE";$11=digest;print}' "$r/negative-reference.tsv" >> "$r/candidates.tsv"
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$r/sources.tsv")" "$(hash "$r/reference.tsv")" > "$r/policy.tsv"
"$pueir" --tensor-admit "$r/policy.tsv" "$(hash "$r/policy.tsv")" "$r/sources.tsv" "$r/reference.tsv" "$r/candidates.tsv" "$r/admitted" > "$r/admit.log"
"$pueir" --tensor-check "$r/policy.tsv" "$(hash "$r/policy.tsv")" "$r/sources.tsv" "$r/reference.tsv" "$r/admitted/positive.bin" "$r/admitted/counterexamples.bin" > "$r/readback.tsv"
grep -Fx "$(printf 'STREAM_1_VERIFIED\t5359')" "$r/readback.tsv"
grep -Fx "$(printf 'STREAM_2_VERIFIED\t3')" "$r/readback.tsv"
for k in DUPLICATE MALFORMED UNAUTHORIZED UNQUALIFIED;do grep -Fx "$(printf '%s\t0' "$k")" "$r/admitted/admission.tsv";done
