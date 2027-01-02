#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 2 ] || { echo 'usage: replay.sh QUALIFIED_PRIOR NEW_OUTPUT' >&2; exit 2; }
prior=$(realpath "$1"); mkdir "$2"; out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
cd "$root"
base=runtime/orchestrator/training/objective-selection
evaldir=$base/evaluation
(cd "$root";sha256sum -c "$evaldir/baseline.sha256")
export ROBUST_ROOT="$root" ROBUST_GENERATOR="$evaldir/generate.pl" ROBUST_DERIVE="$evaldir/derive.pl"
export ROBUST_CA="$out/ca" ROBUST_PUEIR="$out/pueir"
export GO="${GO:-go}" GHC="${GHC:-ghc}" SBCL="${SBCL:-sbcl}"
mkdir "$out/build"
"$GHC" -O2 -Wall -Werror -hide-all-packages -package base -iruntime/orchestrator/memory -outputdir "$out/build" -o "$ROBUST_CA" runtime/orchestrator/training/t1/Acquire.hs
(cd compiler/pueir/kernel/go; "$GO" build -o "$ROBUST_PUEIR" .)
perl "$ROBUST_DERIVE" "$base/adaptive/replay.sh" > "$out/seed-runner.sh"
sh -n "$out/seed-runner.sh"
export ROBUST_OUT="$out" ROBUST_PRIOR="$prior"
# Workers use the same compiled, immutable programs but separate native stores.
# Retain the first seed's three checkpoint images; remaining cores are verified,
# executed in fresh processes, then discarded to limit memory/disk usage.
seq 1 32 | xargs -P "${ROBUST_JOBS:-1}" -n 1 sh -eu -c '
  export ROBUST_SEED=$1
  s=$(printf "%02d" "$1")
  for pass in first fresh; do
    dst="$ROBUST_OUT/$pass-$s"
    sh "$ROBUST_OUT/seed-runner.sh" "$ROBUST_PRIOR" "$dst" > "$ROBUST_OUT/$pass-$s.log" 2>&1
    (cd "$dst";sha256sum -c canonical.sha256) >> "$ROBUST_OUT/$pass-$s.log"
    if [ "$pass" = fresh ] || [ "$1" != 1 ];then
      for lane in uniform fixed knowledge;do rm "$dst/$lane/world.core";done
    fi
  done
  cmp "$ROBUST_OUT/first-$s/canonical.sha256" "$ROBUST_OUT/fresh-$s/canonical.sha256"
  printf "%s PASS\n" "$s"
' sh
perl "$evaldir/report.pl" "$out"
