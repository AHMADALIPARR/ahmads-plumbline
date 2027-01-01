#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" = 3 ] || { echo "usage: check.sh T1_CORE VERIFIED_STA002_PERSISTENCE NEW_OUTPUT" >&2; exit 2; }
t1=$(realpath "$1"); prior=$(realpath "$2"); mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd); cd "$root"
d=runtime/orchestrator/training/sta003
mem=runtime/orchestrator/memory
sta1=runtime/orchestrator/training/sta001/rule90
sta2=runtime/orchestrator/training/sta002
ghc=${GHC:-ghc}; sbcl=${SBCL:-sbcl}; go=${OMEGA_GO:-go}
: "${DEX:?}" "${DEX_ROOT:?}" "${DEX_CACHE_SEED:?}" "${DEX_UPSTREAM_MANIFEST:?}"
(cd "$mem"; sha256sum -c source.sha256)
sha256sum -c "$d/inherited.sha256"
printf '%s  %s\n' "$(awk -F '\t' '$1=="SBCL_CORE_SHA256"{print $2}' evidence/training/t1/qualification.tsv)" "$t1" | sha256sum -c -
printf '%s  %s\n' a00c6e98ee5d5cecf8a87f7b3dea1c17cc562d96d47982879ddf123fde6002ab "$DEX" | sha256sum -c -
printf '%s  %s\n' 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d "$DEX_ROOT/src/lib/dexrt.bc" | sha256sum -c -
printf "%s  %s\n" 47e8f20f36bf91cb5e6add36178d9e9080b7e8d8a216b6da6b43fa73051f72fd "$DEX_UPSTREAM_MANIFEST" 6c7bc1f95ee5d1616f8fd17512c571a9ef32480f134862f91d130d180d077f9d "$DEX_CACHE_SEED/dex/dex.cache" | sha256sum -c -
(cd "$DEX_ROOT"; sha256sum -c "$DEX_UPSTREAM_MANIFEST") > "$out/dex-source.log"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -i"$sta1" -outputdir "$out/ghc" -main-is TemporalFit -o "$out/model" "$d/TemporalFit.hs" "$sta1/Temporal90.hs"
"${CC:-cc}" -O2 -Wall -Wextra -Werror runtime/orchestrator/frontend/benchmark/measure.c -o "$out/measure"
# Gate A: fixed width, exact signatures and exponent reductions.
"$out/model" truth "$d/workloads.tsv" > "$out/truth.tsv"
 "$out/model" truth "$d/workloads.tsv" > "$out/truth-replay.tsv"
 cmp "$out/truth.tsv" "$out/truth-replay.tsv"
