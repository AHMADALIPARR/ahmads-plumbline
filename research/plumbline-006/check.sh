#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
d=research/plumbline-006
GHC=${GHC:-ghc}; PATSCC=${PATSCC:-patscc}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT HUP INT TERM
sha256sum -c "$d/source.sha256"
"$GHC" --make -Wall -O2 -hide-all-packages -package base -i"$d" -ipueir/closure/src -ipueir/native/circuit -ipueir/kernel/src -isrc -outputdir "$tmp/compare" -o "$tmp/comparator" "$d/Compare.hs"
"$tmp/comparator" controls > "$tmp/controls.tsv"
"$tmp/comparator" archived pueir/native/dex > "$tmp/replay.tsv"
cmp "$d/evidence/numerical-controls.tsv" "$tmp/controls.tsv"
cmp "$d/evidence/archived-mathematics.tsv" "$tmp/replay.tsv"
# Existing exhaustive Rule 30/90 and real Life Haskell/circuit reference
# driver reads the historical Dex outputs; no proof of new Dex execution.
"$GHC" --make -Wall -O2 -hide-all-packages -package base -ipueir/native/circuit -ipueir/kernel/src -isrc -outputdir "$tmp/reference" -o "$tmp/driver6" pueir/native/equivalence/hs/Main6.hs
(cd pueir/native/equivalence/hs && "$tmp/driver6" all) > "$tmp/reference.log"
grep -E 'checks passed:|failed:' "$tmp/reference.log"
"$GHC" --make -Wall -O2 -hide-all-packages -package base -ipueir/native/closure5/hs -ipueir/native/circuit -ipueir/kernel/src -isrc -outputdir "$tmp/reference5" -o "$tmp/driver5" pueir/native/closure5/hs/Main5.hs
(cd pueir/native/closure5/hs && "$tmp/driver5" fixtures5) > "$tmp/reference5.log"
grep -E "checks passed:|failed:" "$tmp/reference5.log"
"$GHC" --make -Wall -O2 -hide-all-packages -package base -iomega-acceptance -ipueir/common/src -outputdir "$tmp/admission" -o "$tmp/admit" "$d/Admission.hs"
(cd "$tmp" && "$PATSCC" -DATS_MEMALLOC_LIBC -IATS "$root/ats" -I"$root/ats" -o wire "$root/ats/linear_proofs.dats" "$root/ats/wire_boundary.c" "$root/research/plumbline-004/wire.dats")
mkdir "$tmp/synthetic" "$tmp/archived"
"$tmp/admit" controls "$tmp/synthetic" > "$tmp/controls.gates"
"$tmp/admit" archived "$tmp/archived" "$tmp/replay.tsv" > "$tmp/archived.gates"
check_gate() {
  dir=$1 output=$2
  tab=$(printf '\t')
  while IFS="$tab" read -r id prov execution translation math auth digest accepted; do
    expected=REJECT; [ "$accepted" = 0 ] || expected=ACCEPT
    got=$("$tmp/wire" "$id" 1 "$digest" "$dir/$id.reference" "$dir/$id.reference")
    test "$got" = "$expected"
    # Dex is not an authority: forcing the three positive bits of a
    # candidate frame cannot replace the independently bound reference.
    forged=$("$tmp/wire" "$id" 1 "$digest" "$dir/$id.candidate" "$dir/$id.reference")
    test "$forged" = "$expected"
    printf '%s\t%s%s%s%s%s\t%s\t%s\n' "$id" "$prov" "$execution" "$translation" "$math" "$auth" "$got" "$forged"
  done < "$output"
}
check_gate "$tmp/synthetic" "$tmp/controls.gates" > "$tmp/admission.tsv"
check_gate "$tmp/archived" "$tmp/archived.gates" > "$tmp/archived-admission.tsv"
cmp "$d/evidence/admission-controls.tsv" "$tmp/admission.tsv"
cmp "$d/evidence/archived-admission.tsv" "$tmp/archived-admission.tsv"
sha256sum -c "$d/source.sha256" >/dev/null
printf 'NUMERICAL_CONTROLS=%s\nARCHIVED_COMPARISONS=%s\nATS_SYNTHETIC_GATES=%s\nARCHIVED_ADMISSION=6/6_REJECT\n' \
  "$(wc -l < "$tmp/controls.tsv")" "$(wc -l < "$tmp/replay.tsv")" "$(wc -l < "$tmp/admission.tsv")"
