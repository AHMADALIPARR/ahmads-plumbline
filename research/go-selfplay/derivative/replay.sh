#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/.." && pwd)
out=${1:?new output directory required}
mkdir "$out"
out=$(CDPATH= cd -- "$out" && pwd)
cxx=${CXX:-g++}
src=$root/original/cpp
verify() {
    while read -r digest path; do
        test "$(git hash-object "$src/$path")" = "$digest"
        printf '%s %s\n' "$digest" "$path"
    done <<'HASHES'
7388dd82eb23e78bd27c57a5735565d93554e957 include/go_board.hpp
d1eede2b1a762e9ef1ebf78a103514fa5af474ea include/mcts.hpp
c874dd508780bb18fbffdd0b60efa8631c6a6518 src/go_board.cpp
8c68b1399c47fd90eac58c9e049b2088ac77f4f7 src/mcts.cpp
c01f4e2b2e5b23901b1567b596d78e9ce916ff78 src/test_go_board.cpp
HASHES
}
verify > "$out/original-before.tsv"
mkdir "$out/derivative"
cp -R "$src/include" "$src/src" "$out/derivative/"
(cd "$out/derivative"; patch --batch --fuzz=0 -p1 < "$here/repairs.patch") > "$out/patch.log"
"$cxx" --version > "$out/compiler.txt"
d=$out/derivative
build_run() {
    mode=$1; shift
    "$cxx" -std=c++17 -Wall -Wextra -Werror "$@" -I"$d/include" "$d/src/go_board.cpp" "$d/src/mcts.cpp" "$here/qualify.cpp" -o "$out/$mode-qualify"
    "$out/$mode-qualify" > "$out/$mode.tsv"
    "$cxx" -std=c++17 -Wall -Wextra -Werror "$@" -I"$d/include" "$d/src/go_board.cpp" "$d/src/mcts.cpp" "$d/src/test_go_board.cpp" -o "$out/$mode-test"
    "$out/$mode-test" > "$out/$mode-test.txt"
}
build_run opt -O2
build_run san -O0 -g -D_GLIBCXX_ASSERTIONS -fsanitize=undefined,float-divide-by-zero -fno-sanitize-recover=all
cmp "$out/opt.tsv" "$out/san.tsv"
cmp "$out/opt-test.txt" "$out/san-test.txt"
cmp "$out/opt.tsv" "$here/qualification.tsv"
verify > "$out/original-after.tsv"
cmp "$out/original-before.tsv" "$out/original-after.tsv"
printf 'AZ-DERIVATIVE-PASS; UNADMITTED\n'
