#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
scalac_bin=${SCALAC:-scalac}
scala_bin=${SCALA:-scala}
command -v "$scalac_bin" >/dev/null 2>&1 || { echo "BLOCKED: scalac not installed" >&2; exit 1; }
command -v "$scala_bin" >/dev/null 2>&1 || { echo "BLOCKED: scala not installed" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
"$scalac_bin" -version
"$scala_bin" -version
"$scalac_bin" -d "$work" compiler/scala/revised/QiskitTranspiler.scala
main=plumbline.transpiler.QiskitTranspiler
for spec in shadow_operator:2 manifold_steane_qec:1798 manifold_surface17_qec:2312 manifold_colorcode_qec:0; do
    name=${spec%:*}; count=${spec#*:}
    "$scala_bin" -cp "$work" "$main" "quantum/qasm/$name.qasm" "$work/$name.qasm" > "$work/$name.log"
    cmp "quantum/qasm/$name.qasm" "$work/$name.qasm"
    grep -E "^qubits=$count lexical_operation_hints=[0-9]+$" "$work/$name.log"
done
"$scala_bin" -cp "$work" "$main" quantum/qasm/revised/manifold_steane_qec.qasm "$work/bound.qasm" line 3 0.125
grep -Fx 'const float[64] theta = 0.125;' "$work/bound.qasm"
sed 's/^input float\[64\] theta;$/const float[64] theta = 0.125;/' quantum/qasm/revised/manifold_steane_qec.qasm > "$work/expected.qasm"
cmp "$work/expected.qasm" "$work/bound.qasm"
printf '%s\n' 'not QASM' > "$work/invalid.qasm"
if "$scala_bin" -cp "$work" "$main" "$work/invalid.qasm" "$work/invalid-out.qasm"; then exit 1; fi
test ! -e "$work/invalid-out.qasm"
if "$scala_bin" -cp "$work" "$main" quantum/qasm/shadow_operator.qasm "$work/shadow_operator.qasm"; then exit 1; fi
cmp quantum/qasm/shadow_operator.qasm "$work/shadow_operator.qasm"
echo 'SCALA_HEADER_PROCESSOR=PASS'
