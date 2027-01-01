#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/.." && pwd)
out=${1:?fresh output directory required}
mkdir "$out"
out=$(CDPATH= cd -- "$out" && pwd)
cxx=${CXX:-g++}
verify() {
    cd "$root"
    while read -r hash path; do
        test "$(git hash-object "$path")" = "$hash"
        printf '%s %s\n' "$hash" "$path"
    done <<'HASHES'
7388dd82eb23e78bd27c57a5735565d93554e957 original/cpp/include/go_board.hpp
d1eede2b1a762e9ef1ebf78a103514fa5af474ea original/cpp/include/mcts.hpp
c874dd508780bb18fbffdd0b60efa8631c6a6518 original/cpp/src/go_board.cpp
8c68b1399c47fd90eac58c9e049b2088ac77f4f7 original/cpp/src/mcts.cpp
77615dbe4acc4f183c61e01bba288e60993bf766 derivative/repairs.patch
HASHES
}
verify > "$out/before.tsv"
mkdir "$out/derivative"
cp -R "$root/original/cpp/include" "$root/original/cpp/src" "$out/derivative/"
(cd "$out/derivative"; patch --batch --fuzz=0 -p1 < "$root/derivative/repairs.patch") > "$out/patch.log"
"$cxx" --version > "$out/compiler.txt"
d=$out/derivative
build_run() {
    mode=$1; shift
    "$cxx" -std=c++17 -Wall -Wextra -Werror "$@" -I"$d/include" "$d/src/go_board.cpp" "$d/src/mcts.cpp" "$here/experience.cpp" -o "$out/$mode"
    "$out/$mode" "$out/$mode-records.tsv" > "$out/$mode-summary.tsv"
}
build_run opt -O2
build_run san -O0 -g -D_GLIBCXX_ASSERTIONS -fsanitize=undefined,float-divide-by-zero -fno-sanitize-recover=all
cmp "$out/opt-records.tsv" "$out/san-records.tsv"
cmp "$out/opt-summary.tsv" "$out/san-summary.tsv"
"$out/opt" "$out/fresh-records.tsv" > "$out/fresh-summary.tsv"
cmp "$out/opt-records.tsv" "$out/fresh-records.tsv"
cmp "$out/opt-summary.tsv" "$out/fresh-summary.tsv"
cmp "$out/opt-summary.tsv" "$here/summary.tsv"
(cd "$out"; printf '%s  %s\n' 4ed6118dcf11eb39ef397ebf5e37527a7c5f74a68074a80907c8ccde8d463483 opt-records.tsv | sha256sum -c -)
awk -F '\t' 'NR==1 || $17=="COMPLETE"' "$out/opt-records.tsv" > "$out/complete-unadmitted.tsv"
awk -F '\t' 'NR==1 || $17=="TRUNCATED"' "$out/opt-records.tsv" > "$out/truncated-unadmitted.tsv"
test "$(wc -l < "$out/complete-unadmitted.tsv")" -eq 336
test "$(wc -l < "$out/truncated-unadmitted.tsv")" -eq 3
verify > "$out/after.tsv"
cmp "$out/before.tsv" "$out/after.tsv"
(cd "$out"; sha256sum opt-records.tsv opt-summary.tsv complete-unadmitted.tsv truncated-unadmitted.tsv > canonical.sha256)
printf 'AZ-005 PASS; UNADMITTED\n'
