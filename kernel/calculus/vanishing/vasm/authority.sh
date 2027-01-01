#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Use the original authority registry for denied artifact-only requests.
# This test creates a disposable synthetic registry, not another authority engine.
set -eu
umask 077
export LC_ALL=C
[ "$#" = 3 ] || { echo "usage: authority.sh QUALIFIED_VASM_RUN GOPROOF_OUT NEW_OUTPUT_DIR" >&2; exit 2; }
run=$(realpath "$1"); goout=$(realpath "$2"); mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd); cd "$root"
hash(){ sha256sum "$1"|cut -d' ' -f1; }
# Execute the original ATS regression and World Tick boundary, retaining
# the existing native fixture's actual positive and negative outcomes.
sh runtime/orchestrator/training/sta002/authority/check.sh "$out/original-regression" > "$out/original-regression.log" 2>&1
p="$out/original-regression/plasma"
a="$p/authority"; j="$p/journal"
mkdir -m700 "$out/registry"
namespace=$(printf 'VASM-001-SYNTHETIC-NO-AUTHORITY'|sha256sum|cut -d' ' -f1)
empty=$(printf ''|sha256sum|cut -d' ' -f1)
journal="$out/registry/$namespace/journal"
"$a" "$j" "$out/registry" "$namespace" init 0 1 "$empty" "$empty" - - - > "$out/init.log" 2>&1
before=$(hash "$journal")
# Evidence-admitted artifact plus an exact Go frame stream still is not
# the existing ATS wire contract, policy identity or execution lease.
id=$(awk 'NR==1{print $1}' "$goout/qualified-images.tsv")
printf '%s\n' "$id"|grep -Eq '^[a-zA-Z0-9_-]{1,75}$'
payload="$run/images/$id.elf"; evidence="$goout/admitted/positive.bin"
test -s "$payload";test -s "$evidence"
test "$(hash "$payload")" = "$(awk 'NR==1{print $2}' "$goout/qualified-images.tsv")"
printf 'artifact_sha256\t%s\ngo_evidence_sha256\t%s\n' "$(hash "$payload")" "$(hash "$evidence")" > "$out/artifact-binding.tsv"
for kind in issue commit; do
  rc=0
  "$a" "$j" "$out/registry" "$namespace" "$kind" 1 1 "$(hash "$payload")" "$(hash "$evidence")" "$payload" "$evidence" "$evidence" > "$out/$kind.log" 2>&1 || rc=$?
  test "$rc" -ne 0
  test "$(hash "$journal")" = "$before"
  printf 'ARTIFACT_ONLY_%s_EXIT\t%s\n' "$kind" "$rc" >> "$out/qualification.tsv"
done
"$j" status "$journal" "$namespace" > "$out/state.tsv"
grep -Fx "$(printf 'STATE\t1\t0\t0\t0\t0')" "$out/state.tsv"
printf 'JOURNAL_UNCHANGED\t1\nVASM_OPERATIONAL_LEASES\t0\nVASM_WORLD_COMMITS\t0\nG7\tUNSEALED\n' >> "$out/qualification.tsv"
cat "$out/qualification.tsv"
