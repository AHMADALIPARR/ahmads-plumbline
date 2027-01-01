#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
[ "$#" = 1 ] || { echo "usage: check.sh NEW_OUTPUT" >&2;exit 2; }
mkdir "$1";out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd);cd "$root"
d=research/jcl-gate-crossover/readout
go=${OMEGA_GO:-go};ghc=${GHC:-ghc}
"$go" version > "$out/go.version";"$ghc" --version > "$out/ghc.version"
awk -f "$d/fixtures.awk" > "$out/fixtures.tsv"
"$ghc" --make -O2 -Wall -hide-all-packages -package base -icompiler/pueir/kernel/src -outputdir "$out/ghc" -o "$out/reference" "$d/Reference.hs" > "$out/ghc.log" 2>&1
 "$out/reference" circuit-fixtures > "$out/circuit-fixtures.tsv"
cat "$out/circuit-fixtures.tsv" >> "$out/fixtures.tsv"
"$out/reference" "$out/fixtures.tsv" > "$out/haskell.tsv"
(cd compiler/pueir/kernel/go
 export GATE_ROUTE_FIXTURES="$out/fixtures.tsv" GATE_ROUTE_OUTPUT="$out/go.tsv"
 "$go" test -count=1 -v ./... > "$out/go-tests.log"
 "$go" vet ./... > "$out/go-vet.log" 2>&1
 "$go" build -buildvcs=false -o "$out/go-native" .
)
cmp "$out/haskell.tsv" "$out/go.tsv"
[ "$(wc -l < "$out/go.tsv")" -eq 521 ]
awk -F '\t' -v OFS='\t' '{n[$2]++}END{for(k in n)print k,n[k]}' "$out/go.tsv"|sort > "$out/decisions.tsv"
# Actual explicit CLI, same exact fixture conventions as the independent gate.
awk -F '\t' -v OFS='\t' '$1=="PHASE"{print $3,$4,$5,$6,$7,$8}' "$out/fixtures.tsv" > "$out/tie.tsv"
awk -F '\t' -v OFS='\t' '$1=="CANCEL"{print $3,$4,$5,$6,$7,$8}' "$out/fixtures.tsv" > "$out/paths.tsv"
"$out/go-native" --gate-route-readout strict 7 "$out/tie.tsv" > "$out/strict.tsv"
"$out/go-native" --gate-route-readout ties 7 "$out/tie.tsv" > "$out/sample.tsv"
"$out/go-native" --gate-route-paths strict 7 "$out/paths.tsv" > "$out/cancel.tsv"
grep -Fx "$(printf 'STATUS\tABSTAIN_TIE')" "$out/strict.tsv"
grep -Fx "$(printf 'STATUS\tSELECT_TIE_SAMPLE')" "$out/sample.tsv"
grep -Fx "$(printf 'BACKEND\tDex')" "$out/sample.tsv"
grep -Fx "$(printf 'BACKEND\tFortran')" "$out/cancel.tsv"
grep -Fx "$(printf 'SCORE_RATIONAL\t1/81')" "$out/cancel.tsv"
for f in strict sample cancel;do grep -Fx "$(printf 'AUTHORITY\tUNADMITTED')" "$out/$f.tsv";done
grep 'TIE_SAMPLES' "$out/go-tests.log"|sed 's/^.*TIE_SAMPLES/TIE_SAMPLES/' > "$out/samples.tsv"
grep 'SAMPLE_SEED_7' "$out/go-tests.log"|sed 's/^.*SAMPLE_SEED_7/SAMPLE_SEED_7/' >> "$out/samples.tsv"
printf 'EXACT_INDEPENDENT_DECISIONS\t521/521\nGATE_JOB_REGRESSION\tPASS\nSTRICT_ARGMAX\tUNIQUE_POSITIVE_ONLY\nTIE_SAMPLE\t4096\nAUTHORITY\tUNADMITTED\nG7\tUNSEALED\n' > "$out/qualification.tsv"
(cd "$out";sha256sum fixtures.tsv circuit-fixtures.tsv haskell.tsv go.tsv decisions.tsv strict.tsv sample.tsv cancel.tsv samples.tsv qualification.tsv > replay.sha256)
cat "$out/qualification.tsv" "$out/samples.tsv"
