#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
[ "$#" -eq 1 ] || { echo "usage: $0 NEW_OUTPUT_DIR" >&2; exit 2; }
mkdir "$1"; out=$(CDPATH= cd -- "$1" && pwd)
r=runtime/orchestrator/resonance; d=$r/plasma; a=research/plumbline-005/authority
ghc=${GHC:-ghc}; patscc=${PATSCC:-patscc}; patsopt=${PATSOPT:-patsopt}; cc=${CC:-cc}
"$ghc" --version; "$patsopt" --version; "$cc" --version | head -1
sha256sum -c "$d/authority-source.sha256"
# These are the original persistent authority sources, including the original
# transaction/journal implementation. Only relocated import/include paths differ.
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -iverify/omega -icompiler/pueir/common/src -outputdir "$out/journal-build" -o "$out/journal" "$a/Journal.hs"
"$patsopt" -IATS "$root/verify/linear" -tc -d "$a/Authority.dats"
rc=0
"$patsopt" -IATS "$root/verify/linear" -IATS "$root/$a" -tc -d "$a/FalseConservation.dats" > "$out/false-conservation.log" 2>&1 || rc=$?
test "$rc" -ne 0
grep -q 'error(3): unsolved constraint' "$out/false-conservation.log"
printf 'ATS_FALSE_CONSERVATION_EXIT=%s\n' "$rc"
(cd "$out" && "$patscc" -DATS_MEMALLOC_LIBC -IATS "$root/verify/linear" -I"$root/verify/linear" -I"$root/$a" -o authority "$root/verify/linear/linear_proofs.dats" "$root/verify/linear/wire_boundary.c" "$root/$a/transaction.c" "$root/$a/Authority.dats")
"$cc" -std=c99 -pedantic -Wall -Wextra -Werror -O2 "$d/lease_evidence.c" "$r/deed/deed.c" "$r/crypto/sha256.c" -o "$out/lease-c"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -i"$r/deed" -iverify/omega -icompiler/pueir/common/src -outputdir "$out/lease-build" -o "$out/lease-hs" "$d/LeaseEvidence.hs"
"$ghc" --make -O2 -Wall -hide-all-packages -package base -iarray/dex/validation/coverage -icompiler/pueir/kernel/src -icompiler/pueir/native/circuit -iverify/refinement -iruntime/orchestrator/shadow -outputdir "$out/ref-build" -main-is GenerationReference -o "$out/generation-reference" "$r/generation/GenerationReference.hs" array/dex/validation/coverage/Coverage.hs
"$out/generation-reference" cases > "$out/generation-cases.tsv"
"$cc" -std=c99 -pedantic -Wall -Wextra -Werror -O2 "$r/sovereign_orchestrator.c" "$r/narray.c" "$r/generation/cooling.c" "$r/deed/deed.c" "$r/crypto/sha256.c" "$r/crypto/vendor/monocypher.c" "$r/crypto/vendor/monocypher-ed25519.c" "$d/check_generation.c" -o "$out/generation"
export PLASMA_AUTHORITY="$out/authority" PLASMA_JOURNAL="$out/journal" PLASMA_LEASE_C="$out/lease-c" PLASMA_LEASE_HS="$out/lease-hs"
export PLASMA_POLICY="$root/$r/deed/deed-spec.lisp"
sha256sum -c "$r/deed/policy.sha256"
export PLASMA_POLICY_PIN=$(cut -d' ' -f1 "$r/deed/policy.sha256")
export PLASMA_SERIAL_START=1 PLASMA_EPOCH=1 PLASMA_LEASE_EXPIRY=150
empty=$(printf '' | sha256sum | cut -d' ' -f1)
# Existing exact Haskell rule table and generation; no new cellular semantics.
row=$(awk -F '\t' '$1=="local-rule-30"{print $6" "$7" "$8}' "$out/generation-cases.tsv")
read -r table initial reference <<EOF_ROW
$row
EOF_ROW
[ -n "$reference" ]
workers=2
printf 'case\tnative_exit\tgeneration_commits\tissued\tlive\tcommitted\tcancelled\n' > "$out/results.tsv"
setup() {
    name=$1
    case_dir="$out/$name"; mkdir "$case_dir"; mkdir -m700 "$case_dir/registry"
    export PLASMA_REGISTRY_ROOT="$case_dir/registry" PLASMA_REGISTRY=$(printf 'PLASMA-%s' "$name" | sha256sum | cut -d' ' -f1)
    export PLASMA_DEED_SOURCE="$case_dir"
    "$PLASMA_AUTHORITY" "$PLASMA_JOURNAL" "$PLASMA_REGISTRY_ROOT" "$PLASMA_REGISTRY" init 0 1 "$empty" "$empty" - - - >/dev/null
    # Synthetic independently sealed worker deeds supplied by the trusted fixture holder.
    "$out/lease-hs" fixture worker-a active compute,memory,verify - > "$case_dir/issue.tsv"
    "$out/lease-hs" fixture worker-b active compute,memory,verify - >> "$case_dir/issue.tsv"
    cp "$case_dir/issue.tsv" "$case_dir/current.tsv"
    printf '100\n' > "$case_dir/issue.time"; printf '101\n' > "$case_dir/current.time"
}
run() {
    label=$1 control=$2 expected_exit=$3 expected_state=$4 commits=$5
    attempt="$case_dir/$label"; mkdir "$attempt"
    rc=0
    "$out/generation" "$root/$d/host.sh" "$attempt" "$control" "$initial" "$table" "$reference" "$workers" > "$attempt/native.log" 2>&1 || rc=$?
    test "$rc" -eq "$expected_exit" || { cat "$attempt/native.log"; exit 1; }
    grep -Fx "GENERATION_RECORDS=$commits" "$attempt/native.log"
    "$PLASMA_JOURNAL" status "$PLASMA_REGISTRY_ROOT/$PLASMA_REGISTRY/journal" "$PLASMA_REGISTRY" > "$attempt/state.tsv"
    state=$(sed -n '1p' "$attempt/state.tsv" | tr '\t' ' ')
    test "$state" = "STATE 1 $expected_state" || { cat "$attempt/state.tsv"; exit 1; }
    printf '%s\t%s\t%s\t%s\n' "$label" "$rc" "$commits" "$(printf '%s' "$expected_state" | tr ' ' '\t')" >> "$out/results.tsv"
}
setup positive
run admitted normal 0 '2 0 2 0' 1
grep -Fx 'GATE_CALLS=1,1,0' "$case_dir/admitted/native.log"
grep -Fx "AUTHORITY_RECEIPT_SHA256=$(sha256sum "$case_dir/admitted/committed.tsv" | cut -d' ' -f1)" "$case_dir/admitted/native.log"
before=$(sha256sum "$PLASMA_REGISTRY_ROOT/$PLASMA_REGISTRY/journal")
run replay normal 1 '2 0 2 0' 0
grep -Fx 'GATE_CALLS=1,0,0' "$case_dir/replay/native.log"
test "$before" = "$(sha256sum "$PLASMA_REGISTRY_ROOT/$PLASMA_REGISTRY/journal")"
setup expired
printf '150\n' > "$case_dir/current.time"
run expired normal 1 '2 0 0 2' 0
grep -Fx '0	1	1' "$case_dir/expired/commit/decisions.tsv"
grep -Fx 'GATE_CALLS=1,1,1' "$case_dir/expired/native.log"
setup revoked
head -1 "$case_dir/issue.tsv" > "$case_dir/current.tsv"
"$out/lease-hs" fixture worker-b revoked compute,memory,verify - >> "$case_dir/current.tsv"
run revoked normal 1 '2 0 0 2' 0
grep -Fx '1	1	1' "$case_dir/revoked/commit/decisions.tsv"
grep -Fx 'GATE_CALLS=1,1,1' "$case_dir/revoked/native.log"
setup out-of-scope
run out-of-scope wrong-scope 1 '2 0 0 2' 0
grep -F 'NOT_LIVE_OR_BOUND' "$case_dir/out-of-scope/native.log"
grep -Fx 'GATE_CALLS=1,1,1' "$case_dir/out-of-scope/native.log"
setup swapped-workers
{ tail -1 "$case_dir/issue.tsv"; head -1 "$case_dir/issue.tsv"; } > "$case_dir/current.tsv"
run swapped-workers normal 1 '2 0 0 2' 0
grep -F 'NOT_LIVE_OR_BOUND' "$case_dir/swapped-workers/native.log"
setup insufficient-deed
"$out/lease-hs" fixture worker-a active compute,memory - > "$case_dir/issue.tsv"
head -1 "$case_dir/current.tsv" >> "$case_dir/issue.tsv"
run insufficient-deed normal 1 '0 0 0 0' 0
grep -Fx '0	1	1' "$case_dir/insufficient-deed/issue/decisions.tsv"
setup stale-epoch
export PLASMA_EPOCH=2
run stale-epoch normal 1 '0 0 0 0' 0
grep -F 'STALE_EPOCH' "$case_dir/stale-epoch/native.log"
cat "$out/results.tsv"
echo PLASMA_LEASE_RESEARCH_GATE=PASS
echo PRODUCTION_G7=UNSEALED
