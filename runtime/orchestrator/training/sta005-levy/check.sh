#!/bin/sh
# Plumbline integration gate; original upstream formal failures are classified,
# not promoted to successful proofs. No original files are changed.
set -eu
umask 077
[ "$#" = 3 ] || { echo "usage: check.sh T1_CORE VERIFIED_STA002_PERSISTENCE NEW_OUTPUT" >&2;exit 2; }
t1=$(realpath "$1");prior=$(realpath "$2");mkdir "$3";out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d="$root/runtime/orchestrator/training/sta005-levy"
up="$root/archive/upstream/levy-characterization-lean"
(cd "$up/original";sha256sum -c ../provenance/source.sha256)
mkdir "$out/upstream";cp -R "$up/original/." "$out/upstream/"
: "${LEAN_BIN:?qualified original Lean compiler required}"
formal_exit=0
SOURCE_ROOT="$out/upstream" SOURCE_MANIFEST="$up/provenance/source.sha256" OUT="$out/formal" sh "$d/formal/replay-portable.sh" > "$out/formal.log" 2>&1 || formal_exit=$?
# The original formal gate remains failed. Assert the observed per-module
# classification rather than treat the failure as proof or ignore it.
test "$formal_exit" -eq 1
for result in 'lake-default 1' 'LevyModel 0' 'BrayAliModel 0' 'AesGF256 0' 'RKernels 1' 'AxiomAudit 0' 'QualifiedImports 0' 'AllOriginalImports 1' 'IndependentExamples 0';do
 printf '%s\n' "$result"|tr ' ' '\t'|grep -Fx -f - "$out/formal/exit.tsv"
done
sh "$d/numeric/check.sh" "$up/original/scripts/levy_diagnostics.R" "$out/numeric" > "$out/numeric.log" 2>&1
sh "$d/learning/check.sh" "$root" "$t1" "$prior" "$out/numeric" "$out/learning" > "$out/learning.log" 2>&1
sh "$d/cas/check.sh" "$out/cas" > "$out/cas.log" 2>&1
sh "$root/runtime/orchestrator/training/sta002/authority/check.sh" "$out/authority" > "$out/authority.log" 2>&1
(cd "$up/original";sha256sum -c ../provenance/source.sha256)
printf 'ORIGINAL_FORMAL_EXIT=%s\nORIGINAL_PROOF_DEBT=UNRESOLVED\nSCOPED_NUMERIC_LEARNING_CAS_AUTHORITY_EXIT=0\n' "$formal_exit"