"$out/model" features "$d/workloads.tsv" > "$out/features.tsv"
test "$(wc -l <"$out/truth.tsv")" = 25
# Reuse the original qualified Dex kernel: specialize only ring width/offset.
sed '/^bitList 30/,$d' compiler/pueir/native/dex/CAReconcile.dx | sed 's/Fin 11/Fin 1021/g;s/`rem` 11/`rem` 1021/g;s/+ 10)/+ 1020)/g' > "$out/native-template.dx"
sed 's/Fin 11/Fin 1021/g;s/`rem` 11/`rem` 1021/g;s/+ 10\*d/+ 1020*d/g' "$sta2/rule90/dex-direct.dx" >> "$out/native-template.dx"
cat "$d/mersenne.dx" >> "$out/native-template.dx"
cp "$out/native-template.dx" "$out/native.dx"
awk '{f=$4;if(f=="zero"||f=="stripe"||f=="edge"||f=="multiple"||f=="below") f=f "Bits";printf "reduceMersenne(%s(%s))\ndirectTicks(%s(%s))\ncompressedTicks(%s(%s))\n",f,$3,f,$3,f,$3}' "$d/workloads.tsv" >> "$out/native.dx"
export dex_datadir="$DEX_ROOT" DEX_ALLOW_CONTRACTIONS=0 LC_ALL=C.UTF-8
dex_run() {
  name=$1; script=$2
  XDG_CACHE_HOME="$out/cache-$name"; export XDG_CACHE_HOME
  mkdir "$XDG_CACHE_HOME"; cp -R "$DEX_CACHE_SEED/dex" "$XDG_CACHE_HOME/"
  "$out/measure" "$out/$name.time" timeout "${DEX_TIMEOUT:-600}" "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$script" > "$out/$name.log" 2>&1
  if grep -Ei 'parse error|type error|compiler error|name error|not in scope|^error|^> error' "$out/$name.log"; then exit 1; fi
  grep '^> \[' "$out/$name.log" | sed 's/True/1/g;s/False/0/g;s/[^01]//g' > "$out/$name.tsv"
}
awk -F '\t' '{print $2;print $3;print $3}' "$out/truth.tsv" > "$out/native-expected.tsv"
for run in 1 2; do dex_run "native-$run" "$out/native.dx"; cmp "$out/native-expected.tsv" "$out/native-$run.tsv"; done
test "$(wc -l <"$out/native-1.tsv")" = 75
# Exact Go serialization of 170-bit reduction + four non-overlapping lattice shards.
# Candidate data is taken from actual native Dex stdout, reference from Haskell.
paste "$out/truth.tsv" "$(awk 'NR%3==1{r=$0}NR%3==0{print r "\t" $0}' "$out/native-1.tsv" > "$out/native-paired.tsv"; printf '%s' "$out/native-paired.tsv")" > "$out/paired.tsv"
sha256sum "$d/TemporalFit.hs" "$sta1/Temporal90.hs" "$mem/EpisodicMemoryEngine.hs" > "$out/reference-source.sha256"
{ (cd "$out";sha256sum native.dx); sha256sum "$d/mersenne.dx" "$sta2/rule90/dex-direct.dx"; printf "%s  %s\n" a00c6e98ee5d5cecf8a87f7b3dea1c17cc562d96d47982879ddf123fde6002ab native-dex-binary; } > "$out/dex-adapter.sha256"
ref=$(sha256sum "$out/reference-source.sha256"|cut -d' ' -f1)
dex=$(sha256sum "$out/dex-adapter.sha256"|cut -d' ' -f1)
printf 'DEX\t%s\nHASKELL\t%s\n' "$dex" "$ref" > "$out/sources.tsv"
awk -F '\t' -v OFS='\t' -v ref="$ref" -v dex="$dex" -v dir="$out" '
function csv(s,  j,t){t=substr(s,1,1);for(j=2;j<=length(s);j++)t=t "," substr(s,j,1);return t}
function emit(id,name,expected,observed){
 print "SYMBOLIC_TRANSFER",length(expected),"BIT",name,id,csv(expected),"EXACT",0,id "-v1","HASKELL",ref >> dir "/reference.tsv"
 print "SYMBOLIC_TRANSFER",length(observed),"BIT",name,id,csv(observed),"EXACT",0,id "-v1","DEX",dex >> dir "/candidate.tsv"
}
{emit($1,"MERSENNE170",$2,$4);for(i=1;i<=4;i++)emit($1 "_shard" i,"RULE90_1021",substr($3,256*(i-1)+1,256),substr($5,256*(i-1)+1,256))}
END{emit("negative_zero","MERSENNE170","0","1")}' "$out/paired.tsv"
(cd compiler/pueir/kernel/go; GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOCACHE="$out/go-cache" "$go" build -buildvcs=false -o "$out/admit" .)
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(sha256sum "$out/sources.tsv"|cut -d' ' -f1)" "$(sha256sum "$out/reference.tsv"|cut -d' ' -f1)" > "$out/policy.tsv"
anchor=$(sha256sum "$out/policy.tsv"|cut -d' ' -f1)
"$out/admit" --tensor-admit "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/candidate.tsv" "$out/admitted"
"$out/admit" --tensor-check "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin"
test "$(wc -l < "$out/admitted/qualified.tsv")" = 125
 grep -Fx "$(printf "COUNTEREXAMPLES\t1")" "$out/admitted/admission.tsv"
 "$out/admit" --tensor-admit "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/candidate.tsv" "$out/admitted-replay"
 for f in positive.bin counterexamples.bin qualified.tsv mismatches.tsv admission.tsv; do cmp "$out/admitted/$f" "$out/admitted-replay/$f"; done
