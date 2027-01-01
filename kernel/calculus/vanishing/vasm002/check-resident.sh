#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
[ "$#" = 3 ] || { echo 'usage: check-resident.sh VASM001_NATIVE VASM001_SCALE NEW_OUT' >&2;exit 2; }
native=$(realpath "$1");scale=$(realpath "$2");mkdir "$3";out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=kernel/calculus/vanishing/vasm002/resident; u=archive/upstream/vanishing-calculator/original/vanish-lisp
(cd "$d";sha256sum -c sources.sha256)
sh "$d/check.sh" "$root/$u" "$native" "$scale" "$out/core" > "$out/core.log" 2>&1
sh "$d/repeat.sh" "$out/core/build/resident" "$native" "$out/repeat" > "$out/repeat.log" 2>&1
sh "$d/compare-reentry.sh" "$root/$u" "$out/core/build" "$native" "$scale" "$out/paired" > "$out/paired.log" 2>&1
cat "$out/repeat/status.tsv"
