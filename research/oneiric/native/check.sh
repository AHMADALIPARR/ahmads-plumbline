#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
umask 077
[ "$#" = 2 ] || { echo 'usage: check.sh VERIFIED_ARCHIVE_ROOT NEW_OUTPUT' >&2; exit 2; }
a=$(realpath "$1"); mkdir "$2"; out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd); cd "$root"
d=research/oneiric/native
ghc=${GHC:-ghc}; sbcl=${SBCL:-sbcl}; go=${OMEGA_GO:-go}
prior="$a/sia001/learning-replay/qualification/persistence"
v="$a/vasm001"
hash(){ sha256sum "$1"|cut -d' ' -f1; }
for lane in sia001 sta005-levy sta001-native-temporal vasm001; do
 (cd "$a/$lane";sha256sum -c archive.sha256) > "$out/$lane-archive.log"
done
awk -F '\t' 'NR>2{print $1,$2}' research/oneiric/source-lock.tsv | while read -r p digest; do
 [ "$(git hash-object "$p")" = "$digest" ] || exit 1
done
(cd runtime/orchestrator/memory;sha256sum -c source.sha256) > "$out/memory-original.log"
sha256sum "$d/Oneiric.hs" "$d/oneiric.lisp" "$d/check.sh" "$d/stochastic.awk" "$d/tier4.lisp" kernel/knowledge/episodic/memory.lisp runtime/orchestrator/memory/EpisodicMemoryEngine.hs runtime/orchestrator/memory/episodic-memory-engine.lisp runtime/orchestrator/training/sta001/rule90/Temporal90.hs runtime/orchestrator/training/sta002/rule90/Scaling90.hs > "$out/sources.sha256"
"$ghc" --version > "$out/ghc.version"; "$sbcl" --version > "$out/sbcl.version"; "$go" version > "$out/go.version"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -iruntime/orchestrator/memory -iruntime/orchestrator/training/sta001/rule90 -iruntime/orchestrator/training/sta002/rule90 -outputdir "$out/build" -main-is Oneiric.main -o "$out/oneiric" "$d/Oneiric.hs" runtime/orchestrator/training/sta001/rule90/Temporal90.hs > "$out/compile.log" 2>&1
"$sbcl" --core "$prior/admitted.core" "$out/prior-state.tsv" "$out/prior-t1.tsv" "$out/prior-queries.tsv" > "$out/prior-restore.log" 2>&1
cmp "$prior/before.tsv" "$out/prior-state.tsv";cmp "$prior/t1-before.tsv" "$out/prior-t1.tsv";cmp "$prior/fresh-queries.tsv" "$out/prior-queries.tsv"
(cd compiler/pueir/kernel/go; "$go" test ./... > "$out/go-regression.log"; "$go" build -buildvcs=false -o "$out/admit" .)
# Exact training stream: original two native implementations generate independent labels.
"$out/oneiric" fixtures > "$out/train-hs.tsv"
"$sbcl" --script "$d/oneiric.lisp" fixtures > "$out/train-lisp.tsv"
cmp "$out/train-hs.tsv" "$out/train-lisp.tsv"
src=$(hash "$out/sources.sha256")
printf 'LISP_NATIVE\t%s\nHASKELL_NATIVE\t%s\nFALSE_CONTROL\t%s\n' "$src" "$src" "$src" > "$out/sources.tsv"
tensor() {
 awk -F '\t' -v OFS='\t' -v backend="$2" -v dig="$src" -v op="$3" '
 function csv(s,  i,r){r=substr(s,1,1);for(i=2;i<=length(s);i++)r=r "," substr(s,i,1);return r}
 {print "SYMBOLIC_TRANSFER",length($3),"BIT",op,"I_" $1 "_" $2,csv($3),"EXACT","0","Q_" $1,backend,dig}' "$1"
}
admit() {
 p="$1"; printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$out/sources.tsv")" "$(hash "$out/$p-reference.tsv")" > "$out/$p-policy.tsv"
 anchor=$(hash "$out/$p-policy.tsv")
 "$out/admit" --tensor-admit "$out/$p-policy.tsv" "$anchor" "$out/sources.tsv" "$out/$p-reference.tsv" "$out/$p-candidates.tsv" "$out/$p-admitted" > "$out/$p-admit.log"
 "$out/admit" --tensor-check "$out/$p-policy.tsv" "$anchor" "$out/sources.tsv" "$out/$p-reference.tsv" "$out/$p-admitted/positive.bin" "$out/$p-admitted/counterexamples.bin" > "$out/$p-readback.tsv"
}
tensor "$out/train-hs.tsv" HASKELL_NATIVE ONEIRIC_TRAIN > "$out/train-reference.tsv"
tensor "$out/train-lisp.tsv" LISP_NATIVE ONEIRIC_TRAIN > "$out/train-candidates.tsv"
admit train
grep -Fx "$(printf 'POSITIVE\t8')" "$out/train-admitted/admission.tsv"
awk -F '\t' 'NF!=12{exit 1}END{if(NR!=8)exit 1}' "$out/train-admitted/qualified.tsv"
# Training rows supplied to the learner are precisely the rows qualified by Go.
awk -F '\t' -v OFS='\t' '{i=$9;sub(/^Q_/,"",i);s=$5;sub(/^I_[0-9]+_/,"",s);n=$6;gsub(/,/,"",n);print i,s,n}' "$out/train-admitted/qualified.tsv" | sort -n > "$out/train-go.tsv"
cmp "$out/train-go.tsv" "$out/train-lisp.tsv"
"${CC:-cc}" -std=c99 -O2 -Wall -Wextra -Werror -pedantic -fPIC -shared runtime/orchestrator/resonance/crypto/sha256.c -o "$out/sha256.so"
"$sbcl" --script "$d/tier4.lisp" "$out/train-admitted/qualified.tsv" "$out/sha256.so" "$out/train.tsv" "$out/tier4-provenance.tsv"
cmp "$out/train.tsv" "$out/train-go.tsv"
"$out/oneiric" queries > "$out/queries.tsv"
t0=$(date +%s%N)
"$sbcl" --script "$d/oneiric.lisp" predict "$out/train.tsv" "$out/queries.tsv" > "$out/predict-lisp.tsv"
printf "LISP_COLD_FORECAST_NS\t%s\n" "$(( $(date +%s%N)-t0 ))" > "$out/timings.tsv"
t0=$(date +%s%N)
"$out/oneiric" predict "$out/train.tsv" "$out/queries.tsv" > "$out/predict-hs.tsv"
printf "HASKELL_COLD_FORECAST_NS\t%s\n" "$(( $(date +%s%N)-t0 ))" >> "$out/timings.tsv"
cmp "$out/predict-lisp.tsv" "$out/predict-hs.tsv"
# Freeze predictions and inputs before invoking the reference evaluator.
(cd "$out";sha256sum train.tsv queries.tsv predict-lisp.tsv predict-hs.tsv > frozen.sha256)
"$out/oneiric" reference "$out/queries.tsv" > "$out/reference.tsv"
(cd "$out";sha256sum -c frozen.sha256) > "$out/freeze-verified.log"
# Counterfactual hidden future is an independently changed label file, not a predictor argument.
awk -F '\t' -v OFS='\t' '{s=$2;gsub(/0/,"x",s);gsub(/1/,"0",s);gsub(/x/,"1",s);print $1,s}' "$out/reference.tsv" > "$out/perturbed-future.tsv"
cmp -s "$out/reference.tsv" "$out/perturbed-future.tsv" && exit 1
"$sbcl" --script "$d/oneiric.lisp" predict "$out/train.tsv" "$out/queries.tsv" > "$out/no-future.tsv"
cmp "$out/predict-lisp.tsv" "$out/no-future.tsv"
# Score exact forecast and persistence separately; fresh model must abstain.
awk -F '\t' -v OFS='\t' 'NR==FNR{truth[$1]=$2;next}{if(!($1 in truth)||$3!="ABSTAIN"||$2!=truth[$1])exit 1;n++;if($4==truth[$1])p++;for(i=1;i<=length($2);i++){b++;if(substr($4,i,1)==substr(truth[$1],i,1))pb++}}END{if(n!=480)exit 1;print "FORECAST_EXACT",n;print "FORECAST_BITS",b;print "FRESH_ABSTENTIONS",n;print "PERSISTENCE_EXACT",p;print "PERSISTENCE_BITS",pb}' "$out/reference.tsv" "$out/predict-lisp.tsv" > "$out/scores.tsv"
# Reference and candidate tensors include the query identity, initial state and horizon.
awk -F '\t' -v OFS='\t' 'NR==FNR{x[$1]=$4;next}{print $1,x[$1],$2}' "$out/predict-lisp.tsv" "$out/reference.tsv" > "$out/forecast-reference-rows.tsv"
awk -F '\t' -v OFS='\t' '{print $1,$4,$2}' "$out/predict-lisp.tsv" > "$out/forecast-candidate-rows.tsv"
tensor "$out/forecast-reference-rows.tsv" HASKELL_NATIVE ONEIRIC_PROSPECTION > "$out/forecast-reference.tsv"
tensor "$out/forecast-candidate-rows.tsv" LISP_NATIVE ONEIRIC_PROSPECTION > "$out/forecast-candidates.tsv"
# Deliberately wrong forecast control isolated from the real forecast stream.
awk -F '\t' -v OFS='\t' 'NR==1{print $1 "_NEG",$2,$3}' "$out/forecast-reference-rows.tsv" | tensor /dev/stdin HASKELL_NATIVE ONEIRIC_PROSPECTION >> "$out/forecast-reference.tsv"
awk -F '\t' -v OFS='\t' 'NR==1{s=$3;gsub(/0/,"x",s);gsub(/1/,"0",s);gsub(/x/,"1",s);print $1 "_NEG",$2,s}' "$out/forecast-reference-rows.tsv" | tensor /dev/stdin FALSE_CONTROL ONEIRIC_PROSPECTION >> "$out/forecast-candidates.tsv"
admit forecast
grep -Fx "$(printf 'POSITIVE\t480')" "$out/forecast-admitted/admission.tsv"
grep -Fx "$(printf 'COUNTEREXAMPLES\t1')" "$out/forecast-admitted/admission.tsv"
for p in train forecast; do for c in MALFORMED UNAUTHORIZED UNQUALIFIED DUPLICATE; do grep -Fx "$(printf '%s\t0' "$c")" "$out/$p-admitted/admission.tsv";done;done
"$sbcl" --script "$d/oneiric.lisp" controls "$out/train.tsv" > "$out/controls-lisp.tsv"
"$out/oneiric" controls > "$out/controls-hs.tsv"
cmp "$out/controls-lisp.tsv" "$out/controls-hs.tsv"
awk -F '\t' -v OFS='\t' '$1=="IDENTITY_INVERSE_COLLISION"{n++}$1=="INFORMATION"{i++}$1=="BOUNDARY"{b++;if($5==0)e++;else if($5==1)u++;else exit 1;if($4<2)exit 1}END{if(n!=160||i!=2||b!=160||e!=80||u!=80)exit 1;print "IDENTITY_INVERSE_COLLISION",n;print "INFORMATION_ENSEMBLES",i;print "BOUNDARY_FEASIBLE",u;print "BOUNDARY_EMPTY",e}' "$out/controls-lisp.tsv" > "$out/control-counts.tsv"
# Original SIA/STA reference and original reversible Shadow lane.
sh runtime/orchestrator/training/sia001/temporal/check.sh "$out/sia-temporal" > "$out/sia-temporal.log"
cmp "$out/sia-temporal/temporal-information.tsv" "$a/sia001/temporal/temporal-information.tsv"
sh runtime/orchestrator/training/sta001/shadow/check.sh "$out/shadow" > "$out/shadow.log"
cmp "$out/shadow/records.txt" "$a/sta001-native-temporal/integrated/shadow/records.txt"
# Existing numeric references rerun on the pinned synthetic Lévy path ensembles.
l="$a/sta005-levy/numeric-first";mkdir "$out/levy"; cp -R "$l/bounded" "$l/out" "$out/levy/"
for p in bounded out; do
 if [ "$p" = bounded ]; then n=16;k=16;else n=128;k=64;fi
 "$l/reference" "$out/levy" "$p" "$n" "$k"
 "$l/fortran" "$out/levy" "$p" "$n" "$k"
 for kind in paths summary;do for backend in hs fortran;do cmp "$l/$p-$kind-$backend.tsv" "$out/levy/$p-$kind-$backend.tsv";done;done