# Gate B: measurements are not proof facts. Separate raw, train, holdout, predictions.
awk '$2=="train"' "$d/workloads.tsv" > "$out/train.tsv"
awk '$2=="holdout"' "$d/workloads.tsv" > "$out/holdout.tsv"
awk -F '\t' '$1~/^h/' "$out/features.tsv" > "$out/holdout-features.tsv"
"$out/measure" "$out/train-process.time" "$out/model" bench "$out/train.tsv" > "$out/train-timing.tsv"
awk -F '\t' '{k=$1 FS $3;if(k in result&&result[k]!=$5)exit 1;result[k]=$5}END{if(NR!=81)exit 1}' "$out/train-timing.tsv"
medians() { sort -t "$(printf '\t')" -k1,1 -k2,2 -k4,4n "$1"|awk -F '\t' 'BEGIN{OFS=FS}{k=$1 FS $2;if(++n[k]==2)print $1,$2,$4}'; }
medians "$out/train-timing.tsv" > "$out/train-medians.tsv"
sort -t "$(printf '\t')" -k1,1 -k3,3n -k2,2 "$out/train-medians.tsv"|awk -F '\t' 'BEGIN{OFS=FS}NR==FNR{f[$1]=$2;next}!emitted[$1]++{print $1,f[$1],$2}' "$out/features.tsv" - > "$out/train-labels.tsv"
"$out/model" timing-labels "$out/train.tsv" "$out/train-timing.tsv" > "$out/hs-labels.tsv"
cmp "$out/train-labels.tsv" "$out/hs-labels.tsv"
# Preserve existing Go serializer for the observational labels, in a separate
# policy/record stream. Only label arithmetic is compared, not timings as truth.
mkdir "$out/fitness-records"
f="$out/fitness-records"; raw=$(sha256sum "$out/train-timing.tsv"|cut -d' ' -f1)
printf 'AWK_OBS\t%s\nHASKELL_OBS\t%s\n' "$raw" "$raw" > "$f/sources.tsv"
for backend in AWK_OBS HASKELL_OBS; do
  file="$out/train-labels.tsv"; [ "$backend" != HASKELL_OBS ] || file="$out/hs-labels.tsv"
  awk -F '\t' -v OFS='\t' -v b="$backend" -v raw="$raw" '{v=($3=="direct"?0:$3=="compressed"?1:2);print "SYMBOLIC_TRANSFER","1","INT","FITNESS_OBSERVATION",$1,v,"EXACT",0,$1 "-timing-v1",b,raw}' "$file" > "$f/$backend.tsv"
done
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(sha256sum "$f/sources.tsv"|cut -d' ' -f1)" "$(sha256sum "$f/HASKELL_OBS.tsv"|cut -d' ' -f1)" > "$f/policy.tsv"
anchor=$(sha256sum "$f/policy.tsv"|cut -d' ' -f1)
"$out/admit" --tensor-admit "$f/policy.tsv" "$anchor" "$f/sources.tsv" "$f/HASKELL_OBS.tsv" "$f/AWK_OBS.tsv" "$f/admitted"
"$out/admit" --tensor-check "$f/policy.tsv" "$anchor" "$f/sources.tsv" "$f/HASKELL_OBS.tsv" "$f/admitted/positive.bin" "$f/admitted/counterexamples.bin"
test "$(wc -l < "$f/admitted/qualified.tsv")" = 12
"$out/model" select "$out/holdout.tsv" "$out/train-labels.tsv" > "$out/predictions.tsv"
: > "$out/empty.tsv"
"$out/model" select "$out/holdout.tsv" "$out/empty.tsv" > "$out/fresh-predictions.tsv"
(cd "$out";sha256sum train-labels.tsv holdout.tsv predictions.tsv > frozen.sha256)
"$out/measure" "$out/holdout-process.time" "$out/model" bench "$out/holdout.tsv" > "$out/holdout-timing.tsv"
"$out/measure" "$out/selected-process.time" "$out/model" bench-selected "$out/holdout.tsv" "$out/train-labels.tsv" > "$out/selected-timing.tsv"
"$out/model" reduce-bench "$out/holdout.tsv" > "$out/reduce-timing.tsv"
"$out/model" select-time "$out/holdout.tsv" "$out/train-labels.tsv" > "$out/selection-timing.tsv"
(cd "$out";sha256sum -c frozen.sha256)
awk -F '\t' 'NR==FNR{p[$1]=$3;next}{if(p[$1]!=$2)exit 1}END{if(FNR!=30)exit 1}' "$out/predictions.tsv" "$out/selected-timing.tsv"
cat "$out/holdout-timing.tsv" "$out/selected-timing.tsv" | awk -F '\t' '{k=$1 FS $3;if(k in result&&result[k]!=$5)exit 1;result[k]=$5}END{if(NR!=96)exit 1}'
medians "$out/holdout-timing.tsv" > "$out/holdout-medians.tsv"
medians "$out/selected-timing.tsv" > "$out/selected-medians.tsv"
awk -F '\t' -v OFS='\t' 'NR==FNR{cost[$1 FS $2]=$3;if(!($1 in best)||$3<best[$1]){best[$1]=$3;winner[$1]=$2}next}{print $1,$2,winner[$1],$3,best[$1],($3/best[$1])-1,cost[$1 FS "direct"],cost[$1 FS "compressed"]}' "$out/holdout-medians.tsv" "$out/selected-medians.tsv" > "$out/regret.tsv"
# Native cold process times: actual compiler startup + execution; separate from
# warm Haskell strategy fitness, and not used in its training.
for id in t10 t11; do
 form=sparse; [ "$id" != t11 ] || form=dense
 for mode in direct compressed; do for rep in 1 2 3; do
    tag="$id-$mode-$rep"; cp "$out/native-template.dx" "$out/$tag.dx"
    printf '%sTicks(%s(4096))\n' "$mode" "$form" >> "$out/$tag.dx"
    dex_run "$tag" "$out/$tag.dx"
    awk -F '\t' -v id="$id" '$1==id{print $3}' "$out/truth.tsv" | cmp - "$out/$tag.tsv"
    printf '%s\t%s\t%s\t%s\n' "$id" "$mode" "$rep" "$(cat "$out/$tag.time")" >> "$out/dex-cold.tsv"
 done; done
