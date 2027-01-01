#!/bin/sh
# SPDX-License-Identifier: MPL-2.0
# Usage: sh replay.sh /path/to/PR50/phase.f90 [--native-only]
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
phase=${1:?supply pinned PR50 phase.f90}
mode=${2:-full}
case "$mode" in full|--native-only) ;; *) exit 2;; esac
test "$(git hash-object "$phase")" = 339ca2ef64314b2436c14e6789b630e21232a0b6
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
sed '/^program check_phase/,$d' "$phase" > "$tmp/phase-module.f90"
cd "$tmp"
gfortran -std=f2018 -O3 phase-module.f90 "$here/lift.f90" -o lift-opt
./lift-opt > native.tsv
gfortran -std=f2018 -O0 -g -fcheck=all -fsanitize=undefined phase-module.f90 "$here/lift.f90" -o lift-check
UBSAN_OPTIONS=halt_on_error=1 ./lift-check > checked.tsv
cmp native.tsv checked.tsv
go run "$here/oracle.go" > oracle.tsv
test "$(tail -n 1 native.tsv)" = 'PASS 5461 11'
test "$(tail -n 1 oracle.tsv)" = 'PASS 5461 9'
sed '$d' native.tsv > native-records.tsv
sed '$d' oracle.tsv > oracle-records.tsv
cmp native-records.tsv oracle-records.tsv
printf '%s  %s\n' 37526f4cf7cebe2edb0bdb5a53eba8bfa96ac1ef193b3c87134e695e8fe47f19 native-records.tsv | sha256sum -c -
if [ "$mode" = full ]; then
    mqs="$here/../mqs"
    test "$(git hash-object "$mqs/native/ExactAnyon.hs")" = 31017fbe038e11bd395d0e76ad96b25b14d5ece9
    test "$(git hash-object "$mqs/original/mqs/haskell/src/MQS/AnyonModel/BraidCompiler.hs")" = 535498222ce19aa879573e649260121c7a251213
    mkdir ghc-out
    ghc -O2 -outputdir ghc-out -i"$mqs/native" -i"$mqs/original/mqs/haskell/src" "$here/ExportExact.hs" -o export-exact
    ./export-exact > haskell-records.tsv
    cmp native-records.tsv haskell-records.tsv
    echo HASKELL_DIRECT_PARITY=PASS
else
    echo HASKELL_DIRECT_PARITY=NOT_RUN
fi
printf '%s\n' 'FORTRAN_GO_COEFFICIENTS=87376/87376' 'FORTRAN_WORD_INVERSES=5461/5461' 'FORTRAN_WEIGHTED_METRICS=5461/5461'
