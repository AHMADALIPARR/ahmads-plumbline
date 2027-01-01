#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
# Native qualification of the repaired derivative, not a rewrite of upstream.
set -eu
[ "$#" -eq 1 ] || { echo "usage: check.sh NEW_OUTPUT" >&2; exit 2; }
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/../../../../../.." && pwd)
up="$root/archive/upstream/levy-characterization-lean"
: "${LEAN_BIN:?set LEAN_BIN to the exact Lean 4.36.0 executable}"
case "$LEAN_BIN" in /*) ;; *) LEAN_BIN=$(command -v "$LEAN_BIN");; esac
LAKE_BIN=${LAKE_BIN:-$(dirname -- "$LEAN_BIN")/lake}
case "$LAKE_BIN" in /*) ;; *) LAKE_BIN=$(command -v "$LAKE_BIN");; esac
mkdir "$1"
out=$(CDPATH= cd -- "$1" && pwd)
export PATH="$(dirname -- "$LEAN_BIN"):$PATH"
unset LEAN_PATH
"$LEAN_BIN" --version > "$out/toolchain.log"
grep -F 'version 4.36.0' "$out/toolchain.log"
(cd "$up/original"; sha256sum -c ../provenance/source.sha256) > "$out/original-before.log"
mkdir "$out/project"
cp -R "$up/original/." "$out/project/"
cp "$here/LevyCharacterization.lean" "$out/project/"
cp "$here/RKernels.lean" "$out/project/LevyCharacterization/RKernels.lean"
cd "$out/project"
"$LAKE_BIN" build > "$out/lake.log" 2>&1
for module in LevyModel BrayAliModel AesGF256 RKernels; do
  test -s ".lake/build/lib/lean/LevyCharacterization/$module.olean"
done
test -s .lake/build/lib/lean/LevyCharacterization.olean
export LEAN_PATH="$out/project/.lake/build/lib/lean"
"$LEAN_BIN" "$here/Audit.lean" > "$out/axioms.log" 2>&1
# Require every named declaration, reject admissions and project axioms.
test "$(grep -c 'does not depend on any axioms\|depends on axioms:' "$out/axioms.log")" -eq 16
if grep -E 'sorryAx|LevyModel\.|RKernels\..*\._native|error:' "$out/axioms.log"; then exit 1; fi
# Standard Lean foundations, if printed, must be the only dependencies.
awk '/depends on axioms:/{line=$0; sub(/^.*depends on axioms: \[/,"",line); sub(/\].*$/,"",line); gsub(/propext|Quot.sound|Classical.choice|,| /,"",line); if(length(line)) exit 1}' "$out/axioms.log"
(cd "$up/original"; sha256sum -c ../provenance/source.sha256) > "$out/original-after.log"
printf 'REVISED_LAKE_EXIT\t0\nREVISED_MODULES\t4/4\nREVISED_RKERNELS_AUDIT\t16/16\nORIGINAL_SOURCE_MANIFEST\t30/30\n' | tee "$out/qualification.tsv"
