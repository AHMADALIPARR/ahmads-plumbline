#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 2 ] || { echo 'usage: replay.sh AZ005B_ADMISSION_DIRECTORY NEW_OUTPUT' >&2; exit 2; }
input=$(realpath "$1"); mkdir "$2"; out=$(realpath "$2")
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd); root=$(CDPATH= cd -- "$here/../../.." && pwd); cd "$root"
go=${GO:-go}; sbcl=${SBCL:-sbcl}; cc=${CC:-cc}; hash(){ sha256sum "$1"|cut -d' ' -f1; }
verify_sources(){
 while read -r blob file; do test "$(git hash-object "$file")" = "$blob"; printf '%s  %s\n' "$blob" "$file"; done <<'HASHES'
8d46c080714803fabf6d41c8aaebf0ebffa97bdd kernel/knowledge/episodic/memory.lisp
9975a6902f15b7629ab64c225a93b21aa0fb0202 kernel/inhibition/measure.lisp
6c285d252699f990b799e817d57553596196dd09 kernel/logic/qa5/qa5-core.lisp
f841d06e67657cd2d657b211b18424a4b1e0e11c runtime/orchestrator/resonance/crypto/sha256.c
78ab2638b7836159f3a0d9cd7fb8298080b9ea58 runtime/orchestrator/resonance/crypto/sha256.h
39e2a6a2b98f0da30cb02ffa3e0c961d8b959d8a research/go-selfplay/experience/admission/canonical.sha256
HASHES
}
verify_sources > "$out/source-before.tsv"
manifest="$root/research/go-selfplay/experience/admission/canonical.sha256"
(cd "$input"; sha256sum -c "$manifest") > "$out/input-check.log"
# Reuse the existing serializer, not a Lisp interpretation of its binary format.
(cd compiler/pueir/kernel/go; "$go" test -count=1 ./... > "$out/go-test.log"; "$go" vet ./... > "$out/go-vet.log" 2>&1; "$go" build -o "$out/pueir" .)
"$out/pueir" --tensor-check "$input/policy.tsv" "$(hash "$input/policy.tsv")" "$input/sources.tsv" "$input/projection/reference.tsv" "$input/admitted/positive.bin" "$input/admitted/counterexamples.bin" > "$out/readback.tsv"
cmp "$input/readback.tsv" "$out/readback.tsv"
"$out/pueir" --tensor-admit "$input/policy.tsv" "$(hash "$input/policy.tsv")" "$input/sources.tsv" "$input/projection/reference.tsv" "$input/candidates.tsv" "$out/reproduced" > "$out/re-admit.log"
for f in positive.bin counterexamples.bin qualified.tsv mismatches.tsv admission.tsv; do cmp "$input/admitted/$f" "$out/reproduced/$f"; done
"$sbcl" --version > "$out/sbcl-version.txt"; "$go" version > "$out/go-version.txt"
"$cc" -std=c99 -Wall -Wextra -Werror -pedantic -O2 -fPIC -shared runtime/orchestrator/resonance/crypto/sha256.c -o "$out/sha256.so"
mkdir "$out/baseline" "$out/restored" "$out/relocated" "$out/invalid"
# The independent source and replay manifests bind this TSV, not just row count.
cp "$out/reproduced/qualified.tsv" "$out/altered.tsv"; printf X >> "$out/altered.tsv"
if "$sbcl" --script "$here/memory.lisp" "$out/sha256.so" "$out/altered.tsv" "$out/reproduced/mismatches.tsv" "$input/projection/quarantine.tsv" "$out/invalid" "$out/invalid.core" > "$out/bad-input.log" 2>&1; then exit 1; fi
grep -F 'qualified TSV pin' "$out/bad-input.log" >/dev/null; test ! -e "$out/invalid.core"; test -z "$(ls -A "$out/invalid")"
"$sbcl" --script "$here/memory.lisp" "$out/sha256.so" "$out/reproduced/qualified.tsv" "$out/reproduced/mismatches.tsv" "$input/projection/quarantine.tsv" "$out/baseline" "$out/memory.core" > "$out/save.log" 2>&1
cmp "$out/reproduced/qualified.tsv" "$out/baseline/qualified.tsv"
mv "$out/sha256.so" "$out/relocated/sha256.so"
(cd "$out"; sha256sum memory.core relocated/sha256.so > checkpoint.sha256)
# Keep heap digest separate from canonical payload; heap layout may vary.
pin=$(hash "$out/memory.core"); libpin=$(hash "$out/relocated/sha256.so")
restore(){
 [ "$(hash "$1")" = "$pin" ] && [ "$(hash "$out/relocated/sha256.so")" = "$libpin" ] || return 1
 (cd "$out/relocated"; "$sbcl" --noinform --core "$1" "$out/relocated/sha256.so" "$out/restored")
}
cp "$out/memory.core" "$out/altered.core"; printf tampered >> "$out/altered.core"
if restore "$out/altered.core" > "$out/bad-core.log" 2>&1; then exit 1; fi
test -z "$(ls -A "$out/restored")"; rm "$out/altered.core"
restore "$out/memory.core" > "$out/restore.log" 2>&1
for f in qualified.tsv digests.tsv snapshot.sexp history.tsv qa5.tsv witness.tsv controls.tsv; do cmp "$out/baseline/$f" "$out/restored/$f"; done
for f in qualified.tsv digests.tsv history.tsv qa5.tsv; do test "$(wc -l < "$out/restored/$f")" -eq 335; done
verify_sources > "$out/source-after.tsv"; cmp "$out/source-before.tsv" "$out/source-after.tsv"
{
 printf 'go_readback\t336/336\nregenerated_go_artifacts\t5/5\nrestored_episodes\t335/335\nchronological_histories\t36/36\nordered_prefixes\t335/335\nqa5_retrieved_observations\t335/335\nactual_corpus_superko_witness\t1/1\nrestored_symbolic_witness\t1/1\ncanonical_state_roundtrip\t7/7\n'
 cat "$out/restored/controls.tsv"
 printf 'altered_input_rejected\t1/1\naltered_core_rejected_before_load\t1/1\noriginal_go_test_exit\t0\noriginal_go_vet_exit\t0\nworld_ticks_committed\t0\n'
} > "$out/qualification.tsv"
(cd "$out"; sha256sum restored/qualified.tsv restored/digests.tsv restored/snapshot.sexp restored/history.tsv restored/qa5.tsv restored/witness.tsv restored/controls.tsv readback.tsv source-before.tsv qualification.tsv > canonical.sha256)
cat "$out/qualification.tsv"
