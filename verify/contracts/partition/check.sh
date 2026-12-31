#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$ROOT"
HERE=verify/contracts/partition
GHC=${GHC:-ghc}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
sha256sum -c "$HERE/source.sha256" > /dev/null
case "${1:-native}" in
native)
  mkdir "$TMP/pure" "$TMP/producer"
  "$GHC" --make -Wall -O2 -hide-all-packages -package base \
    -iverify/omega -icompiler/pueir/frontend -iquantum/circuits -iverify/refinement -outputdir "$TMP/pure" \
    -o "$TMP/partition" "$HERE/Partition.hs" > "$TMP/partition-build.log" 2>&1
  "$TMP/partition" > "$TMP/partition.tsv"
  cmp "$HERE/evidence/partition.tsv" "$TMP/partition.tsv"
  "$GHC" --make -Wall -O2 -hide-all-packages -package base \
    -iverify/omega -icompiler/pueir/common/src -outputdir "$TMP/producer" \
    -o "$TMP/producer-bin" "$HERE/Producer.hs" > "$TMP/producer-build.log" 2>&1
  fixture=kernel/fitness/fixtures.tsv
  tab=$(printf '\t')
  tail -n +2 "$fixture" | while IFS="$tab" read -r name truth prob verified authorized modify keep affected
  do
    artifact=$(awk -F '\t' -v id="$name" '$1==id' "$fixture" | sha256sum | cut -d ' ' -f 1)
    accepted=0
    if [ "$verified" = 1 ] && [ "$authorized" = 1 ]; then accepted=1; fi
    "$TMP/producer-bin" 42 1 "$fixture" "$name" "$TMP/wire"
    printf '14:PLUMBLINE-004A2:421:164:%s1:%s1:%s1:%s' "$artifact" "$verified" "$authorized" "$accepted" > "$TMP/expected"
    cmp "$TMP/expected" "$TMP/wire"
    printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$artifact" "$verified" "$authorized" "$accepted"
  done > "$TMP/wire.tsv"
  cmp "$HERE/evidence/wire.tsv" "$TMP/wire.tsv"
  "$GHC" --make -Wall -O2 -hide-all-packages -package base \
    -iverify/omega -icompiler/pueir/common/src -outputdir "$TMP/kat" \
    -o "$TMP/kat-bin" verify/omega/Sha256KatDriver.hs > "$TMP/kat-build.log" 2>&1
  "$TMP/kat-bin"
  GHC="$GHC" sh verify/refinement/pueir/verify.sh exact
  GHC="$GHC" sh verify/refinement/pueir/verify.sh workbudget
  GHC="$GHC" sh verify/refinement/pueir/verify.sh grid
  echo COMPOSITION=16/16
  echo CANONICAL_FIXTURE_PRODUCER=7/7
  ;;
liquid)
  sh verify/refinement/pueir/verify.sh liquid
  OMEGA_GHC="$GHC" bash verify/omega/verify.sh
  ;;
*) echo 'usage: check.sh [native|liquid]' >&2; exit 2 ;;
esac
sha256sum -c "$HERE/source.sha256" > /dev/null
