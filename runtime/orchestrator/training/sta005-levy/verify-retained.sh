#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
# Check the retained observations, NOT a substitute for the fresh compilers.
set -eu
[ "$#" -eq 6 ] || { echo "usage: verify-retained.sh FORMAL_OUT NUMERIC_FIRST NUMERIC_FRESH LEARNING_FRESH CAS_OUT AUTHORITY_OUT" >&2;exit 2; }
formal=$(realpath "$1");first=$(realpath "$2");fresh=$(realpath "$3");learning=$(realpath "$4");cas=$(realpath "$5");authority=$(realpath "$6")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d="$root/runtime/orchestrator/training/sta005-levy";e="$root/evidence/training/sta005-levy";up="$root/archive/upstream/levy-characterization-lean"
(cd "$up/original";sha256sum -c ../provenance/source.sha256 >/dev/null)
cmp "$e/formal/exit.tsv" "$formal/exit.tsv"
for n in first fresh; do
 dir=$first;[ "$n" != fresh ] || dir=$fresh
 (cd "$dir";sha256sum -c "$e/numerical/replay.sha256" >/dev/null;sha256sum -c "$e/numerical/fixture.sha256" >/dev/null)
 cmp "$e/numerical/$n.tsv" "$dir/qualification.tsv"
done
for f in "$fresh/"*.exit;do test "$(cat "$f")" = 0;done
test "$(find "$fresh" -maxdepth 1 -name '*.exit'|wc -l)" = 10
(cd "$learning";sha256sum -c "$e/learning/replay.sha256" >/dev/null)
cmp "$learning/qualification/qualification.tsv" "$e/learning/qualification.tsv"
cmp "$cas/qualification.tsv" "$e/cas.tsv"
cmp "$authority/plasma/results.tsv" "$e/authority.tsv"
grep -Fx 'CHECKS=34/34' "$authority/world-ticks.log"
grep -Fx 'PRODUCTION_G7=UNSEALED' "$authority/plasma.log"
printf 'RETAINED_SOURCE_MANIFEST\t30/30\nORIGINAL_FORMAL_EXIT\t1\nNUMERIC_FRESH_CANONICAL\t29/29\nNUMERIC_FRESH_FIXTURES\t27/27\nLEARNING_FRESH_CANONICAL\t60/60\nCAS\t1/1+5/5 controls\nAUTHORITY\tUNSEALED\n'
