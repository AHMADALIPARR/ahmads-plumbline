#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
out=$(CDPATH= cd -- "${1:?usage: annotate.sh GATE-OUTPUT}" && pwd)
cmp "$here/source.sha256" "$out/source.sha256"
(cd "$out"; sha256sum -c checkpoint.sha256 >/dev/null)
cmp "$out/world-baseline.tsv" "$out/world-restored.tsv"
cmp "$out/world-expected.tsv" "$out/world-restored.tsv"
awk -F '\t' '
FNR==NR {h[substr($0,67)]=substr($0,1,64); next}
function ref(p) {
    if (!(p in h)) {exit 2}
    return p "@" h[p]
}
BEGIN {OFS="\t"; print "EXPRESSION","VALUE","PROVENANCE","AUTHORITY"}
{
    p7="kernel/world/"
    if ($1 ~ /^\(agent /)
        p=ref(p7 "install.st") ";" ref(p7 "query.st") ";" ref("runtime/vortex/snakltalk-vortex.st")
    else if ($1 ~ /^\(user ask /)
        p=ref(p7 "world.lisp") ";" ref("kernel/logic/qa5/qa5-core.lisp") ";" ref("kernel/knowledge/measure.lisp") ";" ref("kernel/knowledge/fixtures.tsv")
    else if ($1 ~ /^\(user density /)
        p=ref(p7 "world.lisp") ";" ref("kernel/logic/qa5/symbol-interface.lisp") ";" ref("tests/fixtures/symbol-interface/valid-1.sexp")
    else if ($1 ~ /^\(user life /)
        p=ref(p7 "world.lisp") ";" ref(p7 "Math.hs") ";" ref("verify/refinement/Liquid/GameOfLifeBinder.hs")
    else if ($1 ~ /^\(user (sum|prod|quotient|compose) /)
        p=ref(p7 "world.lisp") ";" ref(p7 "Math.hs") ";" ref("compiler/pueir/kernel/src/Pueir/Elab.hs")
    else p=ref(p7 "world.lisp")
    if (NF!=2) exit 2
    print $1,$2,p,"UNADMITTED"
}' "$out/source.sha256" "$out/world-restored.tsv" > "$out/world-records.tsv"
test "$(wc -l < "$out/world-records.tsv")" -eq 24
printf 'CANONICAL_RECORDS=23\nAUTHORITATIVE_ADMISSIONS=0\n'
