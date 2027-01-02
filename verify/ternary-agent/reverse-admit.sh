#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" -eq 2 ] || exit 2
out=$(realpath "$1");pueir=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd);cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent
r=$d/learning/reverse;v=verify/ternary-agent
hash(){ sha256sum "$1"|cut -d' ' -f1; }
cand=$(sha256sum "$r/reverse.c" "$d/grammar/life.c" "$d/grammar/LifeGrammar.hs" "$out/candidates.tsv" "$out/programs.txt"|awk '{print $1}'|sha256sum|cut -d' ' -f1)
ref=$(sha256sum "$r/Reverse.hs" "$v/reverse-semantics/ReverseSemantics.v" "$out/candidates.tsv" "$out/Selected.v"|awk '{print $1}'|sha256sum|cut -d' ' -f1)
records(){
 awk -v kind="$2" -v field="$3" -v backend="$4" -v digest="$5" 'BEGIN{OFS="\t"}
 function emit(key,v,n,op){print "SYMBOLIC_TRANSFER",n,"INT",op,"I_"key,v,"EXACT","0",key,backend,digest}
 kind=="eval"{if(NF!=4)exit 1;emit("REPAIR_" $1,$field,8,"TERNARY_REPAIR_CERT");next}
 NF!=5{exit 1}
 {v=$1;for(i=2;i<=NF;i++)v=v "," $i;emit(toupper(kind) "_" NR,v,NF,"TERNARY_REVERSE_RELATION")}' "$1"
}
for kind in preimage composition eval;do
 shard="$out/admission-$kind";mkdir "$shard"
 printf 'REVERSE_C99\t%s\nREVERSE_HASKELL\t%s\n' "$cand" "$ref" > "$shard/sources.tsv"
 records "$out/$kind.c" "$kind" 4 REVERSE_C99 "$cand" > "$shard/candidates.tsv"
 if [ "$kind" = eval ];then expected="$out/eval.h";positive=18;negative=3246
 elif [ "$kind" = preimage ];then expected="$out/preimage.tsv";positive=216;negative=0
 else expected="$out/composition.tsv";positive=5832;negative=0;fi
 records "$expected" "$kind" 3 REVERSE_HASKELL "$ref" > "$shard/reference.tsv"
 printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$shard/sources.tsv")" "$(hash "$shard/reference.tsv")" > "$shard/policy.tsv"
 "$pueir" --tensor-admit "$shard/policy.tsv" "$(hash "$shard/policy.tsv")" "$shard/sources.tsv" "$shard/reference.tsv" "$shard/candidates.tsv" "$shard/admitted" > "$shard/admit.log"
 "$pueir" --tensor-check "$shard/policy.tsv" "$(hash "$shard/policy.tsv")" "$shard/sources.tsv" "$shard/reference.tsv" "$shard/admitted/positive.bin" "$shard/admitted/counterexamples.bin" > "$shard/readback.tsv"
 grep -Fx "$(printf 'STREAM_1_VERIFIED\t%s' "$positive")" "$shard/readback.tsv"
 grep -Fx "$(printf 'STREAM_2_VERIFIED\t%s' "$negative")" "$shard/readback.tsv"
 for k in DUPLICATE MALFORMED UNAUTHORIZED UNQUALIFIED;do grep -Fx "$(printf '%s\t0' "$k")" "$shard/admitted/admission.tsv";done
done
