#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
[ "$#" = 2 ] || { echo 'usage: restore-index-prior39.sh RETENTION_DIR DEX_ROOT' >&2; exit 2; }
saved=$(CDPATH= cd -- "$1" && pwd)
root=$(CDPATH= cd -- "$2" && pwd)
[ ! -e "$root/stack-root" ] && [ ! -L "$root/stack-root" ] || { echo STACK_ROOT_EXISTS >&2; exit 2; }
pin() { printf '%s  %s\n' "$1" "$2" | sha256sum -c -; }
(cd "$saved"
 pin 200f96aebae509b7cf12267ea08c6c4f3c8503c8188008ebcc0ee3225826ee88 plumbline-006-pantry-index-parts.sha256
 sha256sum -c plumbline-006-pantry-index-parts.sha256
 pin 510324b5221769d43d20b8dbd42b10f007b27d1639e8e907842dc049e7f6630c plumbline-006-prior39-bundle.tar)
stage=$(mktemp -d "$root/restore-stage.XXXXXX")
mkdir "$stage/prior" "$stage/packages"
tar -xf "$saved/plumbline-006-prior39-bundle.tar" -C "$stage/prior"
(cd "$stage/prior"; sha256sum -c plumbline-006-prior39-checkpoint.sha256)
zstd -dc "$stage/prior/plumbline-006-prior39-rebuilt.tar.zst" | tar -xf - -C "$stage/packages"
rel=$(sed -n 's/^SNAPSHOT_RELATIVE_PATH=//p' "$stage/prior/plumbline-006-prior39-root.txt")
test "$rel" = snapshots/x86_64-linux/563d83481476d6afe10764cf3b955524e284f10be9cc76bf87332d7f982b0a41/8.10.7
pkg="$stage/packages/$rel"
(cd "$pkg"
 sha256sum -c "$stage/prior/plumbline-006-prior39-artifacts.sha256" > "$stage/files.log"
 find . -type l -printf '%p\t%l\n' | sort > "$stage/links.tsv"
 find pkgdb -name '*.conf' -printf '%f\n' | sort > "$stage/packages.txt")
test "$(grep -c ': OK$' "$stage/files.log")" = 1168
cmp "$stage/links.tsv" "$stage/prior/plumbline-006-prior39-symlinks.tsv"
cmp "$stage/packages.txt" "$stage/prior/plumbline-006-prior39-packages.txt"
# Each completed registration embeds the original absolute Stack root.
for conf in "$pkg"/pkgdb/*.conf; do grep -F "$root/stack-root/$rel" "$conf" >/dev/null || { echo INCOMPATIBLE_ROOT >&2; exit 2; }; done
cat "$saved"/plumbline-006-pantry-index.tar.zst.part-00 | zstd -dc | tar -xf - -C "$stage"
(cd "$stage/pantry-index-snapshot"; sha256sum -c "$saved/plumbline-006-pantry-index.sha256")
mkdir "$root/stack-root"
mv "$stage/pantry-index-snapshot" "$root/stack-root/pantry"
mv "$stage/packages/snapshots" "$root/stack-root/snapshots"
# The package.cache is deliberately regenerated, never copied from live build.
pkgdb="$root/stack-root/$rel/pkgdb"
GHC_PKG=/tmp/plumb006-tools/ghc/bin/ghc-pkg
"$GHC_PKG" --package-db="$pkgdb" recache
"$GHC_PKG" --package-db="$pkgdb" check
printf 'PRIOR39_RESTORED=39\nPRIOR39_FILE_HASHES=1168\nPANTRY_RESTORED=PASS\n'
