#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
dir=kernel/knowledge
sbcl=${SBCL:-sbcl}
ghc=${GHC:-ghc}
for tool in "$sbcl" "$ghc"; do
  command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 1; }
done
sha256sum -c "$dir/source.sha256"
"$sbcl" --version
"$ghc" --numeric-version
tmp=$(mktemp -d "${TMPDIR:-/tmp}/plumbline-001.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
"$ghc" -Wall -Werror -O2 -hide-all-packages -package base -outputdir "$tmp" -o "$tmp/reference" "$dir/Reference.hs"
"$sbcl" --script "$dir/measure.lisp" "$dir/fixtures.tsv" "$tmp/lisp.tsv" "$tmp/native.tsv" "$tmp/symbol.tsv" "$tmp/symmetry.tsv"
LC_ALL=C "$tmp/reference" "$dir/fixtures.tsv" > "$tmp/reference.tsv"
cmp "$tmp/lisp.tsv" "$tmp/reference.tsv"
cmp "$tmp/lisp.tsv" "$dir/evidence/shared.tsv"
cat "$tmp/native.tsv" "$tmp/symbol.tsv" "$tmp/symmetry.tsv" | LC_ALL=C sort > "$tmp/native-combined.tsv"
cmp "$tmp/native-combined.tsv" "$dir/evidence/native.migrated.tsv"
printf 'SHARED_RECORDS=%s\n' "$(wc -l < "$tmp/lisp.tsv")"
sha256sum "$tmp/lisp.tsv" "$tmp/native-combined.tsv"
cat "$tmp/symmetry.tsv"
# Invalid fixture must not be admitted by either implementation.
printf 'BASE\tF\t?\tP\tA\n' > "$tmp/bad.tsv"
if "$sbcl" --script "$dir/measure.lisp" "$tmp/bad.tsv" "$tmp/bad-lisp" "$tmp/bad-native" "$tmp/bad-symbol" "$tmp/bad-symmetry" >"$tmp/bad-lisp.log" 2>&1; then
  echo 'FAIL: malformed Lisp input accepted'; exit 1
fi
grep -F 'PLUMBLINE-001:' "$tmp/bad-lisp.log" >/dev/null
if "$tmp/reference" "$tmp/bad.tsv" >"$tmp/bad-ref.log" 2>&1; then
  echo 'FAIL: malformed Haskell input accepted'; exit 1
fi
grep -F 'Invalid fixture row' "$tmp/bad-ref.log" >/dev/null
printf 'MALFORMED_INPUT_REJECTED=2/2\n'
# A genuine native SBCL core stores the existing inference world, not an answer cache.
"$sbcl" --script "$dir/lisp-image.lisp" "$dir/fixtures.tsv" "$tmp/world.core" "$tmp/before.txt"
digest=$(sha256sum "$tmp/world.core" | cut -d' ' -f1)
authenticate() {
  actual=$(sha256sum "$1" | cut -d' ' -f1)
  [ "$actual" = "$digest" ] || { printf 'SBCL_IMAGE_HASH_MISMATCH\n'; return 1; }
  "$sbcl" --core "$1" "$2"
}
authenticate "$tmp/world.core" "$tmp/after.txt" > "$tmp/restore.txt"
grep -x 'SBCL_WORLD_RESTORE=PASS' "$tmp/restore.txt"
grep -x 'POST_RESTORE_NATIVE_QUERY=PASS' "$tmp/restore.txt"
cmp "$tmp/before.txt" "$tmp/after.txt"
snapshot_sha=$(sha256sum "$tmp/after.txt" | cut -d' ' -f1)
test "$snapshot_sha" = "$(cat "$dir/evidence/sbcl-snapshot.sha256")"
printf 'SBCL_SNAPSHOT_SHA256=%s\n' "$snapshot_sha"
cp "$tmp/world.core" "$tmp/tampered.core"
printf 'tamper' >> "$tmp/tampered.core"
if authenticate "$tmp/tampered.core" "$tmp/invalid-restore.txt" > "$tmp/tamper.txt" 2>&1; then
  echo 'FAIL: tampered image accepted'; exit 1
fi
grep -x 'SBCL_IMAGE_HASH_MISMATCH' "$tmp/tamper.txt"
test ! -e "$tmp/invalid-restore.txt"
printf 'PLUMBLINE_001=PASS\n'
