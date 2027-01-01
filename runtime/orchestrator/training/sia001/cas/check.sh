#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SnapKitty-Opaque-1.0
set -eu
[ "$#" = 1 ] || exit 2
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd); cd "$root"
d=runtime/orchestrator/training/sia001
mkdir "$1"; out=$(realpath "$1")
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -i"$d/numeric" -icompiler/pueir/kernel/src -outputdir "$out/ghc" -o "$out/cas" "$d/cas/InformationCas.hs"
{
  printf '%s\n' '(scalar-projection-parity 3 (list 3 3 3))' | "$out/cas"
  printf '%s\n' '(scalar-projection-parity 2 (list 3 3 3))' | "$out/cas"
  printf '%s\n' '(quadratic-ring-multiply 2462 -1 (list 2 0) (list 1231 0))' | "$out/cas"
  printf '%s\n' '(quadratic-ring-multiply 2147483647 -1 (list 2147483646 2147483646) (list 2147483646 2147483646))' | "$out/cas"
} > "$out/exact.tsv"
cat > "$out/expected.tsv" <<'RESULT'
(information-result (arithmetic EXACT) (before 1) (after 1) (preserved #t) (authority UNADMITTED))
(information-result (arithmetic EXACT) (before 1) (after 0) (preserved #f) (authority UNADMITTED))
(information-result (arithmetic EXACT) (residue 0 0) (authority UNADMITTED))
(information-result (arithmetic EXACT) (residue 0 2) (authority UNADMITTED))
RESULT
cmp "$out/exact.tsv" "$out/expected.tsv"
{
  printf '%s\n' '(entropy-bits (list 0 1))' | "$out/cas"
  printf '%s\n' '(joint-mi-bits-2x2 (list 1/4 1/4 1/4 1/4))' | "$out/cas"
  printf '%s\n' '(joint-mi-bits-2x2 (list 3/8 1/8 1/8 3/8))' | "$out/cas"
} > "$out/numeric.tsv"
awk -F'"' 'NR==1 && ($2+0)!=0{exit 1}NR==2&&($2+0)!=0{exit 1}NR==3&&(($2+0)-0.188721875540867>1e-12||0.188721875540867-($2+0)>1e-12){exit 1}END{if(NR!=3)exit 1}' "$out/numeric.tsv"
for input in '(scalar-projection-parity -1 (list 1))' '(scalar-projection-parity 1 (list))' '(quadratic-ring-multiply 0 -1 (list 1 0) (list 1 1))' '(entropy-bits (list 1 1))' '(kl-bits (list 1 0) (list 0 1))' '(joint-mi-bits-2x2 (list 1/2 1/2))' '(commit (list 1))'; do
  rc=0; printf '%s\n' "$input" | "$out/cas" >> "$out/negative.stdout" 2>> "$out/negative.log" || rc=$?
  test "$rc" -ne 0; printf '%s\n' "$rc" >> "$out/negative-exits.tsv"
done
test ! -s "$out/negative.stdout"
printf 'CAS_EXACT\t4/4\nCAS_NUMERIC\t3/3\nCAS_NEGATIVE\t7/7\nAUTHORITY\tUNADMITTED\n' > "$out/qualification.tsv"
cat "$out/qualification.tsv"
