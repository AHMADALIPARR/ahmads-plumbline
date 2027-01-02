#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 2 ] || { echo 'usage: replay.sh PINNED_UPSTREAM NEW_OUTPUT' >&2; exit 2; }
up=$(realpath "$1");mkdir "$2";out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=runtime/orchestrator/training/objective-selection;mem=runtime/orchestrator/memory; t1=runtime/orchestrator/training/t1; g=compiler/pueir/kernel/go
go=${GO:-go};ghc=${GHC:-ghc};sbcl=${SBCL:-sbcl};h(){ sha256sum "$1"|cut -d' ' -f1; }
verify(){ test "$(git -C "$up" rev-parse HEAD)" = 356e87acef0b59bbc159f8464883540a09e90c51;test "$(git -C "$up" ls-tree -r HEAD|wc -l)" -eq 26; while IFS="$(printf '\t')" read -r path blob sha; do test "$(git -C "$up" hash-object "$path")" = "$blob";test "$(h "$up/$path")" = "$sha";printf '%s\t%s\t%s\n' "$path" "$blob" "$sha";done < "$d/source-lock.tsv"; }
verify > "$out/upstream-before.tsv"; (cd "$mem"; sha256sum -c source.sha256)> "$out/native-source-check.log"
mkdir "$out/build"; "$ghc" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -outputdir "$out/build/ca" -o "$out/ca" "$t1/Acquire.hs"
"$ghc" -O2 -Wall -Werror -Wno-error=incomplete-uni-patterns -hide-all-packages -package base -icompiler/pueir/common/src -outputdir "$out/build/ref" -o "$out/reference" "$d/Reference.hs" > "$out/reference-build.log" 2>&1
# Deterministic bounded candidate universe, actual ECA expressions and seeds,
# no pseudorandom hashes standing in for objectives. First candidate each epoch
# deliberately lacks an independent result; selector must exclude it.
awk 'BEGIN{OFS="\t";for(ep=0;ep<64;ep++)for(i=0;i<32;i++){x=ep*32+i;s="";for(k=0;k<16;k++){s=(x%2) s;x=int(x/2)};print ep,(ep*13+i*17)%256,s,10000+((i+ep)%16)*10000,(i*7+ep)%100}}' > "$out/objective-plan.tsv"
awk -F '\t' 'BEGIN{OFS="\t"}NR%32!=1{print $2,$3,1}' "$out/objective-plan.tsv" > "$out/ca-plan.tsv"
"$out/ca" generate "$out/ca-plan.tsv" > "$out/reference.tsv"
"$sbcl" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$t1/acquire.lisp" --end-toplevel-options generate "$out/ca-plan.tsv" > "$out/native.tsv"
cmp "$out/reference.tsv" "$out/native.tsv";test "$(wc -l < "$out/native.tsv")" -eq 1984
sha256sum "$d/source-lock.tsv" "$d/replay.sh" "$d/Reference.hs" "$d/experience.lisp" "$g/objective_operator.go" "$g/objective_operator_cli.go" "$mem/EpisodicMemoryEngine.hs" "$mem/episodic-memory-engine.lisp" "$t1/Acquire.hs" "$t1/acquire.lisp" > "$out/sources.sha256"
(cd "$out"; sha256sum objective-plan.tsv ca-plan.tsv) >> "$out/sources.sha256"
source=$(h "$out/sources.sha256");ref=$(h "$out/reference.tsv");license=OPAQUE_INTERNAL_RESEARCH
printf 'TRAINING_POLICY_V1\t%s\t%s\t%s\n' "$source" "$ref" "$license" > "$out/policy.tsv"; anchor=$(h "$out/policy.tsv")
awk -v h="$source" -v l="$license" '{printf "%s\t%s\t%s\tNATIVE_CANDIDATE\n",h,l,$0}' "$out/native.tsv" > "$out/candidates.tsv"
awk -F '\t' -v h="$source" -v l="$license" 'NR==1{printf "%s\t%s\t%s\t%s\t%s%s\tSYNTHETIC_CONTROL\n",h,l,$1,$2,(substr($3,1,1)=="0"?"1":"0"),substr($3,2)}' "$out/native.tsv" >> "$out/candidates.tsv"
(cd "$g"; "$go" test -count=1 ./... > "$out/go-tests.log"; "$go" vet ./... > "$out/go-vet.log" 2>&1; "$go" build -o "$out/pueir" .)
"$out/pueir" --training-admit "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/reference.tsv" "$out/candidates.tsv" "$out/admitted" > "$out/admit.log"
"$out/pueir" --training-check "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin" > "$out/readback.tsv"
grep -Fx "$(printf 'STREAM_1_VERIFIED\t1984')" "$out/readback.tsv";grep -Fx "$(printf 'STREAM_2_VERIFIED\t1')" "$out/readback.tsv"
"$out/pueir" --objective-select "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin" "$out/objective-plan.tsv" "$(h "$out/objective-plan.tsv")" "$out/selection" > "$out/selection-summary.tsv"
"$out/reference" "$out/objective-plan.tsv" "$out/reference.tsv" "$out/reference-ledger.tsv" "$out/reference-selected.tsv"
cmp "$out/reference-ledger.tsv" "$out/selection/ledger.tsv";cut -f1-3 "$out/selection/selected.tsv" > "$out/selected-keys.tsv";cmp "$out/reference-selected.tsv" "$out/selected-keys.tsv"
# Altered plan and valid-looking unqualified material cannot bypass the gate.
sed '1s/10000/10001/' "$out/objective-plan.tsv" > "$out/altered-plan.tsv"
if "$out/pueir" --objective-select "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin" "$out/altered-plan.tsv" "$(h "$out/altered-plan.tsv")" "$out/invalid" > "$out/altered.log";then exit 1;fi
test ! -e "$out/invalid"
mkdir "$out/baseline" "$out/restored"; "$sbcl" --script "$d/experience.lisp" "$out/selection/selected.tsv" "$out/baseline" "$out/world.core" > "$out/save.log" 2>&1
(cd "$out"; sha256sum world.core > core.sha256;sha256sum -c core.sha256)
"$sbcl" --noinform --core "$out/world.core" "$out/restored" > "$out/restore.log" 2>&1
cmp "$out/selection/selected.tsv" "$out/restored/recalled.tsv";cmp "$out/baseline/recalled.tsv" "$out/restored/recalled.tsv";cmp "$out/baseline/qa5.tsv" "$out/restored/qa5.tsv"
sel=$(wc -l < "$out/selection/selected.tsv");test "$sel" -eq "$(wc -l < "$out/restored/qa5.tsv")";test "$sel" -gt 0;test "$sel" -lt 64
verify > "$out/upstream-after.tsv";cmp "$out/upstream-before.tsv" "$out/upstream-after.tsv"
printf 'upstream_blobs\t26/26\nplan_epochs\t64\ncandidate_objectives\t2048\nnative_transition_parity\t1984/1984\npositive_readback\t1984\nseparate_counterexample\t1\nreference_rank_budget_parity\t64/64\nselected_local_objectives\t%d\nno_candidate_refill_epochs\t%d\nrestored_local_observations\t%d/%d\nqa5_retrieval\t%d/%d\naltered_plan_rejected\t1/1\nworld_ticks_committed\t0\n' "$sel" "$((64-sel))" "$sel" "$sel" "$sel" "$sel" > "$out/qualification.tsv"
(cd "$out"; sha256sum upstream-before.tsv objective-plan.tsv ca-plan.tsv reference.tsv native.tsv sources.sha256 policy.tsv admitted/positive.bin admitted/counterexamples.bin readback.tsv selection/ledger.tsv selection/selected.tsv reference-ledger.tsv reference-selected.tsv restored/recalled.tsv restored/qa5.tsv qualification.tsv > canonical.sha256)
cat "$out/qualification.tsv"
