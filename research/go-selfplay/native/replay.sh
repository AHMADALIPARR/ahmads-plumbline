#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
out=${1:?new output directory required}
mkdir "$out"
out=$(CDPATH= cd -- "$out" && pwd)
cd "$root"
cxx=${CXX:-g++}
cpu=${AZ_CPU:-0}
src=original/cpp
verify_original() {
    tail -n +2 source.tsv | while IFS="$(printf '\t')" read -r commit digest path; do
        test "$commit" = 2aebb4d66aad1f4aa0d8ae1925408a8ab353428b
        test "$(git hash-object "original/$path")" = "$digest"
        printf '%s\t%s\n' "$digest" "$path"
    done
}
verify_original > "$out/original-before.tsv"
test "$(wc -l < "$out/original-before.tsv")" -eq 21
"$cxx" --version > "$out/compiler.txt"
{ uname -smr; grep -m1 'model name' /proc/cpuinfo || :; printf 'cpu=%s\n' "$cpu"; } > "$out/platform.txt"
build_run() {
    mode=$1
    shift
    for program in az_test az_selfplay qualify; do
        case "$program" in
            az_test) entry=$src/src/test_go_board.cpp ;;
            az_selfplay) entry=$src/src/selfplay_main.cpp ;;
            qualify) entry=native/qualify.cpp ;;
        esac
        "$cxx" -std=c++17 -Wall -Wextra -Werror "$@" -I"$src/include" \
            "$src/src/go_board.cpp" "$src/src/mcts.cpp" "$entry" -o "$out/$mode-$program"
        printf '%s\t%s\t0\n' "$mode" "$program" >> "$out/compile.tsv"
    done
    taskset -c "$cpu" "$out/$mode-az_test" > "$out/$mode-test.txt"
    taskset -c "$cpu" "$out/$mode-az_selfplay" 5 30 3 > "$out/$mode-selfplay.txt"
    sed -E 's/ \([0-9.eE+-]+ ms\)//' "$out/$mode-selfplay.txt" > "$out/$mode-selfplay.canonical"
    taskset -c "$cpu" "$out/$mode-qualify" > "$out/$mode-qualification.tsv"
    printf '%s\t%s\t0\n' "$mode" az_test "$mode" az_selfplay "$mode" qualify >> "$out/run.tsv"
}
build_run checked -O0 -g -D_GLIBCXX_ASSERTIONS -fsanitize=undefined -fno-sanitize-recover=all
build_run optimized -O2
cmp "$out/checked-test.txt" "$out/optimized-test.txt"
cmp "$out/checked-selfplay.canonical" "$out/optimized-selfplay.canonical"
cmp "$out/checked-qualification.tsv" "$out/optimized-qualification.tsv"
taskset -c "$cpu" "$out/optimized-qualify" --timed > "$out/timing.tsv"

# Extra sanitizer intentionally observes the original no-legal-actions division.
"$cxx" -std=c++17 -O2 -Wall -Wextra -Werror -fsanitize=float-divide-by-zero -fno-sanitize-recover=all \
    -I"$src/include" "$src/src/go_board.cpp" "$src/src/mcts.cpp" native/qualify.cpp -o "$out/float-check"
set +e
taskset -c "$cpu" "$out/float-check" > "$out/float-check.stdout" 2> "$out/float-check.stderr"
code=$?
set -e
test "$code" -ne 0
grep -F 'division by zero' "$out/float-check.stderr" >/dev/null
printf 'FLOAT_DIVIDE_BY_ZERO_EXIT\t%s\n' "$code" > "$out/negative.tsv"
verify_original > "$out/original-after.tsv"
cmp "$out/original-before.tsv" "$out/original-after.tsv"
(cd "$out"; sha256sum optimized-test.txt optimized-selfplay.canonical optimized-qualification.tsv original-after.tsv negative.tsv > canonical.sha256)
printf 'AZ-NATIVE-PASS (scoped checks; original negatives retained)\n'
