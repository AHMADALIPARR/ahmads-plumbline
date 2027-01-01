#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
[ "$#" = 2 ] || { echo 'usage: check.sh ORIGINAL_R_FILE NEW_OUTPUT_DIRECTORY' >&2; exit 2; }
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
orig=$(realpath "$1")
out=$(realpath -m "$2")
[ ! -e "$out" ] || exit 2
printf '%s  %s\n' 34d0386bafe70d271f17b977d45fdd3035795f5e90d6e4d227547806f48b05dc "$orig" | sha256sum -c -
r=${R_BIN:-R}; ghc=${GHC:-ghc}; fc=${FC:-gfortran}
: "${DEX:?qualified native Dex executable required}" "${DEX_ROOT:?pinned Dex source required}" "${DEX_SHA256:?qualified Dex hash required}" "${DEX_UPSTREAM_MANIFEST:?pinned source manifest required}" "${DEX_CACHE_SEED:?compatible prelude cache required}"
"$r" --vanilla --slave -f "$here/fixtures.R" --args "$out"
"$r" --version >"$out/r-version.log"
"$ghc" --version >"$out/ghc-version.log"
"$fc" --version >"$out/fortran-version.log"
"$r" --vanilla --slave -f "$here/run-original.R" --args "$out" "$orig" >"$out/original-r.log" 2>"$out/original-r.err"; printf '0\n' >"$out/original-r.exit"
"$r" --vanilla --slave -f "$here/reference.R" --args "$out" >"$out/r-reference.log"; printf '0\n' >"$out/r-reference.exit"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$out/ghc" -o "$out/reference" "$here/Reference.hs" >"$out/ghc-build.log" 2>&1; printf '0\n' >"$out/ghc-build.exit"
# FC_SETUP_FLAGS accommodates relocatable official package paths (e.g. -B/-L).
# Intentional word splitting of explicitly supplied compiler flags.
# shellcheck disable=SC2086
"$fc" ${FC_SETUP_FLAGS:-} -std=f2018 -O2 -Wall -Wextra -Werror -fcheck=all -o "$out/fortran" "$here/FortranReference.f90" >"$out/fortran-build.log" 2>&1; printf '0\n' >"$out/fortran-build.exit"
printf '%s  %s\n' "$DEX_SHA256" "$DEX" | sha256sum -c -
printf '%s  %s\n' 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d "$DEX_ROOT/src/lib/dexrt.bc" | sha256sum -c -
(cd "$DEX_ROOT" && sha256sum -c "$DEX_UPSTREAM_MANIFEST") >"$out/dex-source-check.log"
export dex_datadir="$DEX_ROOT" DEX_ALLOW_CONTRACTIONS=0 LC_ALL=C.UTF-8
mkdir "$out/cache"; cp -R "$DEX_CACHE_SEED/dex" "$out/cache/"
export XDG_CACHE_HOME="$out/cache"
printf 'scope\tbackend\tkind\tvalues\tmax_abs\tmax_scaled\n' >"$out/qualification.tsv"
compare() {
 scope=$1; backend=$2; kind=$3; delim=$4; keys=$5; tol=$6; ref=$7; candidate=$8
 values=$(awk -v fs="$delim" -v keys="$keys" -v tol="$tol" -f "$here/compare.awk" "$ref" "$candidate")
 printf '%s\t%s\t%s\t%s\n' "$scope" "$backend" "$kind" "$values" >>"$out/qualification.tsv"
}
awk -f "$here/check-original.awk" "$out/summary-r.tsv" "$out/original-r.log" >"$out/original-rounded-count.tsv"
for prefix in bounded out; do
 if [ "$prefix" = bounded ]; then n=16; k=16; t=0.25; else n=128; k=64; t=1.0; fi
 "$out/reference" "$out" "$prefix" "$n" "$k"
 printf '0\n' >"$out/$prefix-haskell.exit"
 "$out/fortran" "$out" "$prefix" "$n" "$k"
 printf '0\n' >"$out/$prefix-fortran.exit"
 for backend in hs fortran; do
  compare "$prefix" "$backend" paths tab 2 1e-12 "$out/$prefix-paths-r.tsv" "$out/$prefix-paths-$backend.tsv"
  compare "$prefix" "$backend" summary tab 1 1e-12 "$out/$prefix-summary-r.tsv" "$out/$prefix-summary-$backend.tsv"
 done
 sh "$here/build-dex.sh" "$out/$prefix/brownian_dW.csv" "$n" "$k" "$t" "$out/$prefix.dx"
 rc=0
 timeout "${DEX_TIMEOUT:-420}" "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$out/$prefix.dx" >"$out/$prefix-native.log" 2>"$out/$prefix-native.err" || rc=$?
 printf '%s\n' "$rc" >"$out/$prefix-dex.exit"
 [ "$rc" = 0 ] || exit 1
 # A zero compiler exit does not mean successful execution.
 if grep -Ei 'parse error|type error|compiler error|name error|not in scope|^error|^>.*error' "$out/$prefix-native.log" "$out/$prefix-native.err"; then exit 1; fi
 awk -v n="$n" -v k="$k" -v paths="$out/$prefix-paths-dex.tsv" -v summary="$out/$prefix-summary-dex.tsv" -v matched="$out/$prefix-matched-dex.csv" -v mismatch="$out/$prefix-mismatch-dex.csv" -v dy="$out/$prefix-dY-dex.csv" -f "$here/read-dex.awk" "$out/$prefix-native.log"
 # Float64 computations but native Dex's decimal display has ~7 sig digits.
 compare "$prefix" dex paths tab 2 5e-7 "$out/$prefix-paths-r.tsv" "$out/$prefix-paths-dex.tsv"
 compare "$prefix" dex summary tab 1 5e-7 "$out/$prefix-summary-r.tsv" "$out/$prefix-summary-dex.tsv"
 for tag in matched mismatch; do
  compare "$prefix" dex "$tag-innovation" comma 0 5e-7 "$out/$prefix/${tag}_dW.csv" "$out/$prefix-$tag-dex.csv"
 done
 compare "$prefix" dex observation comma 0 5e-7 "$out/$prefix/dY.csv" "$out/$prefix-dY-dex.csv"
done
(cd "$out" && find out bounded -type f -print | sort | xargs sha256sum) >"$out/fixture.sha256"
(cd "$out" && find . -maxdepth 1 -type f \( -name '*-summary-*.tsv' -o -name '*-paths-*.tsv' -o -name '*-dex.csv' -o -name '*.dx' -o -name 'fixture.sha256' -o -name 'qualification.tsv' -o -name 'original-r.log' -o -name 'original-r.err' -o -name 'original-rounded-count.tsv' \) -print | sort | xargs sha256sum) >"$out/replay.sha256"
cat "$out/qualification.tsv"
