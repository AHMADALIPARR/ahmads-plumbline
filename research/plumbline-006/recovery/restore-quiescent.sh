#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
[ "$#" = 3 ] || { echo 'usage: restore-quiescent.sh CHECKPOINT_DIR EXPECTED_MANIFEST_SHA256 DEX_ROOT' >&2; exit 2; }
saved=$(CDPATH= cd -- "$1" && pwd)
anchor=$2
root=$(CDPATH= cd -- "$3" && pwd)
src=dex-lang-25e2e389b90403ae2f8d67fb6d52f47d23c439ee
for p in "$root/stack-root" "$root/$src/.stack-work"; do
 [ ! -e "$p" ] && [ ! -L "$p" ] || { echo EXISTING_BUILD_STATE >&2; exit 2; }
done
(cd "$saved"; printf '%s  checkpoint.sha256\n' "$anchor" | sha256sum -c -; sha256sum -c checkpoint.sha256)
[ "$(awk -F '\t' '$1=="BUILD_ROOT"{print $2}' "$saved/checkpoint.tsv")" = "$root" ] || { echo INCOMPATIBLE_ROOT >&2; exit 2; }
stage=$(mktemp -d "$root/restore-quiescent.XXXXXX")
cat "$saved"/plumbline-006-stack-quiescent.tar.zst.part-* | zstd -dc | tar -xf - -C "$stage"
(cd "$stage"; sha256sum -c "$saved/files.sha256" > "$stage/restore-files.log"
 set -- stack-root "$src/.stack-work" "$src/stack.yaml.lock" "$src/src/lib/dexrt.bc" stack-build.log stack-build.exit stack-dependency-plan.txt upstream-source.sha256 build-native.sh
 find "$@" -type l -printf '%p\t%l\n' | sort > "$stage/restore-symlinks.tsv")
cmp "$saved/symlinks.tsv" "$stage/restore-symlinks.tsv"
for p in "$src/stack.yaml.lock" "$src/src/lib/dexrt.bc" stack-build.log stack-build.exit stack-dependency-plan.txt upstream-source.sha256 build-native.sh; do
 if [ -e "$root/$p" ]; then cmp "$root/$p" "$stage/$p"; else mv "$stage/$p" "$root/$p"; fi
done
mv "$stage/stack-root" "$root/stack-root"
mv "$stage/$src/.stack-work" "$root/$src/.stack-work"
db=$(awk -F '\t' '$1=="PACKAGE_DB"{print $2}' "$saved/checkpoint.tsv")
test -d "$root/$db"
/tmp/plumb006-tools/ghc/bin/ghc-pkg --package-db="$root/$db" check
find "$root/$db" -name '*.conf' -printf '%f\n' | sort > "$stage/restore-package-list.txt"
cmp "$saved/snapshot-packages.txt" "$stage/restore-package-list.txt"
printf 'QUIESCENT_RESTORED_FILES=%s\nQUIESCENT_RESTORED_PACKAGES=%s\n' "$(wc -l < "$saved/files.sha256")" "$(wc -l < "$saved/snapshot-packages.txt")"