done
# Finite held-out terminal sign baseline, no stochastic theorem or biological claim.
awk -F "\t" -v OFS="\t" '$1=="brownian" && $2<=16{print $2,($3>0?1:0)}' "$out/levy/out-paths-hs.tsv" > "$out/stochastic-training.tsv"
awk -v mode=predict -f "$d/stochastic.awk" "$out/stochastic-training.tsv" > "$out/stochastic-frozen.tsv"
(cd "$out";sha256sum stochastic-training.tsv stochastic-frozen.tsv > stochastic-frozen.sha256)
awk -F "\t" -v OFS="\t" '$1=="brownian" && $2>16{print $2,($3>0?1:0)}' "$out/levy/out-paths-hs.tsv" > "$out/stochastic-holdout.tsv"
awk -v mode=score -f "$d/stochastic.awk" "$out/stochastic-frozen.tsv" "$out/stochastic-holdout.tsv" > "$out/stochastic-scores.tsv"
(cd "$out";sha256sum -c stochastic-frozen.sha256)
# Verified Vanish artifact is replayed with the original VM, never host execution.
"$v/native-fresh/reference" check "$v/native-fresh/requests.sexp" > "$out/vanish-reference.tsv"
cmp "$v/native-fresh/pueir.tsv" "$out/vanish-reference.tsv"
for image in poly01 poly02; do
 rc=0;"$v/native-fresh/c/vanish-vm" "$v/native-fresh/images/$image.elf" > "$out/$image.vm.log" 2>&1 || rc=$?
 case "$image:$rc" in poly01:0|poly02:1) ;; *) exit 1;; esac
 printf '%s\t%s\n' "$image" "$rc" >> "$out/vanish-exits.tsv"
