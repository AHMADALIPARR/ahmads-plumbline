#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/../.." && pwd)
out=${1:?usage: check.sh NEW-OUTPUT-DIR}
mkdir "$out"
out=$(CDPATH= cd -- "$out" && pwd)
cd "$root"
sha256sum -c "$here/source.sha256" >/dev/null
GHC=${GHC:-ghc}
SBCL=${SBCL:-sbcl}
"$GHC" --numeric-version
"$SBCL" --version
gst --version | head -1
mkdir "$out/math-build" "$out/ref-build"
"$GHC" --make -Wall -O2 -hide-all-packages -package base -icompiler/pueir/kernel/src -icompiler/pueir/frontend -iquantum/circuits -iverify/refinement -outputdir "$out/math-build" -o "$out/math" "$here/Math.hs"
"$GHC" --make -Wall -O2 -hide-all-packages -package base -outputdir "$out/ref-build" -o "$out/ref" kernel/knowledge/Reference.hs
{ cat kernel/knowledge/fixtures.tsv; printf 'BASE\tQ\t+\tLIVING\tARISTOTLE\n'; } > "$out/ref-fixture.tsv"
"$out/ref" "$out/ref-fixture.tsv" > "$out/ref.tsv"
grep -Fx "$(printf 'BASE\tQUERY\t+\tLIVING\tSOCRATES\tENTAILED')" "$out/ref.tsv"
grep -Fx "$(printf 'BASE\tQUERY\t+\tMORTAL\tPLATO\tENTAILED')" "$out/ref.tsv"
grep -Fx "$(printf 'BASE\tQUERY\t+\tLIVING\tARISTOTLE\tUNANSWERED')" "$out/ref.tsv"
# One external query corpus, two bounded read-only dispatch domains.
awk '/^\(user / {print}' "$here/queries.sexp" > "$out/user-queries"
awk '/^\(agent / {print}' "$here/queries.sexp" > "$out/agent-queries"
cat "$out/user-queries" "$out/agent-queries" > "$out/routed.sexp"
cmp "$here/queries.sexp" "$out/routed.sexp"
export PLUMBLINE_QUERY="$out/agent-queries"
"$SBCL" --script "$here/world.lisp" save "$out/world.core" > "$out/save.log"
sha256sum "$out/world.core" | cut -d ' ' -f1 > "$out/world.expected.sha256"
mkdir "$out/smalltalk"
cd "$out/smalltalk"
cp "$root"/runtime/vortex/snakltalk*.st .
cp "$here"/install.st "$here"/save.st "$here"/baseline.st "$here"/query.st .
export LANG=C.utf8 LC_ALL=C.utf8
flock /tmp/plumbline-snakltalk.lock timeout 1200 gst snakltalk-gst-loader.st </dev/null > "$out/st-loader.log" 2>&1
grep -Fx 'SNAKLTALK_CHECKS: 38/38' "$out/st-loader.log"
test -s vortex-agent-2-epoch-1.im
timeout 120 gst -I vortex-agent-2-epoch-1.im -f save.st </dev/null > "$out/st-save.log" 2>&1
test -s symbolic-user.im
sha256sum symbolic-user.im | cut -d ' ' -f1 > symbolic-user.expected.sha256
# Controller anchors both native images and their pinned source manifest before either query lane runs.
cp "$here/source.sha256" "$out/source.sha256"
(cd "$out"; sha256sum world.core smalltalk/symbolic-user.im source.sha256 > checkpoint.sha256)
cd "$root"
"$SBCL" --script "$here/world.lisp" baseline "$out/math" "$out/user-queries" > "$out/baseline.tsv"
(cd "$out/smalltalk"; timeout 120 gst -I vortex-agent-2-epoch-1.im -f baseline.st </dev/null) > "$out/st-baseline.log" 2>&1
cmp "$here/source.sha256" "$out/source.sha256"
(cd "$out"; sha256sum -c checkpoint.sha256)
restore_lisp() {
    [ "$(sha256sum "$1" | cut -d ' ' -f1)" = "$(cat "$out/world.expected.sha256")" ] || return 1
    "$SBCL" --noinform --core "$1" "$out/math" "$out/user-queries"
}
restore_lisp "$out/world.core" > "$out/restored.tsv"
cmp "$out/baseline.tsv" "$out/restored.tsv"
cmp "$here/expected.tsv" "$out/restored.tsv"
cd "$out/smalltalk"
bash "$root/runtime/vortex/snakltalk-restore.sh" "$PWD/symbolic-user.im" "$PWD/symbolic-user.expected.sha256" "$PWD/query.st" 120 > "$out/st-restore.log" 2>&1
grep '^(agent ' "$out/st-baseline.log" > "$out/st-baseline.txt"
grep '^(agent ' "$out/st-restore.log" > "$out/st-restored.txt"
cmp "$out/st-baseline.txt" "$out/st-restored.txt"
cmp "$here/expected-smalltalk.txt" "$out/st-restored.txt"
cat "$out/baseline.tsv" "$out/st-baseline.txt" > "$out/world-baseline.tsv"
cat "$out/restored.tsv" "$out/st-restored.txt" > "$out/world-restored.tsv"
cat "$here/expected.tsv" "$here/expected-smalltalk.txt" > "$out/world-expected.tsv"
cmp "$out/world-baseline.tsv" "$out/world-restored.tsv"
cmp "$out/world-expected.tsv" "$out/world-restored.tsv"
cp "$out/world.core" "$out/bad.core"
printf 'tamper' >> "$out/bad.core"
if restore_lisp "$out/bad.core" > "$out/bad-lisp.log"; then exit 1; fi
test ! -s "$out/bad-lisp.log"
rm "$out/bad.core"
cp symbolic-user.im bad.im
printf 'tamper' >> bad.im
if bash "$root/runtime/vortex/snakltalk-restore.sh" "$PWD/bad.im" "$PWD/symbolic-user.expected.sha256" "$PWD/query.st" 120 > "$out/st-tamper.log" 2>&1; then exit 1; fi
grep -F 'HASH MISMATCH' "$out/st-tamper.log"
! grep '^(agent ' "$out/st-tamper.log"
rm bad.im
(cd "$out"; sha256sum -c checkpoint.sha256)
echo JOINT_FRESH_EVAL=23/23
echo LISP_FRESH_EVAL=15/15
echo SMALLTALK_FRESH_EVAL=8/8
echo HASKELL_QA5_REFERENCE=3/3
echo TAMPER_REJECT=2/2
cd "$root"
sha256sum -c "$here/source.sha256" >/dev/null
