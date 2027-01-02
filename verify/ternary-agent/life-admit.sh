#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" -eq 2 ] || exit 2
out=$(realpath "$1");pueir=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd);cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent
hash(){ sha256sum "$1"|cut -d' ' -f1;}
cand=$(sha256sum "$d/grammar/life.c" "$d/dynamics/bifurcation/original/agent.c" "$d/cellular/conway/plan.pl" "$out/plan.txt" "$out/grammar.sexp"|awk '{print $1}'|sha256sum|cut -d' ' -f1)
ref=$(sha256sum "$d/grammar/LifeGrammar.hs" verify/refinement/Liquid/GameOfLifeBinder.hs "$out/plan.txt" "$out/grammar.sexp"|awk '{print $1}'|sha256sum|cut -d' ' -f1)
records(){
 awk -v kind="$2" -v backend="$3" -v digest="$4" 'BEGIN{OFS="\t"}
 function emit(key,v,n){print "SYMBOLIC_TRANSFER",n,"INT","TERNARY_LIFE","I_"key,v,"EXACT","0",key,backend,digest}
 kind=="truth"{if(NF!=4)exit 1;v=$1;for(i=2;i<=NF;i++)v=v "," $i;emit("T_" NR,v,NF);next}
 kind=="local"{if(NF!=7)exit 1;v=$1;for(i=2;i<=NF;i++)v=v "," $i;emit("L_" $1,v,NF);next}
 kind=="trajectory"{if(NF!=5||length($5)!=$3*$3)exit 1;if($4==0)next;for(r=0;r<$3;r++){v=$1 "," $2 "," $3 "," $4 "," r;for(k=1;k<=$3;k++)v=v "," (substr($5,r*$3+k,1)=="+"?1:-1);emit("TR_" $1 "_" $4 "_" r,v,5+$3)}}' "$1"
}
for kind in truth local trajectory;do
 case "$kind" in truth)n=27;;local)n=512;;trajectory)n=4530;;esac
 r="$out/admission-$kind";mkdir "$r"
 printf 'LIFE_C99\t%s\nLIFE_HASKELL\t%s\nLIFE_NEGATIVE\t%s\n' "$cand" "$ref" "$cand" > "$r/sources.tsv"
 records "$out/$kind.c" "$kind" LIFE_C99 "$cand" > "$r/candidates.tsv"
 records "$out/$kind.h" "$kind" LIFE_HASKELL "$ref" > "$r/reference.tsv"
 test "$(wc -l < "$r/reference.tsv")" -eq "$n"
 awk -F '\t' -v OFS='\t' -v k="$kind" 'NR==1{$5="I_NEG_"k;$9="NEG_"k;print}' "$r/reference.tsv" > "$r/negative-reference.tsv"
 cat "$r/negative-reference.tsv" >> "$r/reference.tsv"
 awk -F '\t' -v OFS='\t' -v digest="$cand" '{split($6,a,",");sub(/^-?[0-9]+,/,a[1]+1 ",",$6);$10="LIFE_NEGATIVE";$11=digest;print}' "$r/negative-reference.tsv" >> "$r/candidates.tsv"
 printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$r/sources.tsv")" "$(hash "$r/reference.tsv")" > "$r/policy.tsv"
 "$pueir" --tensor-admit "$r/policy.tsv" "$(hash "$r/policy.tsv")" "$r/sources.tsv" "$r/reference.tsv" "$r/candidates.tsv" "$r/admitted" > "$r/admit.log"
 "$pueir" --tensor-check "$r/policy.tsv" "$(hash "$r/policy.tsv")" "$r/sources.tsv" "$r/reference.tsv" "$r/admitted/positive.bin" "$r/admitted/counterexamples.bin" > "$r/readback.tsv"
 grep -Fx "$(printf 'STREAM_1_VERIFIED\t%s' "$n")" "$r/readback.tsv"
 grep -Fx "$(printf 'STREAM_2_VERIFIED\t1')" "$r/readback.tsv"
 for k in DUPLICATE MALFORMED UNAUTHORIZED UNQUALIFIED;do grep -Fx "$(printf '%s\t0' "$k")" "$r/admitted/admission.tsv";done
done
