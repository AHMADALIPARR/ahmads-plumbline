#!/bin/sh
set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
lean_bin=${LEAN:-lean}
command -v "$lean_bin" >/dev/null 2>&1 || {
    echo "BLOCKED: pinned Lean executable unavailable; UNSEALED" >&2
    exit 1
}
if [ -z "${LEAN_PATH:-}" ]; then
    echo "BLOCKED: run inside the pinned Mathlib lake env (LEAN_PATH unset); UNSEALED" >&2
    exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
cp "$here/CompletionGates.lean" "$work/CompletionGates.lean"
cat >> "$work/CompletionGates.lean" <<'AUDIT'

#print axioms CompletionGates.partition_total
#print axioms CompletionGates.partition_pairwise_disjoint
#print axioms CompletionGates.partition_unique_owner
#print axioms CompletionGates.partition_priority_deterministic
#print axioms CompletionGates.partition_reconstructs
#print axioms CompletionGates.entropy_not_linear
#print axioms CompletionGates.entropy_preserves_omega_bound
#print axioms CompletionGates.composition_bound
#print axioms CompletionGates.composition_bound_nonnegative
#print axioms CompletionGates.composition_bound_finite
#print axioms CompletionGates.composition_not_associative
#print axioms CompletionGates.narray_pipeline_seal_correct
AUDIT
"$lean_bin" --version
if "$lean_bin" "$work/CompletionGates.lean" > "$work/lean.log" 2>&1; then
    cat "$work/lean.log"
else
    status=$?
    cat "$work/lean.log"
    echo "FAIL: original Lean elaboration exited $status; UNSEALED" >&2
    exit "$status"
fi
if grep -Eq "sorryAx|declaration uses 'sorry'" "$work/lean.log"; then
    echo "FAIL: sorry-based proof dependency; UNSEALED" >&2
    exit 1
fi
echo "Lean elaboration completed; inspect printed axiom dependencies."
echo "UNSEALED: executable G6, runtime correspondence and authenticated G7 not established." >&2
exit 1
