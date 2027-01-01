#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
[ "$#" -eq 5 ] || { echo "usage: check.sh REPO T1_CORE STA002_PERSISTENCE PINNED_CONSCIOUSNESS_SOURCE NEW_OUTPUT" >&2;exit 2; }
d=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir "$5";out=$(realpath "$5")
sh "$d/predict.sh" "$1" "$2" "$3" "$out/prediction" > "$out/predict.log" 2>&1
sh "$d/qualify.sh" "$1" "$2" "$3" "$out/prediction" "$4" "$out/qualification" > "$out/qualify.log" 2>&1
cat "$out/qualification/qualification.tsv"
