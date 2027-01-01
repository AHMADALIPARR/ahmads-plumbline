#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SnapKitty-Opaque-1.0
# Run the original Agda and Lean sources; an unresolved original module keeps the gate nonzero.
set -eu
: "${SOURCE_ROOT:?hash-verified upstream Lean project with prepared .lake/packages}"
: "${SOURCE_MANIFEST:?canonical original formal-source SHA256 manifest}"
: "${LEAN_BIN:?exact Lean 4.35.0 executable}"
: "${AGDA_BIN:?exact Agda 2.6.4.3 executable}"
: "${OUT:?a new output directory}"
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
src=$(CDPATH= cd -- "$SOURCE_ROOT" && pwd)
case "$SOURCE_MANIFEST" in /*) ;; *) SOURCE_MANIFEST=$PWD/$SOURCE_MANIFEST;; esac
case "$LEAN_BIN" in /*) ;; *) LEAN_BIN=$(command -v "$LEAN_BIN");; esac
case "$AGDA_BIN" in /*) ;; *) AGDA_BIN=$(command -v "$AGDA_BIN");; esac
LAKE_BIN=${LAKE_BIN:-$(dirname -- "$LEAN_BIN")/lake}
export PATH="$(dirname -- "$LEAN_BIN"):$PATH"
mkdir "$OUT"; out=$(CDPATH= cd -- "$OUT" && pwd)
cd "$src"
sha256sum -c "$SOURCE_MANIFEST" > "$out/source-lock-initial.log"
"$LEAN_BIN" --version > "$out/lean-version.txt"
"$AGDA_BIN" --version > "$out/agda-version.txt"
grep -F 'version 4.35.0' "$out/lean-version.txt" >/dev/null
grep -Fx 'Agda version 2.6.4.3' "$out/agda-version.txt" >/dev/null
printf 'module\tdefault_exit\tsafe_withoutK_exit\n' > "$out/agda-exits.tsv"
find agda -name '*.agda' | LC_ALL=C sort | while IFS= read -r f; do
    name=$(printf '%s' "$f" | sed 's|/|_|g')
    if "$AGDA_BIN" "$f" > "$out/$name.default.log" 2>&1; then x=0; else x=$?; fi
    if "$AGDA_BIN" --safe --without-K "$f" > "$out/$name.safe.log" 2>&1; then y=0; else y=$?; fi
    printf '%s\t%s\t%s\n' "$f" "$x" "$y" | tee -a "$out/agda-exits.tsv"
done
printf 'check\texit\n' > "$out/lean-exits.tsv"
run() {
    name=$1; shift
    if "$@" > "$out/$name.log" 2>&1; then status=0; else status=$?; fi
    printf '%s\t%d\n' "$name" "$status" | tee -a "$out/lean-exits.tsv"
}
run lake-build "$LAKE_BIN" build
for f in lean/*.lean; do
    run "$(basename "$f" .lean)" "$LAKE_BIN" env lean "$f"
done
run axiom-audit "$LAKE_BIN" env lean "$here/LeanAssumptionAudit.lean"
if grep -Eq "sorryAx|axiom .*unresolved" "$out/axiom-audit.log"; then exit 1; fi
sha256sum -c "$SOURCE_MANIFEST" > "$out/source-lock-final.log"
if awk -F '\t' 'NR>1 && ($2!=0||$3!=0){bad=1}END{exit bad?1:0}' "$out/agda-exits.tsv" && awk -F '\t' 'NR>1 && $2!=0{bad=1}END{exit bad?1:0}' "$out/lean-exits.tsv"; then exit 0; fi
exit 1