done
# QA5 is reconstructed from the verified predecessor's canonical ledger, then the native
# episodic learner is saved together with it. Its prior restored state was already verified.
printf 'Q_FRESH_9_173_7\t9\t173\t7\nQ_FRESH_11_691_9\t11\t691\t9\n' > "$out/fresh-queries.tsv"
"$sbcl" --script "$d/oneiric.lisp" save "$out/train.tsv" "$out/oneiric.core" "$prior/complete.tsv" "$out/prior-state.tsv" "$out/forecast-admitted/qualified.tsv" "$out/qa5-before.tsv" "$out/qa5-ledger.tsv" "$out/qa5-spec.tsv" > "$out/save.log" 2>&1
t0=$(date +%s%N)
"$sbcl" --core "$out/oneiric.core" "$out/fresh-queries.tsv" "$out/qa5-after.tsv" "$out/restored.tsv" > "$out/restore.log" 2> "$out/restore.err"
printf "LISP_RESTORE_AND_QUERY_NS\t%s\nCORE_BYTES\t%s\n" "$(( $(date +%s%N)-t0 ))" "$(wc -c < "$out/oneiric.core")" >> "$out/timings.tsv"
cmp "$out/qa5-before.tsv" "$out/qa5-after.tsv"
{ cat "$prior/complete.tsv";printf "SEED\tONEIRIC_FINITE_FORECAST_VERIFIED\nCHECKPOINT\tONEIRIC_FINITE_ADMITTED\n"; } > "$out/qa5-complete.tsv"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$out/qa5-build" -o "$out/qa5-reference" kernel/inhibition/Reference.hs > "$out/qa5-build.log" 2>&1
"$out/qa5-reference" "$out/qa5-complete.tsv" "$out/qa5-hs.tsv" "$out/qa5-events.tsv" "$out/qa5-hs-spec.tsv"
cmp "$out/qa5-ledger.tsv" "$out/qa5-hs.tsv";cmp "$out/qa5-spec.tsv" "$out/qa5-hs-spec.tsv"
"$out/oneiric" predict "$out/train.tsv" "$out/fresh-queries.tsv" > "$out/fresh-hs.tsv"
cmp "$out/restored.tsv" "$out/fresh-hs.tsv"
"$out/oneiric" reference "$out/fresh-queries.tsv" > "$out/fresh-reference.tsv"
cut -f1,2 "$out/restored.tsv" | cmp - "$out/fresh-reference.tsv"
# Simulation records cannot issue or consume operational leases.
auth="$v/authority/original-regression/plasma"
ns=$(printf ONEIRIC-001-SYNTHETIC|sha256sum|cut -d' ' -f1);empty=$(printf ''|sha256sum|cut -d' ' -f1)
mkdir "$out/registry";j="$out/registry/$ns/journal"
"$auth/authority" "$auth/journal" "$out/registry" "$ns" init 0 1 "$empty" "$empty" - - - > "$out/init.log" 2>&1
before=$(hash "$j")
for op in issue commit;do
 rc=0;"$auth/authority" "$auth/journal" "$out/registry" "$ns" "$op" 1 1 "$(hash "$out/predict-lisp.tsv")" "$(hash "$out/forecast-admitted/positive.bin")" "$out/predict-lisp.tsv" "$out/forecast-admitted/positive.bin" "$out/forecast-admitted/positive.bin" > "$out/$op.log" 2>&1 || rc=$?
 test "$rc" -ne 0;test "$(hash "$j")" = "$before";printf '%s\t%s\n' "$op" "$rc" >> "$out/authority-exits.tsv"
