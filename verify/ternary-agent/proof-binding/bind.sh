#!/bin/sh
# Verify a previously kernel-checked certificate identity under an external anchor.
# This is not a replacement for checking a new proof object.
set -eu
[ "$#" -eq 3 ] || exit 2
dir=$1 anchor=$2 digest=$3
[ -f "$dir/binding.tsv" ] && [ ! -L "$dir/binding.tsv" ] || exit 1
"$digest" "$dir/binding.tsv" "$anchor" || exit 1
files='isa.id claim.id FixtureProgram.v FixtureState.v GuardedMotif.v InstructionCheckpoint.v PublicFixture.v CheckClaim.v FixtureProgram.vo FixtureState.vo GuardedMotif.vo InstructionCheckpoint.vo PublicFixture.vo CheckClaim.vo'
[ "$(wc -l < "$dir/binding.tsv")" -eq 14 ] || exit 1
for f in $files; do
    [ -f "$dir/$f" ] && [ ! -L "$dir/$f" ] || exit 1
    expected=$(awk -F '\t' -v name="$f" '$1==name&&NF==2{print $2}' "$dir/binding.tsv")
    [ "${#expected}" -eq 64 ] || exit 1
    "$digest" "$dir/$f" "$expected" || exit 1
done
