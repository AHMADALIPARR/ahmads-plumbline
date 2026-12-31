#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
[ "$#" -eq 4 ] || { echo "usage: $0 PREPARED_NATIVE_DIR CHECKPOINT_DIR TIER4_DIR NEW_OUTPUT_DIR" >&2; exit 2; }
mkdir "$4"; out=$(CDPATH= cd -- "$4" && pwd)
d=runtime/orchestrator/frontend/benchmark; r=runtime/orchestrator/resonance
{
  printf 'revision\t';git rev-parse HEAD
  printf 'cpu\t';grep -m1 'model name' /proc/cpuinfo|cut -d: -f2-|sed 's/^ *//'
  printf 'affinity\t';grep '^Cpus_allowed_list:' /proc/self/status|cut -f2
  printf 'memtotal\t';grep '^MemTotal:' /proc/meminfo|awk '{print $2" "$3}'
  printf 'kernel\t';uname -srm
  printf 'cc\t';"${CC:-cc}" --version|head -1
  printf 'node\t';node --version
  printf 'sbcl\t';"${SBCL:-sbcl}" --version
  printf 'gst\t';"${GST:-gst}" --version|head -1
} > "$out/platform.tsv"
"${CC:-cc}" -std=c99 -O2 -Wall -Wextra -Werror -pedantic "$d/measure.c" -o "$out/measure"
"${CC:-cc}" -std=c99 -O2 -Wall -Wextra -Werror -pedantic -I"$r" "$d/cellular.c" "$r/sovereign_orchestrator.c" "$r/narray.c" "$r/generation/cooling.c" "$r/deed/deed.c" "$r/crypto/sha256.c" "$r/crypto/vendor/monocypher.c" "$r/crypto/vendor/monocypher-ed25519.c" -o "$out/cellular"
node "$d/run.js" "$1" "$2" "$3" "$out"
