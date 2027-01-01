#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
[ "$#" = 3 ] || { echo 'usage: check.sh T1_CORE STA002_PERSISTENCE NEW_OUTPUT' >&2; exit 2; }
t1=$(realpath "$1"); prior=$(realpath "$2"); mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd); cd "$root"
d=runtime/orchestrator/training/sia001
original=archive/upstream/consciousness-omega/original
(cd "$original"; sha256sum -c ../provenance/source.sha256) > "$out/source-lock.log"
sh "$d/numeric/check.sh" "$root/$original" "$out/numeric" > "$out/numeric.log" 2>&1
sh "$d/temporal/check.sh" "$out/temporal" > "$out/temporal.log" 2>&1
sh "$d/cas/check.sh" "$out/cas" > "$out/cas.log" 2>&1
sh "$d/learning/check.sh" "$root" "$t1" "$prior" "$root/$original" "$out/learning" > "$out/learning.log" 2>&1
sh runtime/orchestrator/ticks/check.sh > "$out/world-tick.log" 2>&1
sh runtime/orchestrator/resonance/plasma/check.sh "$out/authority" > "$out/authority.log" 2>&1
cat "$out/temporal/qualification.tsv" "$out/cas/qualification.tsv" "$out/learning/qualification/qualification.tsv"