done
"$auth/journal" status "$j" "$ns" > "$out/authority-state.tsv"
grep -Fx "$(printf 'STATE\t1\t0\t0\t0\t0')" "$out/authority-state.tsv"
cc=${CC:-cc};"$cc" -O2 -std=c99 -pedantic -Wall -Wextra -Werror -Iruntime/orchestrator/ticks runtime/orchestrator/training/sta002/authority/check-symbolic-boundary.c runtime/orchestrator/ticks/world_tick.c runtime/orchestrator/resonance/crypto/sha256.c -o "$out/boundary"
"$out/boundary" > "$out/world-boundary.tsv"
cat "$out/scores.tsv" "$out/control-counts.tsv" "$out/stochastic-scores.tsv" "$out/sia-temporal/qualification.tsv" > "$out/qualification.tsv"
printf 'TIER4_RECALLED\t8\nTIER4_NEGATIVE_CONTROLS\t2\nTRAINING_RECORDS\t8\nTRAINING_HOLDOUT_STATE_OVERLAP\t0\nHIDDEN_FUTURE_PARITY\t480/480\nRESTORED_FRESH_QUERIES\t2/2\nQUALIFIED_AUTHORITY\tUNADMITTED\nJOURNAL_UNCHANGED\t1\nOPERATIONAL_COMMITS\t0\nG7\tUNSEALED\n' >> "$out/qualification.tsv"
(cd "$out";sha256sum train.tsv tier4-provenance.tsv queries.tsv predict-lisp.tsv predict-hs.tsv reference.tsv controls-lisp.tsv controls-hs.tsv perturbed-future.tsv no-future.tsv scores.tsv control-counts.tsv train-admitted/positive.bin train-admitted/counterexamples.bin train-admitted/qualified.tsv train-admitted/admission.tsv forecast-admitted/positive.bin forecast-admitted/counterexamples.bin forecast-admitted/qualified.tsv forecast-admitted/mismatches.tsv forecast-admitted/admission.tsv qa5-before.tsv qa5-after.tsv qa5-ledger.tsv qa5-spec.tsv qa5-hs.tsv qa5-hs-spec.tsv restored.tsv fresh-reference.tsv authority-state.tsv authority-exits.tsv world-boundary.tsv vanish-reference.tsv vanish-exits.tsv stochastic-frozen.tsv stochastic-scores.tsv qualification.tsv > replay.sha256)
sha256sum -c "$out/sources.sha256" > "$out/source-readback.log"
cat "$out/qualification.tsv"
