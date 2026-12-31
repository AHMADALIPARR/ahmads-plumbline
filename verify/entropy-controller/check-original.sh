#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
d=verify/entropy-controller
sha256sum -c "$d/upstream.sha256"
lean_bin=${LEAN:-lean}; agda_bin=${AGDA:-agda}
command -v "$lean_bin" >/dev/null; command -v "$agda_bin" >/dev/null
[ -n "${LEAN_PATH:-}" ] || { echo 'BLOCKED: Mathlib LEAN_PATH unavailable'; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
cp "$d/upstream/lean/EntropyBound.lean" "$work/EntropyBound.lean"
cp "$d/upstream/agda/SovereignEntropy.agda" "$work/SovereignEntropy.agda"
"$lean_bin" --version; "$agda_bin" --version
set +e
"$lean_bin" "$work/EntropyBound.lean" >"$work/lean-original.log" 2>&1
l=$?; cat "$work/lean-original.log"; echo "ORIGINAL_LEAN_EXIT=$l"
sed '1s@/-!@/-@' "$work/EntropyBound.lean" > "$work/EntropyBoundImportOnly.lean"
"$lean_bin" "$work/EntropyBoundImportOnly.lean" >"$work/lean-repair.log" 2>&1
r=$?; cat "$work/lean-repair.log"; echo "IMPORT_ONLY_LEAN_EXIT=$r"
"$agda_bin" --no-libraries -i "$work" "$work/SovereignEntropy.agda" >"$work/agda-original.log" 2>&1
a=$?; cat "$work/agda-original.log"; echo "ORIGINAL_AGDA_EXIT=$a"
set -e
echo 'ORIGINAL_PROOF_CREDIT=WITHHELD'
# Preserve actual gate failure rather than converting an expected error into a pass.
[ "$l" -eq 0 ] && [ "$r" -eq 0 ] && [ "$a" -eq 0 ]
