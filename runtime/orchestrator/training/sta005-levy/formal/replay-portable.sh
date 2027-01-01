#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
# Original-source qualification; no patching of the source or proof bodies.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${SOURCE_ROOT:?set SOURCE_ROOT to the hash-verified upstream checkout}"
: "${SOURCE_MANIFEST:?set SOURCE_MANIFEST to the original SHA256 file}"
: "${LEAN_BIN:?set LEAN_BIN to exact Lean 4.36.0 executable}"
: "${OUT:?set OUT to a new output directory}"
src=$(CDPATH= cd -- "$SOURCE_ROOT" && pwd)
case "$LEAN_BIN" in /*) ;; *) LEAN_BIN=$(command -v "$LEAN_BIN");; esac
case "$SOURCE_MANIFEST" in /*) ;; *) SOURCE_MANIFEST=$PWD/$SOURCE_MANIFEST;; esac
LAKE_BIN=${LAKE_BIN:-$(dirname -- "$LEAN_BIN")/lake}
mkdir "$OUT"
out=$(CDPATH= cd -- "$OUT" && pwd)
mkdir -p "$out/olean/LevyCharacterization"
export PATH="$(dirname -- "$LEAN_BIN"):$PATH"
export LEAN_PATH="$out/olean"
cd "$src"
sha256sum -c "$SOURCE_MANIFEST" > "$out/source-lock-initial.log"
"$LEAN_BIN" --version | tee "$out/toolchain.tsv"
grep -F 'version 4.36.0' "$out/toolchain.tsv" >/dev/null
"$LAKE_BIN" --version >> "$out/toolchain.tsv"
printf 'check\texit\n' > "$out/exit.tsv"
run() {
    name=$1; shift
    if "$@" > "$out/$name.log" 2>&1; then status=0; else status=$?; fi
    printf '%s\t%d\n' "$name" "$status" | tee -a "$out/exit.tsv"
}
run lake-default "$LAKE_BIN" build
for module in LevyModel BrayAliModel AesGF256 RKernels; do
    run "$module" "$LEAN_BIN" -o "$out/olean/LevyCharacterization/$module.olean" "LevyCharacterization/$module.lean"
done
for item in AxiomAudit QualifiedImports AllOriginalImports IndependentExamples; do
    run "$item" "$LEAN_BIN" "$here/$item.lean"
done
sha256sum -c "$SOURCE_MANIFEST" > "$out/source-lock-final.log"
# A nonzero original check is retained, not silently ignored or called a proof.
if awk -F '\t' 'NR>1 && $2!=0{bad=1} END{exit bad?1:0}' "$out/exit.tsv"; then exit 0; fi
exit 1
