#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/../.." && pwd)
cd "$root"
lean_bin=${LEAN:-lean}
command -v "$lean_bin" >/dev/null
[ -n "${LEAN_PATH:-}" ] || { echo "BLOCKED: use pinned Mathlib lake env"; exit 1; }
sha256sum -c "$here/original-sources.sha256"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
"$lean_bin" --version
for module in NArrayOperatorSystem OrchestratorProofs; do
    ns=$module
    [ "$module" != OrchestratorProofs ] || ns=SovereignOrchestrator
    cp "$here/$module.lean" "$work/$module.lean"
    # Every named declaration is inspected, not just the terminal theorem.
    awk -v ns="$ns" '/^theorem /{print "#print axioms " ns "." $2}
         /^@\[ext\] theorem /{print "#print axioms " ns "." $3}' "$here/$module.lean" > "$work/$module.audit"
    expected=$(wc -l < "$work/$module.audit")
    [ "$expected" -gt 0 ]
    cat "$work/$module.audit" >> "$work/$module.lean"
    if ! "$lean_bin" "$work/$module.lean" > "$work/$module.log" 2>&1; then
        cat "$work/$module.log"; exit 1
    fi
    cat "$work/$module.log"
    count=$(grep -Ec 'depends on axioms:|does not depend on any axioms' "$work/$module.log" || :)
    [ "$count" -eq "$expected" ]
    if grep -Eq "sorryAx|declaration uses 'sorry'|^.*error:" "$work/$module.log"; then exit 1; fi
    # Mathlib convention: classical choice, propositional extensionality, quotient soundness only.
    awk '/depends on axioms:/{s=$0;sub(/^.*depends on axioms: *\[/,"",s);sub(/\].*$/,"",s);gsub(/ /,"",s);n=split(s,a,",");for(i=1;i<=n;i++)if(a[i]!=""&&a[i]!="propext"&&a[i]!="Classical.choice"&&a[i]!="Quot.sound")exit 1}' "$work/$module.log"
    printf '%s_CHECKED=%s\n' "$module" "$count"
done
grep "^REPLAY_" "$work/NArrayOperatorSystem.log" "$work/OrchestratorProofs.log" | cut -d: -f2- | LC_ALL=C sort > "$work/lean-replay.tsv"
make -s -C "$root/runtime/orchestrator/resonance" replay | LC_ALL=C sort > "$work/native-replay.tsv"
cmp "$work/lean-replay.tsv" "$work/native-replay.tsv"
[ "$(wc -l < "$work/lean-replay.tsv")" -eq 18 ]
printf "LEAN_C_EXACT_REPLAY=18/18\n"
echo 'REVISED_CONTRACTS=PASS'
echo 'ORIGINAL_G7=UNSEALED'
