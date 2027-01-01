#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
[ "$#" = 2 ] || exit 2
build=$(realpath "$1");mkdir "$2";out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
(cd "$build";sha256sum -c replay.sha256) > "$out/build-readback.log"
"${HOST_CC:-cc}" -O2 -Wall -Wextra -Werror runtime/orchestrator/frontend/benchmark/measure.c -o "$out/measure"
printf 'linkage\trepetition\tns\tpeak_host_rss_KiB\n' > "$out/observed.tsv"
for kind in static shared;do
 for i in 1 2 3 4 5;do
  if [ -n "${RUNNER:-}" ];then
   "$out/measure" "$out/$kind-$i.time" "$RUNNER" "$build/check-$kind" bench > "$out/$kind-$i.tsv"
  else
   "$out/measure" "$out/$kind-$i.time" "$build/check-$kind" bench > "$out/$kind-$i.tsv"
  fi
  cmp "$build/static-bench-1.tsv" "$out/$kind-$i.tsv"
  printf '%s\t%s\t' "$kind" "$i" >> "$out/observed.tsv";cat "$out/$kind-$i.time" >> "$out/observed.tsv"
 done
done
cat "$out/observed.tsv"
