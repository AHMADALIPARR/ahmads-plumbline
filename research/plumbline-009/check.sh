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
export GHC SBCL
# Reuse the merged 008 gate and its native image/restoration machinery.
sh research/plumbline-008/check.sh "$out/native" 009 > "$out/native.log" 2>&1
cat "$out/native.log"
mkdir "$out/oracle-build"
"$GHC" --make -Wall -O2 -hide-all-packages -package base -ipueir/kernel/src     -iomega-alignment-closure/work -iomega-acceptance     -outputdir "$out/oracle-build" -o "$out/oracle" "$here/Oracle.hs"
"$out/oracle" generate > "$out/generated.sexp"
(cd "$out/native"; sha256sum -c checkpoint1.sha256 >/dev/null)
"$SBCL" --noinform --core "$out/native/lisp1.core" "$out/generated.sexp" > "$out/lisp-generated.tsv"
unset PLUMBLINE_KERNEL
PLUMBLINE_MODE=full PLUMBLINE_FRESH="$out/generated.sexp"     gst -I "$out/native/st1.im" -f "$root/research/plumbline-008/restore.st" </dev/null > "$out/st-generated.tsv" 2>&1
cmp "$out/lisp-generated.tsv" "$out/st-generated.tsv"
"$out/oracle" check "$out/lisp-generated.tsv"
(cd "$out/native"; sha256sum -c checkpoint1.sha256 >/dev/null)
sha256sum -c "$here/source.sha256" >/dev/null
printf 'GENERATED_PARITY=%s\n' "$(wc -l < "$out/lisp-generated.tsv")"
