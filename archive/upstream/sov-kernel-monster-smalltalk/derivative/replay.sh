#!/bin/sh
# Isolated original parse/load audit and pure GNU Smalltalk derivative.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
archive=$(dirname "$here")
out=${1:?output directory required}
: "${GST:=gst}"
: "${GST_IMAGE:?GNU Smalltalk 3.2.5 image required}"
: "${GST_KERNEL_DIR:?GNU Smalltalk 3.2.5 kernel directory required}"
mkdir -p "$out"
run() { timeout 10 "$GST" --no-user-files -I "$GST_IMAGE" --kernel-directory "$GST_KERNEL_DIR" -q "$@"; }
"$GST" --version > "$out/version.txt"
grep -F 'GNU Smalltalk version 3.2.5' "$out/version.txt"
printf '(1 + 2) printNl.\n' | run - > "$out/control.txt" 2>&1
test "$(cat "$out/control.txt")" = 3
for f in "$archive"/original/smalltalk/*.st; do
    name=$(basename "$f")
    status=0
    run "$f" > "$out/$name.original.txt" 2>&1 || status=$?
    printf '%s\t%s\n' "$name" "$status"
    # GST 3.2.5 returns zero even on these original diagnostics.
    test -s "$out/$name.original.txt"
    grep -E 'expected|error:|Unterminated|forgot a period' "$out/$name.original.txt" > /dev/null
done
cat "$archive/original/smalltalk/BobQuantum.st" "$here/tail-suffix.txt" > "$out/BobQuantum.tail-fixed.st"
status=0
run "$out/BobQuantum.tail-fixed.st" > "$out/tail-fixed.txt" 2>&1 || status=$?
printf 'tail-fixed\t%s\n' "$status"
grep -E 'expected|error:|Unterminated' "$out/tail-fixed.txt" > /dev/null
run "$here/BobQuantumMath.gst.st" "$here/test-math.gst.st" > "$out/math.txt" 2>&1
test "$(cat "$out/math.txt")" = "'PURE_MATH_PASS 6/6'"
cat "$out/math.txt"
