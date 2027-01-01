#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 6 ] || { echo "usage: qualify.sh REPO T1_CORE STA002_PERSISTENCE FROZEN_PREDICTIONS NATIVE_R_RESULTS NEW_OUTPUT" >&2; exit 2; }
d=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo=$(realpath "$1"); t1=$(realpath "$2"); prior=$(realpath "$3"); pred=$(realpath "$4"); native=$(realpath "$5"); mkdir "$6";out=$(realpath "$6")
ghc=${GHC:-ghc};sbcl=${SBCL:-sbcl}
tmp=$(mktemp -d);trap 'rm -rf "$tmp"' EXIT
(cd "$pred";sha256sum -c frozen.sha256)
cmp "$d/tasks.tsv" "$pred/tasks.tsv"
cmp "$prior/before.tsv" "$pred/prior-state.tsv"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$tmp" -o "$tmp/exact" "$d/Exact.hs" > "$out/exact-build.log" 2>&1
"$tmp/exact" "$pred/tasks.tsv" "$native/out" "$native/summary-r.tsv" "$out/haskell-summary.tsv" "$out/witnesses.tsv" > "$out/exact-results.tsv"
awk -F '\t' -v OFS='\t' 'FILENAME==ARGV[1]{kind[$1]=$2;next}FILENAME==ARGV[2]{truth[$1]=$2;next}{if(!($2 in truth)||!($2 in kind))exit 1;status=($3=="ABSTAIN"?"ABSTAIN":truth[$2]=="INCONCLUSIVE"?"ABSTAIN_UNCERTAIN":$3~("_" truth[$2] "$")?"MATCH":"MISMATCH");print $1,$2,kind[$2],$3,truth[$2],status}' "$pred/tasks.tsv" "$out/exact-results.tsv" "$pred/predictions.tsv" > "$out/evaluation.tsv"
awk -F '\t' -v OFS='\t' '{n[$1,$3,$6]++}END{for(k in n){split(k,v,SUBSEP);print v[1],v[2],v[3],n[k]}}' "$out/evaluation.tsv"|sort > "$out/evaluation-counts.tsv"
# Bind frozen code and actual raw diagnostics to each evidence stream.
(cd "$d";sha256sum restore.lisp predict.sh tasks.tsv qualify.sh)> "$out/qa5-sources.sha256"
(cd "$repo";sha256sum kernel/inhibition/measure.lisp kernel/inhibition/Reference.hs)>> "$out/qa5-sources.sha256"
(cd "$d";sha256sum Exact.hs)> "$out/reference-sources.sha256"
(cd "$native";sha256sum summary-r.tsv out/*_dW.csv out/*_L.csv out/dY.csv out/meta.csv)>> "$out/reference-sources.sha256"
(cd "$pred";sha256sum frozen.sha256)>> "$out/qa5-sources.sha256"
qa=$(sha256sum "$out/qa5-sources.sha256"|cut -d' ' -f1);hs=$(sha256sum "$out/reference-sources.sha256"|cut -d' ' -f1)
printf 'SBCL_QA5\t%s\nHASKELL_EXACT\t%s\n' "$qa" "$hs" > "$out/sources.tsv"
# Finite exact and numerical propositions are separate, independently read
# back streams. Numerical finite observations cannot enter persistent facts.
for kind in FINITE_EXACT FINITE_NUMERIC; do
 e="$out/$kind";mkdir "$e"
 awk -F '\t' -v OFS='\t' -v digest="$qa" -v kind="$kind" '$3==kind&&($6=="MATCH"||$6=="MISMATCH"){print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",($4=="HYPOTHESIS_TRUE"?1:0),"EXACT","0",$1 "-v1","SBCL_QA5",digest}' "$out/evaluation.tsv" > "$e/candidates.tsv"
 awk -F '\t' -v OFS='\t' -v digest="$hs" -v kind="$kind" '$3==kind&&($6=="MATCH"||$6=="MISMATCH"){print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",($5=="TRUE"?1:0),"EXACT","0",$1 "-v1","HASKELL_EXACT",digest}' "$out/evaluation.tsv" > "$e/reference.tsv"
 printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(sha256sum "$out/sources.tsv"|cut -d' ' -f1)" "$(sha256sum "$e/reference.tsv"|cut -d' ' -f1)" > "$e/policy.tsv"
done
(cd "$repo/compiler/pueir/kernel/go";export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOCACHE=${GOCACHE:-$tmp/go-cache};mkdir -p "$GOCACHE";"${OMEGA_GO:-go}" build -buildvcs=false -o "$tmp/admit" .)
for kind in FINITE_EXACT FINITE_NUMERIC; do
 e="$out/$kind"; anchor=$(sha256sum "$e/policy.tsv"|cut -d' ' -f1)
 "$tmp/admit" --tensor-admit "$e/policy.tsv" "$anchor" "$out/sources.tsv" "$e/reference.tsv" "$e/candidates.tsv" "$e/admitted"
 "$tmp/admit" --tensor-check "$e/policy.tsv" "$anchor" "$out/sources.tsv" "$e/reference.tsv" "$e/admitted/positive.bin" "$e/admitted/counterexamples.bin"
done
mkdir "$out/persistence";p="$out/persistence"
awk -F '\t' -v OFS='\t' 'NR==FNR{if($1=="pretrained"&&$3=="FINITE_EXACT"&&$6=="MATCH"&&$5=="TRUE")wanted[$2]=1;next}$1=="SYMBOLIC_TRANSFER"&&$9=="pretrained-v1"&&($4 in wanted){if(NF!=12||$6!=1||length($12)!=64||$12~/[^0-9a-f]/||seen[$4]++)exit 1;print $4,$6,$12}END{for(k in wanted)if(!seen[k])exit 1}' "$out/evaluation.tsv" "$out/FINITE_EXACT/admitted/qualified.tsv" > "$tmp/admitted.tsv"
sort "$tmp/admitted.tsv" > "$p/admitted.tsv"
test -s "$p/admitted.tsv"
cd "$repo"
"$sbcl" --core "$t1" --script "$d/restore.lisp" admit "$prior/complete.tsv" "$pred/prior-state.tsv" "$p/admitted.tsv" "$p/admitted.core" "$p/before.tsv" "$p/t1-before.tsv" "$p/ledger.tsv" "$p/spec.tsv" > "$out/persist.log" 2>&1
"$sbcl" --core "$p/admitted.core" "$p/after.tsv" "$p/t1-after.tsv" "$p/fresh-queries.tsv" > "$out/restore.log" 2>&1
cmp "$p/before.tsv" "$p/after.tsv"
cmp "$pred/prior-t1.tsv" "$p/t1-before.tsv"
cmp "$p/t1-before.tsv" "$p/t1-after.tsv"
awk -F '\t' '{print "FRESH_OBS_" $1 "_T"}' "$p/admitted.tsv"|sort > "$p/expected-queries.tsv"
cmp "$p/expected-queries.tsv" "$p/fresh-queries.tsv"
{ cat "$prior/complete.tsv";awk -F '\t' -v OFS='\t' '{print "SEED","OBS_" $1 "_T"}' "$p/admitted.tsv";printf 'CHECKPOINT\tLEVY_ADMITTED\n'; } > "$p/complete.tsv"
mkdir "$tmp/ref-build"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$tmp/ref-build" -o "$tmp/ref" kernel/inhibition/Reference.hs > "$out/ref-build.log" 2>&1
"$tmp/ref" "$p/complete.tsv" "$p/hs.tsv" "$p/hs-events.txt" "$p/hs-spec.tsv"
cmp "$p/ledger.tsv" "$p/hs.tsv"
cmp "$p/spec.tsv" "$p/hs-spec.tsv"
cat "$out/evaluation-counts.tsv" > "$out/qualification.tsv"
for kind in FINITE_EXACT FINITE_NUMERIC; do awk -v k="$kind" -F '\t' -v OFS='\t' '{print k,$0}' "$out/$kind/admitted/admission.tsv" >> "$out/qualification.tsv";done
printf 'FULL_R_HASKELL_DIAGNOSTICS\t30/30\nLEVY_T1_RECORDS\t%s\nLEVY_FRESH_QUERIES\t%s\nLEVY_RESTORE_STATE_DRIFT\t0\nLEVY_PRIOR_STATE_MATCH\t1\nLEVY_ADMISSION_REFERENCE_PARITY\t2/2\n' "$(wc -l < "$p/t1-after.tsv")" "$(wc -l < "$p/fresh-queries.tsv")" >> "$out/qualification.tsv"
cat "$out/qualification.tsv"