done
# Truth world restoration and independent fitness memory in the same image.
"$sbcl" --core "$prior/admitted.core" "$out/prior-truth.tsv" "$out/prior-t1.tsv" "$out/prior-queries.tsv" > "$out/prior.log" 2>&1
cmp "$prior/before.tsv" "$out/prior-truth.tsv"
cmp "$prior/t1-before.tsv" "$out/prior-t1.tsv"
cmp "$prior/fresh-queries.tsv" "$out/prior-queries.tsv"
sed '/^(let ((args (cdr sb-ext:\*posix-argv\*)))$/,$d' "$sta2/learning/restore.lisp" > "$out/sta2-helpers.lisp"
"$sbcl" --core "$t1" --script "$d/fitness.lisp" "$out/sta2-helpers.lisp" "$prior" "$out/train-labels.tsv" "$out/holdout-features.tsv" "$out/lisp-predictions.tsv" "$out/fitness.core" "$out/fitness-truth.tsv" "$out/fitness-t1.tsv" > "$out/lisp.log" 2>&1
cmp "$out/predictions.tsv" "$out/lisp-predictions.tsv"
"$sbcl" --core "$out/fitness.core" "$out/holdout-features.tsv" "$out/restored-predictions.tsv" "$out/restored-truth.tsv" "$out/restored-t1.tsv" > "$out/restore.log" 2>&1
cmp "$out/predictions.tsv" "$out/restored-predictions.tsv"
cmp "$out/prior-truth.tsv" "$out/restored-truth.tsv"
cmp "$out/prior-t1.tsv" "$out/restored-t1.tsv"
# Reject invalid encoded sizes before native execution.
printf 'invalid holdout 4097 dense\n' > "$out/invalid.tsv"
if "$out/model" features "$out/invalid.tsv" > "$out/invalid.log" 2>&1; then exit 1; fi
# Regression gates remain isolated from fitness.
sh "$sta2/authority/check.sh" "$out/authority" > "$out/authority.log" 2>&1
(cd compiler/pueir/kernel/go; GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOCACHE="$out/go-cache" "$go" test -count=1 ./...; GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOCACHE="$out/go-cache" "$go" vet ./...) > "$out/go.log" 2>&1
make check-episodic-memory > "$out/episodic.log" 2>&1
printf 'NATIVE_RULE90_REDUCTION\t75/75 twice\nTRUTH_RECORDS\t125\nFITNESS_OBSERVATIONS\t12\nFITNESS_HELDOUT\t10\nRESTORED_TRUTH_DRIFT\t0\nFROZEN_FITNESS_REPLAY\t10/10\nG7\tUNSEALED\n' > "$out/qualification.tsv"
cat "$out/qualification.tsv"
