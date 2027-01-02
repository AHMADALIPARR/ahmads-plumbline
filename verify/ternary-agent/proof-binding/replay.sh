#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo=$(CDPATH= cd -- "$here/../../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
cd "$work"
cp "$here"/*.v .
cc=${CC:-gcc}
crypto="$repo/runtime/orchestrator/resonance/crypto"
"$cc" -std=c99 -Wall -Wextra -Werror -O2 -I"$crypto" "$here/digest.c" "$crypto/sha256.c" -o digest
for module in GuardedMotif InstructionCheckpoint FixtureProgram FixtureState PublicFixture CheckClaim; do
    coqc "$module.v"
done
{
    echo 'Require Import GuardedMotif InstructionCheckpoint PublicFixture.'
    for f in GuardedMotif.v InstructionCheckpoint.v PublicFixture.v; do
        awk '/^(Lemma|Theorem) /{gsub(/:$/,"",$2);print "Print Assumptions " $2 "."}' "$f"
    done
} > Assumptions.v
coqc Assumptions.v > assumptions.log
closed=$(grep -c '^Closed under the global context' assumptions.log)
[ "$closed" -eq 18 ] && [ "$(wc -l < assumptions.log)" -eq 18 ]
coqchk GuardedMotif InstructionCheckpoint FixtureProgram FixtureState PublicFixture CheckClaim > coqchk.log 2>&1
grep -q 'Modules were successfully checked' coqchk.log
# Test real Coq type applicability: unrelated valid theorem, altered program,
# and altered initial state, not merely digest differences.
printf 'Require Import GuardedMotif PublicFixture.\nDefinition bad : RequiredClaim := guarded_fast_exact.\n' > WrongClaim.v
# These new definitions use the pinned specification except at the altered interface.
cat > WrongProgram.v <<'COQ'
Require Import ZArith List InstructionCheckpoint PublicFixture FixtureState.
Import ListNotations.
Open Scope Z_scope.
Definition altered : list Instruction := [[(0%nat,99)]].
Definition bad : run_original 12 1 0 0 1 (-1) initial altered = expected := proj1 public_fixture.
COQ
cat > WrongState.v <<'COQ'
Require Import ZArith List InstructionCheckpoint PublicFixture FixtureProgram.
Import ListNotations.
Open Scope Z_scope.
Definition changed := make_state 7 [].
Definition bad : run_original 12 1 0 0 1 (-1) changed program = expected := proj1 public_fixture.
COQ
for c in WrongClaim WrongProgram WrongState; do
    if coqc "$c.v" >"$c.log" 2>&1; then echo "UNEXPECTED_ACCEPT $c"; exit 1; fi
    grep -q 'expected to have type' "$c.log"
done
printf 'ABSTRACT_PROJECTION_ISA_V1\n' > isa.id
printf 'PublicFixture.public_fixture:RequiredClaim\n' > claim.id
files='isa.id claim.id FixtureProgram.v FixtureState.v GuardedMotif.v InstructionCheckpoint.v PublicFixture.v CheckClaim.v FixtureProgram.vo FixtureState.vo GuardedMotif.vo InstructionCheckpoint.vo PublicFixture.vo CheckClaim.vo'
mkdir pinned candidate
for f in $files; do
    cp "$f" pinned/
    printf '%s\t%s\n' "$f" "$(./digest "$f")"
done > pinned/binding.tsv
anchor=$(./digest pinned/binding.tsv)
sh "$here/bind.sh" pinned "$anchor" "$work/digest"
rejects=0
for target in isa.id claim.id FixtureProgram.v FixtureState.v GuardedMotif.v InstructionCheckpoint.v PublicFixture.vo CheckClaim.vo; do
    cp pinned/* candidate/
    case "$target" in PublicFixture.vo) cp pinned/GuardedMotif.vo "candidate/$target";; *) printf 'X' >> "candidate/$target";; esac
    if sh "$here/bind.sh" candidate "$anchor" "$work/digest"; then exit 1; fi
    awk -F '\t' -v f="$target" -v d="$(./digest "candidate/$target")" 'BEGIN{OFS="\t"} $1==f{$2=d} {print}' candidate/binding.tsv > candidate/changed.tsv
    mv candidate/changed.tsv candidate/binding.tsv
    if sh "$here/bind.sh" candidate "$anchor" "$work/digest"; then exit 1; fi
    rejects=$((rejects+2))
done
echo "CLOSED_STATEMENTS=$closed"
echo 'KERNEL_CHECK=PASS'
echo 'INSTRUCTION_AND_CHECKPOINT_FIXTURE=PASS'
echo 'TYPE_APPLICABILITY_REJECTED=3/3'
echo "SUBSTITUTION_AND_REBINDING_REJECTED=$rejects/16"
# Timing lanes are only a local comparison of fresh fixture proof compilation
# versus rechecking identities of an already kernel-checked certificate.
# Never treat this cache hit as a fresh proof check.
for i in 1 2 3 4 5; do
    start=$(date +%s%N)
    coqc PublicFixture.v
    stop=$(date +%s%N)
    a=$((stop-start))
    start=$(date +%s%N)
    sh "$here/bind.sh" pinned "$anchor" "$work/digest"
    stop=$(date +%s%N)
    echo "BENCHMARK_NS $i $a $((stop-start))"
done
