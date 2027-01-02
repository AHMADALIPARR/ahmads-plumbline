#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" -eq 2 ] || exit 2
out=$(realpath "$1"); pueir=$(realpath "$2")
d=runtime/orchestrator/training/morphogenesis/ternary-agent/dynamics/coupling
v=verify/ternary-agent
hash(){ sha256sum "$1"|cut -d' ' -f1; }
cd "$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cand=$(sha256sum "$d/coupling.c" "$d/plan.pl" "$out/plan.txt" | awk '{print $1}'|sha256sum|cut -d' ' -f1)
ref=$(sha256sum "$v/CouplingReference.hs" "$d/plan.pl" "$out/plan.txt"|awk '{print $1}'|sha256sum|cut -d' ' -f1)
records(){
 awk -v l="$2" -v backend="$3" -v digest="$4" 'BEGIN{OFS="\t"}
 NF!=14{exit 1}
 $2==l{v=$1;for(i=2;i<=14;i++)v=v "," $i;n=split(v,a,",");key=$1 "_" $2 "_" $3 "_" $4;
 print "SYMBOLIC_TRANSFER",n,"INT","TERNARY_COUPLING_STEP","I_" key,v,"EXACT","0","TC_" key,backend,digest}' "$1"
}
for l in 0 1 2;do
 r="$out/admission-$l";mkdir "$r"
 printf 'TC_C99\t%s\nTC_HASKELL\t%s\nTC_NEGATIVE\t%s\n' "$cand" "$ref" "$cand" > "$r/sources.tsv"
 records "$out/c.tsv" "$l" TC_C99 "$cand" > "$r/candidates.tsv"
 records "$out/haskell.tsv" "$l" TC_HASKELL "$ref" > "$r/reference.tsv"
 test "$(wc -l < "$r/reference.tsv")" -eq 5552
 awk -F '\t' -v OFS='\t' -v l="$l" 'NR==1{$5="I_NEG_"l;$9="TC_NEG_"l;print}' "$r/reference.tsv" > "$r/negative-reference.tsv"
 cat "$r/negative-reference.tsv" >> "$r/reference.tsv"
 awk -F '\t' -v OFS='\t' -v digest="$cand" '{sub(/^1,/,"2,",$6);$10="TC_NEGATIVE";$11=digest;print}' "$r/negative-reference.tsv" >> "$r/candidates.tsv"
 printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$r/sources.tsv")" "$(hash "$r/reference.tsv")" > "$r/policy.tsv"
 "$pueir" --tensor-admit "$r/policy.tsv" "$(hash "$r/policy.tsv")" "$r/sources.tsv" "$r/reference.tsv" "$r/candidates.tsv" "$r/admitted" > "$r/admit.log"
 "$pueir" --tensor-check "$r/policy.tsv" "$(hash "$r/policy.tsv")" "$r/sources.tsv" "$r/reference.tsv" "$r/admitted/positive.bin" "$r/admitted/counterexamples.bin" > "$r/readback.tsv"
 grep -Fx "$(printf 'STREAM_1_VERIFIED\t5552')" "$r/readback.tsv"
 grep -Fx "$(printf 'STREAM_2_VERIFIED\t1')" "$r/readback.tsv"
 grep -Fx "$(printf 'POSITIVE\t5552')" "$r/admitted/admission.tsv"
 grep -Fx "$(printf 'COUNTEREXAMPLES\t1')" "$r/admitted/admission.tsv"
 for key in DUPLICATE MALFORMED UNAUTHORIZED UNQUALIFIED;do grep -Fx "$(printf '%s\t0' "$key")" "$r/admitted/admission.tsv";done
done
