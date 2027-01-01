#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
[ "$#" = 1 ] || exit 2
mkdir "$1";out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=research/oneiric/parrmath/portable
"${GHC:-ghc}" -O2 -Wall -hide-all-packages -package base -icompiler/pueir/kernel/src -outputdir "$out/build" -main-is ParrSymbolic.main -o "$out/symbolic" "$d/ParrSymbolic.hs" kernel/calculus/vanishing/Reference.hs > "$out/compile.log" 2>&1
"${Z3:-z3}" --version > "$out/z3-version.log"
# Existing PUEIR exact and conditional certificate classes.
cat > "$out/pueir-input.tsv" <<'CASES'
IDENTICALLY_ZERO	(vanish (sub (pow (+ x 2) 2) (+ (+ (pow x 2) (* 4 x)) 4)))
NOT_IDENTICALLY_ZERO	(vanish (sub (pow x 2) 1))
CONDITIONAL_IDENTITY	(cert (target (sub (pow x 2) 1)) (generators (sub x 1)) (quotients (+ x 1)) (remainder 0) (verdict 1))
INVALID_CERTIFICATE	(cert (target (sub (pow x 2) 1)) (generators (sub x 1)) (quotients (+ x 2)) (remainder 0) (verdict 1))
UNKNOWN	(vanish (sin x))
UNKNOWN	(vanish (pow x 99))
CASES
tab=$(printf '\t')
while IFS="$tab" read -r expected query;do
 result=$(printf '%s\n' "$query"|"$out/symbolic" pueir)
 test "$result" = "$(printf '%s\tUNADMITTED' "$expected")"
 printf '%s\n' "$result" >> "$out/pueir-results.tsv"
done < "$out/pueir-input.tsv"
# Real polynomial feasibility: identities and endpoint constraints, not physical states.
cat > "$out/z3-input.tsv" <<'CASES'
identity_two	IDENTITY_VERIFIED	(identity (vars x y) (pow (+ x y) 2) (+ (+ (* x x) (* 2 (* x y))) (* y y)))
refuted	COUNTEREXAMPLE_EXISTS	(identity (vars x) (* x x) x)
rational	IDENTITY_VERIFIED	(identity (vars x) (* 1/2 (* 2 x)) x)
feasible	FEASIBLE	(feasible (vars x y) (eq (* x (sub x 1)) 0) (eq (* y (sub y 1)) 0) (eq x 1) (eq y (sub 1 x)))
inconsistent	INFEASIBLE	(feasible (vars x y) (eq x 1) (eq y 1) (eq y (sub 1 x)))
nonlinear_empty	INFEASIBLE	(feasible (vars x) (eq (+ (* x x) 1) 0))
unknown_trig	UNKNOWN	(identity (vars x) (sin x) 0)
unknown_function	UNKNOWN	(identity (vars x) (/ x x) 1)
unknown_variable	UNKNOWN	(identity (vars xyz) xyz 0)
unknown_exponent	UNKNOWN	(identity (vars x) (pow x 99) x)
CASES
while IFS="$tab" read -r id expected query;do
 printf '%s\n' "$query" > "$out/$id.sexp"
 result=$(sh "$d/solve.sh" "$out/symbolic" "$out/$id.sexp" "$out/$id")
 test "$result" = "$(printf '%s\tUNADMITTED' "$expected")"
 printf '%s\t%s\n' "$id" "$result" >> "$out/z3-results.tsv"
done < "$out/z3-input.tsv"
head -c 4097 /dev/zero | tr "\000" "x" > "$out/oversized.sexp"
result=$(sh "$d/solve.sh" "$out/symbolic" "$out/oversized.sexp" "$out/oversized");test "$result" = "$(printf "UNKNOWN\tUNADMITTED")"
printf "oversized\t%s\n" "$result" >> "$out/z3-results.tsv"
result=$(Z3=/nonexistent/parr-z3 sh "$d/solve.sh" "$out/symbolic" "$out/identity_two.sexp" "$out/missing-solver");test "$result" = "$(printf "UNKNOWN\tUNADMITTED")"
printf "missing_solver\t%s\n" "$result" >> "$out/z3-results.tsv"
printf 'PUEIR_CASES\t6/6\nZ3_CASES\t12/12\nUNSUPPORTED_SYMBOLIC\tUNKNOWN\nAUTHORITY\tUNADMITTED\n' > "$out/qualification.tsv"
(cd "$out";sha256sum pueir-results.tsv z3-results.tsv qualification.tsv > replay.sha256)
cat "$out/qualification.tsv"
