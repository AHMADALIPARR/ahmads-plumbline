#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
[ "$#" = 2 ] || { echo 'usage: check.sh VERIFIED_VASM001_ARCHIVE NEW_OUTPUT' >&2; exit 2; }
prior=$(realpath "$1");mkdir "$2";out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=kernel/calculus/vanishing/vasm003
(cd "$d/native";sha256sum -c sources.sha256)
sh "$d/native/check.sh" "$root/kernel/calculus/vanishing/vasm002/resident" "$root/archive/upstream/vanishing-calculator/original/vanish-lisp" "$prior/native-fresh" "$prior/scale-fresh" "$out/native" > "$out/native.log" 2>&1
sh "$d/admission.sh" "$prior" "$out/native" "$out/admission" > "$out/admission.log" 2>&1
cat "$out/admission/qualification.tsv"
