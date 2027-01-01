#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 2 ] || { echo 'usage: replay.sh NATIVE_RECORDS_TSV NEW_OUTPUT' >&2; exit 2; }
raw=$(realpath "$1"); mkdir "$2"; out=$(realpath "$2")
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd); game=$(CDPATH= cd -- "$here/../.." && pwd); root=$(CDPATH= cd -- "$game/../.." && pwd)
go=${GO:-go}; cxx=${CXX:-g++}; h(){ sha256sum "$1"|cut -d' ' -f1; }
cd "$game"
while read -r blob path; do
 test "$(git hash-object "$path")" = "$blob"
 printf '%s  %s\n' "$(h "$path")" "$path"
done > "$out/native-sources.sha256" <<'HASHES'
7388dd82eb23e78bd27c57a5735565d93554e957 original/cpp/include/go_board.hpp
d1eede2b1a762e9ef1ebf78a103514fa5af474ea original/cpp/include/mcts.hpp
c874dd508780bb18fbffdd0b60efa8631c6a6518 original/cpp/src/go_board.cpp
8c68b1399c47fd90eac58c9e049b2088ac77f4f7 original/cpp/src/mcts.cpp
77615dbe4acc4f183c61e01bba288e60993bf766 derivative/repairs.patch
42788f0ca3dee26985272f14c20e84680a60051a experience/experience.cpp
ad705692ee5917bf6d53a57fc7086d1ac2063de2 experience/canonical.sha256
HASHES
printf '%s  corpus\n' "$(h "$raw")" >> "$out/native-sources.sha256"
cppsrc=$(h "$out/native-sources.sha256"); gosrc=$(h "$here/verify.go"); negsrc=$(h "$here/replay.sh")
mkdir "$out/derivative"; cp -R original/cpp/include original/cpp/src "$out/derivative/"
(cd "$out/derivative"; patch --batch --fuzz=0 -p1 < "$game/derivative/repairs.patch") > "$out/patch.log"
for mode in opt san; do
 case $mode in opt) set -- -O2;; san) set -- -O0 -g -D_GLIBCXX_ASSERTIONS -fsanitize=undefined,float-divide-by-zero -fno-sanitize-recover=all;; esac
 "$cxx" -std=c++17 -Wall -Wextra -Werror "$@" -I"$out/derivative/include" "$out/derivative/src/go_board.cpp" "$here/native/history.cpp" -o "$out/history-$mode"
 "$out/history-$mode" > "$out/history-$mode.tsv"
done
cmp "$out/history-opt.tsv" "$out/history-san.tsv"
cd "$here"
AZ005_RAW="$raw" GO111MODULE=off "$go" test -count=1 -v . > "$out/verify-tests.log"
GO111MODULE=off "$go" vet . > "$out/verify-vet.log" 2>&1
GO111MODULE=off "$go" build -o "$out/verify" .
"$out/verify" "$raw" "$out/projection" "$cppsrc" "$gosrc"
cd "$root/compiler/pueir/kernel/go"
"$go" test -count=1 ./... > "$out/pueir-tests.log"; "$go" vet ./... > "$out/pueir-vet.log" 2>&1
"$go" build -o "$out/pueir" .
cd "$out"
printf 'AZ_CPP\t%s\nAZ_GO\t%s\nAZ_NEGATIVE\t%s\n' "$cppsrc" "$gosrc" "$negsrc" > sources.tsv
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(h sources.tsv)" "$(h projection/reference.tsv)" > policy.tsv
# Intentionally false value is a separate synthetic counterexample, not an observed game row.
cat projection/candidates.tsv > candidates.tsv
awk -F '\t' -v OFS='\t' -v s="$negsrc" 'NR==1{sub(/^1,/,"-1,",$6);$10="AZ_NEGATIVE";$11=s;print;exit}' projection/candidates.tsv >> candidates.tsv
"$out/pueir" --tensor-admit policy.tsv "$(h policy.tsv)" sources.tsv projection/reference.tsv candidates.tsv admitted > admit.log
"$out/pueir" --tensor-check policy.tsv "$(h policy.tsv)" sources.tsv projection/reference.tsv admitted/positive.bin admitted/counterexamples.bin > readback.tsv
for pair in 'POSITIVE 335' 'COUNTEREXAMPLES 1' 'DUPLICATE 0' 'MALFORMED 0' 'UNAUTHORIZED 0' 'UNQUALIFIED 0';do set -- $pair;grep -Fx "$(printf '%s\t%s' "$1" "$2")" admitted/admission.tsv;done
for pair in 'STREAM_1_VERIFIED 335' 'STREAM_2_VERIFIED 1';do set -- $pair;grep -Fx "$(printf '%s\t%s' "$1" "$2")" readback.tsv;done
# A byte alteration in the actual canonical stream must fail readback.
cp admitted/positive.bin tampered.bin; printf '\000' | dd of=tampered.bin bs=1 seek=8 conv=notrunc status=none
if cmp -s admitted/positive.bin tampered.bin; then printf '\377' | dd of=tampered.bin bs=1 seek=8 conv=notrunc status=none; fi
if "$out/pueir" --tensor-check policy.tsv "$(h policy.tsv)" sources.tsv projection/reference.tsv tampered.bin admitted/counterexamples.bin > tampered.log 2>&1; then echo 'tampered frame accepted' >&2; exit 1; fi
cat projection/summary.tsv history-opt.tsv > qualification.tsv
printf 'serialized_semantic_negative_controls\t22/22\ncoherent_policy_anchor_rejection\t1/1\ngo_positive\t335\ngo_counterexamples\t1\ngo_readback\t336/336\ncorrupted_stream_rejected\t1/1\npueir_go_test_exit\t0\npueir_go_vet_exit\t0\nworld_ticks_committed\t0\n' >> qualification.tsv
sha256sum native-sources.sha256 projection/candidates.tsv projection/reference.tsv projection/quarantine.tsv projection/summary.tsv sources.tsv policy.tsv candidates.tsv admitted/positive.bin admitted/counterexamples.bin admitted/qualified.tsv admitted/mismatches.tsv admitted/admission.tsv readback.tsv history-opt.tsv qualification.tsv > canonical.sha256
cat qualification.tsv
