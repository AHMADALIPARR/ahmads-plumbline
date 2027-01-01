#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Replay the owner-supplied, unchanged MUSE module plus original verification program.
set -eu
export LC_ALL=C UBSAN_OPTIONS=halt_on_error=1
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source="$here/original/muse_f90_kernel.f90"
test "$#" -eq 1 || { echo "usage: replay-muse.sh NEW_OUTPUT_DIRECTORY" >&2; exit 2; }
test "$(git hash-object "$source")" = 71d65d60d1b7b53f7de17ad446ab694cd8b41f8d
printf '%s  %s\n' cd84646c92e18cd0af9e83dd2ddb92ebe241f8ff2b132b72aa85083493a48202 "$source" | sha256sum -c -
mkdir "$1"
out=$(realpath "$1")
fc=${FC:-gfortran}
"$fc" --version > "$out/compiler.version"
for lane in checked optimized; do
    mkdir "$out/$lane"
    (
        cd "$out/$lane"
        if [ "$lane" = checked ]; then
            set -- -O0 -g -fcheck=all -fsanitize=undefined -ffpe-trap=invalid,zero,overflow
        else
            set -- -O3
        fi
        "$fc" -std=f2018 -Wall -Wextra "$@" "$source" -o muse > compile.log 2>&1
        printf 'COMPILE_EXIT\t0\n' > status.tsv
        ./muse > stdout.txt 2> stderr.txt
        printf 'RUN_EXIT\t0\n' >> status.tsv
        grep -Fx ' PASS muse_f90_verify residual within 1.0d-12' stdout.txt
    )
done
cmp "$out/checked/stdout.txt" "$out/optimized/stdout.txt"
printf 'SOURCE_BYTES\t10141\nSOURCE_LINES\t278\nCHECKED_COMPILE\t0\nCHECKED_RUN\t0\nOPTIMIZED_COMPILE\t0\nOPTIMIZED_RUN\t0\nSTDOUT_PARITY\tPASS\n' > "$out/qualification.tsv"
(cd "$out"; sha256sum checked/stdout.txt optimized/stdout.txt qualification.tsv > replay.sha256)
cat "$out/qualification.tsv"
