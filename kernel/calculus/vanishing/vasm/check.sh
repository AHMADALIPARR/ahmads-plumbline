#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
[ "$#" -eq 1 ] || { echo 'usage: check.sh NEW_OUTPUT_DIR' >&2; exit 2; }
mkdir "$1";out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=kernel/calculus/vanishing/vasm
sh "$d/native/check.sh" "$root" "$out/native" > "$out/native.log" 2>&1
sh "$d/native/interoperability.sh" "$out/native" "$out/interoperability" > "$out/interoperability.log" 2>&1
sh "$d/admission.sh" "$out/native" "$out/admission" > "$out/admission.log" 2>&1
sh "$d/authority.sh" "$out/native" "$out/admission" "$out/authority" > "$out/authority.log" 2>&1
cat "$out/admission/qualification.tsv" "$out/authority/qualification.tsv"
