#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
d=research/plumbline-002
sbcl=${SBCL:-sbcl}
ghc=${GHC:-ghc}
for tool in "$sbcl" "$ghc"; do command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }; done
sha256sum -c "$d/source.sha256"
"$sbcl" --version
"$ghc" --numeric-version
tmp=$(mktemp -d "${TMPDIR:-/tmp}/plumbline-002.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
"$ghc" -Wall -Werror -O2 -hide-all-packages -package base -outputdir "$tmp" -o "$tmp/reference" "$d/Reference.hs"
for name in fixtures variant; do
  "$sbcl" --script "$d/measure.lisp" "$d/$name.tsv" "$tmp/$name-lisp.tsv" "$tmp/$name-events.txt" "$tmp/$name-spec-lisp.tsv" >"$tmp/$name-native.log" 2>&1 || { cat "$tmp/$name-native.log" >&2; exit 1; }
  "$tmp/reference" "$d/$name.tsv" "$tmp/$name-hs.tsv" "$tmp/$name-hs-events.txt" "$tmp/$name-spec-hs.tsv"
  cmp "$tmp/$name-lisp.tsv" "$tmp/$name-hs.tsv"
  cmp "$tmp/$name-events.txt" "$tmp/$name-hs-events.txt"
  cmp "$tmp/$name-spec-lisp.tsv" "$tmp/$name-spec-hs.tsv"
  cmp "$tmp/$name-spec-lisp.tsv" "$d/evidence/$name-speculation.tsv"
  if [ "$name" = fixtures ]; then expected=shared.tsv; ev=events.txt; else expected=variant.tsv; ev=variant-events.txt; fi
  cmp "$tmp/$name-lisp.tsv" "$d/evidence/$expected"
  cmp "$tmp/$name-events.txt" "$d/evidence/$ev"
  printf '%s_RECORDS=%s\n' "$name" "$(wc -l < "$tmp/$name-lisp.tsv")"
done
printf 'SEED\tA\nRULE\tR1\tX\tA\nRULE\tR1\tY\tA\nCHECKPOINT\tX\n' >"$tmp/bad.tsv"
if "$sbcl" --script "$d/measure.lisp" "$tmp/bad.tsv" "$tmp/bad-lisp" "$tmp/bad-events" >"$tmp/bad-lisp.log" 2>&1; then exit 1; fi
grep -Fi 'duplicate rule id' "$tmp/bad-lisp.log" >/dev/null
if "$tmp/reference" "$tmp/bad.tsv" "$tmp/bad-hs" "$tmp/bad-hs-events" "$tmp/bad-hs-spec" >"$tmp/bad-hs.log" 2>&1; then exit 1; fi
grep -Fi 'duplicate rule id' "$tmp/bad-hs.log" >/dev/null
test ! -e "$tmp/bad-lisp" && test ! -e "$tmp/bad-hs"
printf 'DUPLICATE_RULE_ID_REJECTED=2/2\n'
"$sbcl" --script "$d/lisp-image.lisp" "$d/fixtures.tsv" "$tmp/save-ledger.tsv" "$tmp/save-events.txt" "$tmp/world.core" "$tmp/before.txt" > "$tmp/save.log" 2>&1
cmp "$tmp/save-ledger.tsv" "$d/evidence/shared.tsv"
digest=$(sha256sum "$tmp/world.core" | cut -d' ' -f1)
auth() {
  [ "$(sha256sum "$1" | cut -d' ' -f1)" = "$digest" ] || { echo SBCL_IMAGE_HASH_MISMATCH; return 1; }
  "$sbcl" --core "$1" "$2"
}
auth "$tmp/world.core" "$tmp/after.txt" >"$tmp/restore.log" 2>&1
grep -x 'RESTORATION_STATE_DRIFT=0' "$tmp/restore.log"
grep -x 'RESTORED_HIGH_REWARD=DENIED' "$tmp/restore.log"
grep -x 'RESTORED_LOW_REWARD=AUTHORIZED' "$tmp/restore.log"
cmp "$tmp/before.txt" "$tmp/after.txt"
snapshot=$(sha256sum "$tmp/after.txt" | cut -d' ' -f1)
printf 'SBCL_SNAPSHOT_SHA256=%s\n' "$snapshot"
test "$snapshot" = "$(cat "$d/evidence/sbcl-snapshot.sha256")"
cp "$tmp/world.core" "$tmp/bad.core"; printf tamper >> "$tmp/bad.core"
if auth "$tmp/bad.core" "$tmp/unexpected.txt"; then exit 1; fi
test ! -e "$tmp/unexpected.txt"
printf 'PLUMBLINE_002=PASS\n'
