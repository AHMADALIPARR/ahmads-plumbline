#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
case ${2:-008} in
    008) suite=$here ;;
    009) suite=$here/../plumbline-009 ;;
    *) exit 2 ;;
esac
root=$(CDPATH= cd -- "$here/../.." && pwd)
out=${1:?usage: check.sh NEW-OUTPUT-DIR}
mkdir "$out"
out=$(CDPATH= cd -- "$out" && pwd)
cd "$root"
sha256sum -c "$here/source.sha256" >/dev/null
SBCL=${SBCL:-sbcl}
export SBCL
# Rebuild the previously merged native world and validate its original replay.
sh research/plumbline-007/check.sh "$out/007" > "$out/007.log" 2>&1
sh research/plumbline-007/check-records.sh "$out/007" >> "$out/007.log" 2>&1
cp "$here/source.sha256" "$out/source.sha256"
cp "$suite/prefix.sexp" "$out/prefix.sexp"
cp "$suite/fresh.sexp" "$out/fresh.sexp"
cp "$suite/continuation.sexp" "$out/continuation.sexp"
cat "$out/fresh.sexp" "$out/continuation.sexp" > "$out/suffix.sexp"
cat "$out/prefix.sexp" "$out/suffix.sexp" > "$out/commands.sexp"
awk -v s0="$(cat "$suite/expected-state0.sexp")" -v s1="$(cat "$suite/expected-state1.sexp")"     '{if ($0=="STATE0") print s0; else if ($0=="STATE1") print s1; else print}'     "$suite/expected-values.txt" > "$out/expected-values.txt"
paste "$out/commands.sexp" "$out/expected-values.txt" > "$out/expected.tsv"
# Independent uninterrupted execution, starting with the same trusted world.
"$SBCL" --script "$here/kernel.lisp" full "$out/prefix.sexp" "$out/suffix.sexp" > "$out/lisp-full.tsv"
export PLUMBLINE_KERNEL="$here/kernel.st" PLUMBLINE_PREFIX="$out/prefix.sexp"
export PLUMBLINE_FRESH="$out/suffix.sexp" PLUMBLINE_MODE=full
gst -I "$out/007/smalltalk/symbolic-user.im" -f "$here/start.st" </dev/null > "$out/st-full.tsv" 2>&1
cmp "$out/expected.tsv" "$out/lisp-full.tsv"
cmp "$out/expected.tsv" "$out/st-full.tsv"
# Save both worlds after definitions, before evaluation of fresh input.
"$SBCL" --script "$here/kernel.lisp" save "$out/prefix.sexp" "$out/lisp0.core" > "$out/lisp-prefix.tsv"
export PLUMBLINE_MODE=save PLUMBLINE_IMAGE="$out/st0.im"
gst -I "$out/007/smalltalk/symbolic-user.im" -f "$here/start.st" </dev/null > "$out/st-prefix.tsv" 2>&1
cmp "$out/lisp-prefix.tsv" "$out/st-prefix.tsv"
(cd "$out"; sha256sum lisp0.core st0.im source.sha256 prefix.sexp fresh.sexp continuation.sexp > checkpoint0.sha256)
# Independently anchor then restore. No Lisp or Smalltalk evaluator source reload.
restore_lisp() {
    image=$1; manifest=$2; input=$3; shift 3
    (cd "$out"; sha256sum -c "$manifest" >/dev/null) || return 1
    "$SBCL" --noinform --core "$out/$image" "$input" "$@"
}
restore_st() {
    image=$1; manifest=$2; input=$3
    (cd "$out"; sha256sum -c "$manifest" >/dev/null) || return 1
    PLUMBLINE_FRESH="$input" gst -I "$out/$image" -f "$here/restore.st" </dev/null
}
unset PLUMBLINE_KERNEL
restore_lisp lisp0.core checkpoint0.sha256 "$out/fresh.sexp" "$out/lisp1.core" > "$out/lisp-fresh.tsv"
PLUMBLINE_MODE=save PLUMBLINE_IMAGE="$out/st1.im" restore_st st0.im checkpoint0.sha256 "$out/fresh.sexp" > "$out/st-fresh.tsv" 2>&1
cmp "$out/lisp-fresh.tsv" "$out/st-fresh.tsv"
(cd "$out"; sha256sum lisp1.core st1.im source.sha256 fresh.sexp continuation.sexp > checkpoint1.sha256)
restore_lisp lisp1.core checkpoint1.sha256 "$out/continuation.sexp" > "$out/lisp-continued.tsv"
PLUMBLINE_MODE=full restore_st st1.im checkpoint1.sha256 "$out/continuation.sexp" > "$out/st-continued.tsv" 2>&1
cmp "$out/lisp-continued.tsv" "$out/st-continued.tsv"
cat "$out/lisp-prefix.tsv" "$out/lisp-fresh.tsv" "$out/lisp-continued.tsv" > "$out/lisp-restored.tsv"
cat "$out/st-prefix.tsv" "$out/st-fresh.tsv" "$out/st-continued.tsv" > "$out/st-restored.tsv"
cmp "$out/expected.tsv" "$out/lisp-restored.tsv"
cmp "$out/expected.tsv" "$out/st-restored.tsv"
# Exact scalar grid: native PUEIR evaluator is an independent reference.
: > "$out/arithmetic.sexp"
: > "$out/arithmetic-expected.tsv"
for a in -5 -4 -3 -2 -1 0 1 2 3 4 5; do
    for b in -5 -4 -3 -2 -1 0 1 2 3 4 5; do
        for op in add mul div; do
            case "$op" in add) symbol=+;; mul) symbol='*';; div) symbol=/; [ "$b" -ne 0 ] || continue;; esac
            query="(eval ($op $a $b))"
            value=$("$out/007/math" "($symbol $a $b)")
            printf '%s\n' "$query" >> "$out/arithmetic.sexp"
            printf '%s\tvalue %s\n' "$query" "$value" >> "$out/arithmetic-expected.tsv"
        done
    done
