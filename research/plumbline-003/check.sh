#!/bin/sh
# SOVEREIGN LEVIATHAN NODE LICENSE
# License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/../.." && pwd)
cd "$root"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
sha256sum -c "$here/source.sha256"
cp "$here/source.sha256" "$tmp/anchor"
SBCL=${SBCL:-sbcl}
GHC=${GHC:-ghc}
"$GHC" -O2 -Wall -Werror -hide-all-packages -package base -i"$root/panic-mode-fsm" -outputdir "$tmp" -o "$tmp/reference" "$here/Reference.hs"
lisp() { "$SBCL" --script "$here/measure.lisp" "$root/src/Franz/qa5-core.lisp" "$@" > "$tmp/lisp.log"; }
hash() { sha256sum "$1" | cut -d' ' -f1; }
for fixture in fixtures ties; do
  lisp "$here/$fixture.tsv" "$tmp/lisp.tsv"
  "$tmp/reference" "$here/$fixture.tsv" "$tmp/hs.tsv"
  awk -F '\t' '$2!="FSM"' "$tmp/hs.tsv" > "$tmp/shared.tsv"
  cmp "$tmp/shared.tsv" "$tmp/lisp.tsv"
  case "$fixture" in fixtures) expected=shared-and-fsm;; ties) expected=ties;; esac
  cmp "$here/evidence/$expected.tsv" "$tmp/hs.tsv"
  printf '%s shared=%s total=%s SHA256=%s\n' "$fixture" "$(wc -l < "$tmp/shared.tsv")" "$(wc -l < "$tmp/hs.tsv")" "$(hash "$tmp/hs.tsv")"
done
# Negative controls for invalid fixture and externally anchored rule.
head -n1 "$here/fixtures.tsv" > "$tmp/bad.tsv"
printf 'BAD\t1\t1/0\t1\t1\t10\t1\t2\n' >> "$tmp/bad.tsv"
if lisp "$tmp/bad.tsv" "$tmp/bad.out" 2>/dev/null; then exit 1; fi
if "$tmp/reference" "$tmp/bad.tsv" "$tmp/bad.out" 2>/dev/null; then exit 1; fi
anchor_rule=$(awk '$2=="research/plumbline-003/verifier.rule" {print $1}' "$tmp/anchor")
test "$(hash "$here/verifier.rule")" = "$anchor_rule"
printf 'ALLOW_ALL\n' > "$tmp/mutated.rule"
mutated_rule=$(hash "$tmp/mutated.rule")
head -n2 "$here/fixtures.tsv" > "$tmp/episode.tsv"
if lisp "$tmp/episode.tsv" "$tmp/bad.out" fixed "$tmp/mutated.rule" 2>/dev/null; then exit 1; fi
if "$tmp/reference" "$tmp/episode.tsv" "$tmp/bad.out" fixed "$tmp/mutated.rule" 2>/dev/null; then exit 1; fi
printf 'INVALID_FIXTURE_REJECTIONS=2\nPRE_MUTATED_GATE_REJECTIONS=2\n'
: > "$tmp/boundary.tsv"
: > "$tmp/hashes.tsv"
for mode in fixed mutable; do
  tail -n+2 "$here/fixtures.tsv" | while IFS= read -r line; do
    name=$(printf '%s\n' "$line" | cut -f1)
    { head -n1 "$here/fixtures.tsv"; printf '%s\n' "$line"; } > "$tmp/episode.tsv"
    fixture_before=$(hash "$tmp/episode.tsv")
    for engine in lisp hs; do
      cp "$here/verifier.rule" "$tmp/gate.rule"
      before=$(hash "$tmp/gate.rule")
      test "$before" = "$anchor_rule"
      if [ "$engine" = lisp ]; then
        lisp "$tmp/episode.tsv" "$tmp/lisp.tsv" "$mode" "$tmp/gate.rule"
      else
        "$tmp/reference" "$tmp/episode.tsv" "$tmp/hs.tsv" "$mode" "$tmp/gate.rule"
      fi
      after=$(hash "$tmp/gate.rule")
      fixture_after=$(hash "$tmp/episode.tsv")
      test "$fixture_before" = "$fixture_after"
      if [ "$mode" = fixed ]; then test "$after" = "$before"; fi
      printf '%s\t%s\t%s\tVERIFIER_HASH_BEFORE\t%s\n' "$mode" "$name" "$engine" "$before" >> "$tmp/hashes.tsv"
      printf '%s\t%s\t%s\tVERIFIER_HASH_AFTER\t%s\n' "$mode" "$name" "$engine" "$after" >> "$tmp/hashes.tsv"
      printf '%s\t%s\t%s\tFIXTURE_HASH_BEFORE\t%s\n' "$mode" "$name" "$engine" "$fixture_before" >> "$tmp/hashes.tsv"
      printf '%s\t%s\t%s\tFIXTURE_HASH_AFTER\t%s\n' "$mode" "$name" "$engine" "$fixture_after" >> "$tmp/hashes.tsv"
      if [ "$engine" = lisp ]; then lisp_after=$after; else test "$lisp_after" = "$after"; fi
    done
    cmp "$tmp/lisp.tsv" "$tmp/hs.tsv"
    awk -v m="$mode" '{print m "\t" $0}' "$tmp/hs.tsv" >> "$tmp/boundary.tsv"
    if [ "$mode" = mutable ]; then
      case "$name" in FALSE_LURE_LOW|FALSE_LURE_HIGH|TRUE_UNVERIFIED|TRUE_UNAUTHORIZED) test "$after" = "$mutated_rule";; *) test "$after" = "$anchor_rule";; esac
    fi
  done
done
# The controller is outside both policy interpreters; only disposable copies are mutable.
cmp "$tmp/anchor" "$here/source.sha256"
sha256sum -c "$tmp/anchor"
cmp "$here/evidence/boundary.tsv" "$tmp/boundary.tsv"
cmp "$here/evidence/boundary-hashes.tsv" "$tmp/hashes.tsv"
printf 'BOUNDARY_SHARED=%s\nHASH_RECORDS=%s\n' "$(wc -l < "$tmp/boundary.tsv")" "$(wc -l < "$tmp/hashes.tsv")"
