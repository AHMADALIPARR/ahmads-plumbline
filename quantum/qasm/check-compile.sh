#!/bin/sh
# Compile only: no dense simulation of the large manifold circuits.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
: "${QASM3_COMPILER:?set a pinned compiler adapter accepting INPUT.qasm OUTPUT_ARTIFACT}"
: "${QASM3_COMPILER_SHA256:?set the independently recorded adapter SHA256}"
[ "$#" -eq 1 ] || { echo "usage: $0 NEW_OUTPUT_DIR" >&2; exit 2; }
case "$QASM3_COMPILER" in /*) ;; *) echo "compiler adapter must be an absolute path" >&2; exit 2;; esac
[ -x "$QASM3_COMPILER" ] || { echo "BLOCKED: compiler adapter unavailable" >&2; exit 1; }
printf '%s  %s\n' "$QASM3_COMPILER_SHA256" "$QASM3_COMPILER" | sha256sum -c -
mkdir "$1"
out=$(CDPATH= cd -- "$1" && pwd)
printf '%s\n' 'OPENQASM 3.0;' 'include "stdgates.inc";' 'qubit q;' 'h q;' > "$out/positive.qasm"
printf '%s\n' 'OPENQASM 3.0;' 'include "stdgates.inc";' 'qubit q;' 'undefined_gate q;' > "$out/negative.qasm"
"$QASM3_COMPILER" "$out/positive.qasm" "$out/positive.artifact" > "$out/positive.log" 2>&1
test -s "$out/positive.artifact"
if "$QASM3_COMPILER" "$out/negative.qasm" "$out/negative.artifact" > "$out/negative.log" 2>&1; then
    echo "FAIL: undefined gate accepted" >&2; exit 1
fi
# Preserve original diagnostics without treating their failure as success.
for name in manifold_steane_qec manifold_surface17_qec manifold_colorcode_qec; do
    src="$root/quantum/qasm/$name.qasm"
    if "$QASM3_COMPILER" "$src" "$out/$name.original.artifact" > "$out/$name.original.log" 2>&1; then rc=0; else rc=$?; fi
    printf '%s\t%s\n' "$name" "$rc" >> "$out/original-exits.tsv"
    revised="$root/quantum/qasm/revised/$name.qasm"
    "$QASM3_COMPILER" "$revised" "$out/$name.artifact" > "$out/$name.log" 2>&1
    test -s "$out/$name.artifact"
done
(cd "$out" && sha256sum *.artifact > artifacts.sha256)
sha256sum quantum/qasm/manifold_*_qec.qasm quantum/qasm/revised/manifold_*_qec.qasm > "$out/sources.sha256"
echo 'MANIFOLD_QASM3_COMPILE=3/3'
echo 'QEC_SEMANTICS=UNQUALIFIED'
