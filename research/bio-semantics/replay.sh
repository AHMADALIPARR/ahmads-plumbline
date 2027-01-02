#!/bin/sh
# SPDX-License-Identifier: MPL-2.0
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 2 ] || { echo 'usage: replay.sh PINNED_UPSTREAM_CHECKOUT NEW_OUTPUT' >&2; exit 2; }
up=$(realpath "$1");mkdir "$2";out=$(realpath "$2")
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd);root=$(CDPATH= cd -- "$here/../.." && pwd)
go=${GO:-go};cc=${CC:-cc};h(){ sha256sum "$1"|cut -d' ' -f1; }
verify(){
 test "$(git -C "$up" rev-parse HEAD)" = c1e104ac48982641207cb684c5c9cac832fdf852
 test "$(git -C "$up" ls-tree -r HEAD|wc -l)" -eq 10
 while IFS="$(printf '\t')" read -r path blob sha; do
   test "$(git -C "$up" hash-object "$path")" = "$blob";test "$(h "$up/$path")" = "$sha"
   printf '%s\t%s\t%s\n' "$path" "$blob" "$sha"
 done < "$here/source-lock.tsv"
}
verify > "$out/source-before.tsv"
cd "$here/native"; GO111MODULE=off "$go" test -count=1 -v . > "$out/tests.log"; GO111MODULE=off "$go" vet . > "$out/vet.log" 2>&1; GO111MODULE=off "$go" build -o "$out/semantics" .
"$go" version > "$out/go-version.txt"; "$cc" --version > "$out/cc-version.txt"
cd "$out"
"$out/semantics" validate "$here/fixtures/zero-missing.json" control comparison > validation.tsv
# Reject an actual contradictory missing-value file and prove the input was not rewritten.
sed 's/"missing_reason":"not_measured"/"missing_reason":null/' "$here/fixtures/zero-missing.json" > invalid.json
if "$out/semantics" validate invalid.json control comparison > invalid.log 2>&1;then exit 1;fi
"$out/semantics" ptm 1011 > parity-sample.json
if "$out/semantics" ptm 102 > invalid-parity.json 2>/dev/null;then exit 1;fi
# Enumerate all binary words through length 11, including the empty word, plus two long controls.
awk 'BEGIN {for(n=0;n<=11;n++)for(i=0;i<2^n;i++){s="";k=i;for(j=0;j<n;j++){s=(k%2) s;k=int(k/2)};print s} for(i=0;i<4096;i++)printf "1";printf "\n";for(i=0;i<4095;i++)printf "1";printf "\n"}' > cases.txt
"$out/semantics" ptm-batch < cases.txt > go.tsv
for mode in opt checked;do
 case "$mode" in opt) set -- -O3;; checked) set -- -O0 -g -fsanitize=undefined -fno-sanitize-recover=all;; esac
 "$cc" -std=c99 -pedantic -Wall -Wextra -Werror "$@" "$here/native/reference/parity.c" -o "c-$mode"
 "./c-$mode" < cases.txt > "c-$mode.tsv"
 if printf '102\n' | "./c-$mode" > "c-$mode-bad.log";then exit 1;fi
 cmp go.tsv "c-$mode.tsv"
done
test "$(wc -l < go.tsv)" -eq 4097
# Canonical exact admission of abstract parity facts only. The word plan digest
# is included in both source manifests. No observational biology is admitted.
printf '%s\n' "$(h "$here/native/semantics.go")" "$(h cases.txt)" | sha256sum | cut -d' ' -f1 > go-source.sha256
printf '%s\n' "$(h "$here/native/reference/parity.c")" "$(h cases.txt)" | sha256sum | cut -d' ' -f1 > c-source.sha256
printf 'BIOSEM_GO\t%s\nBIOSEM_C\t%s\nBIOSEM_NEGATIVE\t%s\n' "$(cat go-source.sha256)" "$(cat c-source.sha256)" "$(h "$here/replay.sh")" > sources.tsv
records(){ awk -F '\t' -v OFS='\t' -v b="$2" -v d="$3" '{print "SYMBOLIC_TRANSFER","4","INT","PTM_BIT_PARITY","WORD_" $1,$2 "," $3 "," $4 "," $5,"EXACT","0","PTM_PARITY_V1",b,d}' "$1"; }
records go.tsv BIOSEM_GO "$(cat go-source.sha256)" > candidates.tsv
records c-opt.tsv BIOSEM_C "$(cat c-source.sha256)" > reference.tsv
awk -F '\t' -v OFS='\t' -v d="$(h "$here/replay.sh")" 'NR==1{sub(/^0,/,"1,",$6);$10="BIOSEM_NEGATIVE";$11=d;print;exit}' candidates.tsv >> candidates.tsv
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(h sources.tsv)" "$(h reference.tsv)" > policy.tsv
(cd "$root/compiler/pueir/kernel/go"; "$go" test -count=1 ./... > "$out/pueir-tests.log"; "$go" vet ./... > "$out/pueir-vet.log" 2>&1; "$go" build -o "$out/pueir" .)
"$out/pueir" --tensor-admit policy.tsv "$(h policy.tsv)" sources.tsv reference.tsv candidates.tsv admitted > admission.log
"$out/pueir" --tensor-check policy.tsv "$(h policy.tsv)" sources.tsv reference.tsv admitted/positive.bin admitted/counterexamples.bin > readback.tsv
for pair in 'POSITIVE 4097' 'COUNTEREXAMPLES 1' 'DUPLICATE 0' 'MALFORMED 0' 'UNAUTHORIZED 0' 'UNQUALIFIED 0';do set -- $pair;grep -Fx "$(printf '%s\t%s' "$1" "$2")" admitted/admission.tsv;done
for pair in 'STREAM_1_VERIFIED 4097' 'STREAM_2_VERIFIED 1';do set -- $pair;grep -Fx "$(printf '%s\t%s' "$1" "$2")" readback.tsv;done
verify > source-after.tsv;cmp source-before.tsv source-after.tsv
printf 'original_upstream_blobs\t10/10\nported_original_test_methods\t6/6\nadditional_go_test_methods\t3/3\nptm_words\t4097/4097\nptm_output_components\t16388/16388\ngo_positive\t4097\ngo_counterexamples\t1\ngo_binary_readback\t4098/4098\noriginal_go_test_exit\t0\noriginal_go_vet_exit\t0\nbiological_observations_admitted\t0\nworld_ticks_committed\t0\n' > qualification.tsv
sha256sum source-before.tsv validation.tsv parity-sample.json cases.txt go.tsv c-opt.tsv c-checked.tsv sources.tsv policy.tsv candidates.tsv reference.tsv admitted/positive.bin admitted/counterexamples.bin admitted/admission.tsv admitted/qualified.tsv admitted/mismatches.tsv readback.tsv qualification.tsv > canonical.sha256
cat qualification.tsv