done
restore_lisp lisp1.core checkpoint1.sha256 "$out/arithmetic.sexp" > "$out/lisp-arithmetic.tsv"
PLUMBLINE_MODE=full restore_st st1.im checkpoint1.sha256 "$out/arithmetic.sexp" > "$out/st-arithmetic.tsv" 2>&1
cmp "$out/arithmetic-expected.tsv" "$out/lisp-arithmetic.tsv"
cmp "$out/arithmetic-expected.tsv" "$out/st-arithmetic.tsv"
# Fail closed before evaluating a tampered image or input.
for asset in lisp1.core st1.im continuation.sexp; do
    cp "$out/$asset" "$out/saved-asset"
    printf 'tamper' >> "$out/$asset"
    case "$asset" in
        lisp1.core|continuation.sexp) if restore_lisp lisp1.core checkpoint1.sha256 "$out/continuation.sexp" > "$out/tamper-$asset.log" 2>&1; then exit 1; fi;;
        st1.im) if PLUMBLINE_MODE=full restore_st st1.im checkpoint1.sha256 "$out/continuation.sexp" > "$out/tamper-$asset.log" 2>&1; then exit 1; fi;;
    esac
    ! grep '^(' "$out/tamper-$asset.log"
    mv "$out/saved-asset" "$out/$asset"
done
(cd "$out"; sha256sum -c checkpoint0.sha256; sha256sum -c checkpoint1.sha256)
sha256sum -c "$here/source.sha256" >/dev/null
printf 'SYMBOLIC_RECORDS=%s\n' "$(wc -l < "$out/lisp-restored.tsv")"
printf 'FRESH_AFTER_FIRST_RESTORE=%s\n' "$(wc -l < "$out/lisp-fresh.tsv")"
printf 'FRESH_AFTER_SECOND_RESTORE=%s\n' "$(wc -l < "$out/lisp-continued.tsv")"
printf 'PUEIR_EXACT_ARITHMETIC=%s\n' "$(wc -l < "$out/arithmetic-expected.tsv")"
printf 'REJECTIONS=%s\n' "$(grep -c "$(printf '\treject$')" "$out/lisp-restored.tsv")"
printf 'FUEL_LIMITS=%s\n' "$(grep -c "$(printf '\tlimit$')" "$out/lisp-restored.tsv")"
printf 'AUTHORITY_CHECKS=%s\n' "$(grep -c "$(printf '\tunadmitted$')" "$out/lisp-restored.tsv")"
printf 'TAMPER_REJECT=3/3\nAUTHORITY_ADMISSIONS=0\n'
