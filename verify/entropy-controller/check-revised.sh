#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"; d=verify/entropy-controller
lean_bin=${LEAN:-lean}
command -v "$lean_bin" >/dev/null
[ -n "${LEAN_PATH:-}" ] || { echo 'BLOCKED: pinned Mathlib LEAN_PATH unavailable'; exit 1; }
sha256sum -c "$d/upstream.sha256"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
cp "$d/TemperatureWitness.lean" "$d/CoolingCertificate.lean" "$work/"
# The witness file contains its own two dependency queries.
"$lean_bin" "$work/TemperatureWitness.lean" > "$work/witness.log" 2>&1 || { cat "$work/witness.log"; exit 1; }
cat "$work/witness.log"
awk '/^theorem /{print "#print axioms CoolingCertificate." $2}' "$work/CoolingCertificate.lean" > "$work/audit"
expected=$(wc -l < "$work/audit")
cat "$work/audit" >> "$work/CoolingCertificate.lean"
"$lean_bin" "$work/CoolingCertificate.lean" > "$work/cooling.log" 2>&1 || { cat "$work/cooling.log"; exit 1; }
cat "$work/cooling.log"
[ "$(grep -Ec 'depends on axioms:|does not depend on any axioms' "$work/witness.log")" -eq 2 ]
[ "$(grep -Ec 'depends on axioms:|does not depend on any axioms' "$work/cooling.log")" -eq "$expected" ]
if grep -Eq 'sorryAx|declaration uses .sorry.|error:' "$work/witness.log" "$work/cooling.log"; then exit 1; fi
awk '/depends on axioms:/{s=$0;sub(/^.*depends on axioms: *\[/,"",s);sub(/\].*$/,"",s);gsub(/ /,"",s);n=split(s,a,",");for(i=1;i<=n;i++)if(a[i]!=""&&a[i]!="propext"&&a[i]!="Classical.choice"&&a[i]!="Quot.sound")exit 1}' "$work/witness.log" "$work/cooling.log"
make -s -C runtime/orchestrator/resonance generation-check
runtime/orchestrator/resonance/build/generation-check cooling | awk -F '\t' '$1<=13 && $2==1000000{printf "COOLING_LEAN_%d=%d,%d\n",$1,$3,$4}' > "$work/native"
grep '^COOLING_LEAN_' "$work/cooling.log" > "$work/lean"
cmp "$work/native" "$work/lean"
[ "$(wc -l < "$work/native")" -eq 14 ]
echo "REVISED_COOLING_THEOREMS_CHECKED=$expected"
echo 'WITNESS_THEOREMS_CHECKED=2'
echo 'LEAN_C_COOLING_ROWS=14/14'
echo 'ORIGINAL_PROOF_CREDIT=0'
