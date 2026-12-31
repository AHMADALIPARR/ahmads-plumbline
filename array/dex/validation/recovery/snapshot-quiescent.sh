#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
[ "$#" = 2 ] || { echo 'usage: snapshot-quiescent.sh DEX_ROOT NEW_OUTPUT_DIR' >&2; exit 2; }
base=$(CDPATH= cd -- "$1" && pwd)
# Controller writes this only after the tracked build process exits.
test -s "$base/stack-build.exit"
mkdir "$2"
out=$(CDPATH= cd -- "$2" && pwd)
src=dex-lang-25e2e389b90403ae2f8d67fb6d52f47d23c439ee
cd "$base"
(cd "$src"; sha256sum -c "$base/upstream-source.sha256") > "$out/source-check.log"
db=$(find stack-root/snapshots -type d -name pkgdb | sort)
test "$(printf '%s\n' "$db" | wc -l)" = 1
test -d "$db"
/tmp/plumb006-tools/ghc/bin/ghc-pkg --package-db="$base/$db" check > "$out/snapshot-package-check.log" 2>&1
find "$db" -name '*.conf' -printf '%f\n' | sort > "$out/snapshot-packages.txt"
{
 printf 'BUILD_ROOT\t%s\nPACKAGE_DB\t%s\nBUILD_EXIT\t%s\n' "$base" "$db" "$(cat stack-build.exit)"
 printf 'GHC\t%s\nLLVM\t%s\nSTACK\t%s\n' "$(/tmp/plumb006-tools/ghc/bin/ghc --numeric-version)"   "$("$base/clang+llvm-12.0.0-x86_64-linux-gnu-ubuntu-20.04/bin/llvm-config" --version)"   "$("$base/stack-3.11.1-linux-x86_64/stack" --version | head -1)"
 printf 'REGISTERED_PACKAGES\t%s\nGHC_PKG_CHECK_EXIT\t0\n' "$(wc -l < "$out/snapshot-packages.txt")"
} > "$out/checkpoint.tsv"
# Full quiescent snapshot, excluding redundant original upstream archives.
set -- stack-root "$src/.stack-work" "$src/stack.yaml.lock" "$src/src/lib/dexrt.bc" stack-build.log stack-build.exit stack-dependency-plan.txt upstream-source.sha256 build-native.sh
for x in "$@"; do test -e "$x"; done
find "$@" -type f -print0 | sort -z | xargs -0 sha256sum > "$out/files.sha256"
find "$@" -type l -printf '%p\t%l\n' | sort > "$out/symlinks.tsv"
tar --sort=name -cf - "$@" | zstd -T2 -3 -q | split -b 400M -d -a 2 - "$out/plumbline-006-stack-quiescent.tar.zst.part-"
sha256sum -c "$out/files.sha256" > "$out/files-after.log"
find "$@" -type l -printf '%p\t%l\n' | sort > "$out/symlinks-after.tsv"
cmp "$out/symlinks.tsv" "$out/symlinks-after.tsv"
(cd "$out"; sha256sum plumbline-006-stack-quiescent.tar.zst.part-* files.sha256 symlinks.tsv checkpoint.tsv snapshot-packages.txt > checkpoint.sha256)
printf 'QUIESCENT_FILES=%s\nQUIESCENT_SYMLINKS=%s\n' "$(wc -l < "$out/files.sha256")" "$(wc -l < "$out/symlinks.tsv")"
