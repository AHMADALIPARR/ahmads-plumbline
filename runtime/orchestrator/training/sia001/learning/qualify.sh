#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 6 ] || { echo "usage: qualify.sh REPO T1_CORE STA002_PERSISTENCE FROZEN_PREDICTIONS PINNED_CONSCIOUSNESS_SOURCE NEW_OUTPUT" >&2; exit 2; }
d=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo=$(realpath "$1");t1=$(realpath "$2");prior=$(realpath "$3");pred=$(realpath "$4");upstream=$(realpath "$5");mkdir "$6";out=$(realpath "$6")
ghc=${GHC:-ghc};sbcl=${SBCL:-sbcl}
tmp=$(mktemp -d);trap 'rm -rf "$tmp"' EXIT
(cd "$pred";sha256sum -c frozen.sha256)
cmp "$d/tasks.tsv" "$pred/tasks.tsv"
cmp "$prior/before.tsv" "$pred/prior-state.tsv"
(cd "$upstream";sha256sum -c "$d/original.sha256") > "$out/original-readback.log"
# Apply the two audited identifier-only substitutions in a temporary copy.
# The pinned original has an unbound e in two expressions; do not edit it.
sed -e 's/bd = b \* e --/bd = b * d --/' -e 's/ad = a \* e  /ad = a * d  /' "$upstream/haskell/AlgebraicTokenProjection.hs" > "$tmp/AlgebraicTokenProjection.hs"
printf '4d0c99715b72f2c1a1913ca8e01d54fd02afd0846aa36064a02334753a2d3054  %s\n' "$tmp/AlgebraicTokenProjection.hs"|sha256sum -c - > "$out/normalized-readback.log"
"$ghc" -O2 -Wall -hide-all-packages -package base -i"$tmp" -outputdir "$tmp" -o "$tmp/exact" "$d/Exact.hs" > "$out/exact-build.log" 2>&1
"$tmp/exact" "$pred/tasks.tsv" "$out/witnesses.tsv" > "$out/exact-results.tsv"
awk -F '\t' -v OFS='\t' 'FILENAME==ARGV[1]{kind[$1]=$2;next}FILENAME==ARGV[2]{truth[$1]=$2;next}{if(!($2 in truth)||!($2 in kind))exit 1;if(truth[$2]=="UNESTABLISHED"&&$3!="ABSTAIN")exit 1;status=($3=="ABSTAIN"?"ABSTAIN":$3~("_" truth[$2] "$")?"MATCH":"MISMATCH");print $1,$2,kind[$2],$3,truth[$2],status}' "$pred/tasks.tsv" "$out/exact-results.tsv" "$pred/predictions.tsv" > "$out/evaluation.tsv"
awk -F '\t' -v OFS='\t' '{n[$1,$3,$6]++}END{for(k in n){split(k,v,SUBSEP);print v[1],v[2],v[3],n[k]}}' "$out/evaluation.tsv"|sort > "$out/evaluation-counts.tsv"
(cd "$d";sha256sum restore.lisp predict.sh tasks.tsv qualify.sh)> "$out/qa5-sources.sha256"
(cd "$repo";sha256sum kernel/inhibition/measure.lisp kernel/inhibition/Reference.hs)>> "$out/qa5-sources.sha256"
(cd "$pred";sha256sum frozen.sha256)>> "$out/qa5-sources.sha256"
(cd "$d";sha256sum Exact.hs original.sha256)> "$out/reference-sources.sha256"
cat "$d/original.sha256" >> "$out/reference-sources.sha256"
(cd "$tmp";sha256sum AlgebraicTokenProjection.hs)>> "$out/reference-sources.sha256"
qa=$(sha256sum "$out/qa5-sources.sha256"|cut -d' ' -f1);hs=$(sha256sum "$out/reference-sources.sha256"|cut -d' ' -f1)
printf 'SBCL_QA5\t%s\nHASKELL_EXACT\t%s\n' "$qa" "$hs" > "$out/sources.tsv"
awk -F '\t' -v OFS='\t' -v digest="$qa" '$3=="FINITE_EXACT"&&($6=="MATCH"||$6=="MISMATCH"){print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",($4=="HYPOTHESIS_TRUE"?1:0),"EXACT","0",$1 "-v1","SBCL_QA5",digest}' "$out/evaluation.tsv" > "$out/candidates.tsv"
awk -F '\t' -v OFS='\t' -v digest="$hs" '$3=="FINITE_EXACT"&&($6=="MATCH"||$6=="MISMATCH"){print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",($5=="TRUE"?1:0),"EXACT","0",$1 "-v1","HASKELL_EXACT",digest}' "$out/evaluation.tsv" > "$out/reference.tsv"
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(sha256sum "$out/sources.tsv"|cut -d' ' -f1)" "$(sha256sum "$out/reference.tsv"|cut -d' ' -f1)" > "$out/policy.tsv"
(cd "$repo/compiler/pueir/kernel/go";export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOCACHE=${GOCACHE:-$tmp/go-cache};mkdir -p "$GOCACHE";"${OMEGA_GO:-go}" build -buildvcs=false -o "$tmp/admit" .)
anchor=$(sha256sum "$out/policy.tsv"|cut -d' ' -f1)
"$tmp/admit" --tensor-admit "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/candidates.tsv" "$out/admitted"
"$tmp/admit" --tensor-check "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin"
mkdir "$out/persistence";p="$out/persistence"
awk -F '\t' -v OFS='\t' 'NR==FNR{if($1=="pretrained"&&$3=="FINITE_EXACT"&&$6=="MATCH"&&$5=="TRUE")wanted[$2]=1;next}$1=="SYMBOLIC_TRANSFER"&&$9=="pretrained-v1"&&($4 in wanted){if(NF!=12||$6!=1||length($12)!=64||$12~/[^0-9a-f]/||seen[$4]++)exit 1;print $4,$6,$12}END{for(k in wanted)if(!seen[k])exit 1}' "$out/evaluation.tsv" "$out/admitted/qualified.tsv" > "$tmp/admitted.tsv"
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
{ cat "$prior/complete.tsv";awk -F '\t' -v OFS='\t' '{print "SEED","OBS_" $1 "_T"}' "$p/admitted.tsv";printf 'CHECKPOINT\tSIA_ADMITTED\n'; } > "$p/complete.tsv"
mkdir "$tmp/ref-build"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$tmp/ref-build" -o "$tmp/ref" kernel/inhibition/Reference.hs > "$out/ref-build.log" 2>&1
"$tmp/ref" "$p/complete.tsv" "$p/hs.tsv" "$p/hs-events.txt" "$p/hs-spec.tsv"
cmp "$p/ledger.tsv" "$p/hs.tsv"
cmp "$p/spec.tsv" "$p/hs-spec.tsv"
cat "$out/evaluation-counts.tsv" "$out/admitted/admission.tsv" > "$out/qualification.tsv"
printf 'SIA_T1_RECORDS\t%s\nSIA_FRESH_QUERIES\t%s\nSIA_RESTORE_STATE_DRIFT\t0\nSIA_PRIOR_STATE_MATCH\t1\nSIA_ADMISSION_REFERENCE_PARITY\t2/2\n' "$(wc -l < "$p/t1-after.tsv")" "$(wc -l < "$p/fresh-queries.tsv")" >> "$out/qualification.tsv"
cat "$out/qualification.tsv"
