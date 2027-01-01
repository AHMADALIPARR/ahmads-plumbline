#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
[ "$#" = 1 ] || exit 2
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd);cd "$root"
d=runtime/orchestrator/training/sta005-levy
mkdir "$1";out=$(realpath "$1")
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -icompiler/pueir/kernel/src -outputdir "$out/ghc" -main-is LevyCas -o "$out/cas" "$d/cas/LevyCas.hs" "$d/numeric/Reference.hs"
printf '%s\n' '(levy-path-1-64 (list 1/8 -1/8 1/4) (list 1 3/2 1))' | "$out/cas" > "$out/actual.tsv"
printf '%s\n' '(levy-result (terminal 1/4) (quadratic-variation 3/32) (martingale-transform 3/16) (left-endpoint-sum -1/64) (second-moment 2) (fourth-moment 6) (prefix 0 1/8 0) (authority UNADMITTED))' > "$out/expected.tsv"
cmp "$out/expected.tsv" "$out/actual.tsv"
for input in '(levy-path-1-64 (list) (list))' '(levy-path-1-64 (list 1) (list 1 2))' '(levy-path-1-64 (list bogus) (list 1))' '(levy-path-1-64 (list 1/0) (list 1))' '(commit (list 1))'; do
 rc=0;printf '%s\n' "$input"|"$out/cas" >> "$out/negative.stdout" 2>> "$out/negative.log" || rc=$?
 test "$rc" -ne 0;printf '%s\n' "$rc" >> "$out/negative-exits.tsv"
done
test ! -s "$out/negative.stdout"
printf 'CAS_EXACT_FIXTURE\t1/1\nCAS_NEGATIVE\t5/5\nAUTHORITY\tUNADMITTED\n' > "$out/qualification.tsv"
cat "$out/qualification.tsv"
