#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
d=array/dex/validation/dex-native
: "${DEX:?set DEX to the verified native executable}"
: "${DEX_ROOT:?set DEX_ROOT to the pinned upstream source/data directory}"
: "${DEX_SHA256:?set DEX_SHA256 to the independently recorded native executable digest}"
[ "$#" = 1 ] || { echo 'usage: check.sh NEW_OUTPUT_DIR' >&2; exit 2; }
mkdir "$1"
out=$(CDPATH= cd -- "$1" && pwd)
sha256sum -c "$d/source.sha256"
printf '%s  %s\n' "$DEX_SHA256" "$DEX" | sha256sum -c -
export LC_ALL=C.UTF-8 DEX_ALLOW_CONTRACTIONS=0 dex_datadir="$DEX_ROOT"
native() { timeout 120 "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$1"; }
run() {
  name=$1 src=$2 expected=$3
  native "$src" > "$out/$name.out" 2> "$out/$name.err"
  # Dex can return exit 0 after rejecting code. Compare the actual trace.
  test -s "$out/$name.out"
  grep '^> ' "$out/$name.out" > "$out/$name.values"
  grep '^> ' "$expected" > "$out/$name.expected"
  test "$(wc -l < "$out/$name.values")" = "$(wc -l < "$out/$name.expected")"
  if grep -Ei "parse error|type error|compiler error|not in scope" "$out/$name.out" "$out/$name.err"; then exit 1; fi
  bytes=0; values=0
  if cmp -s "$expected" "$out/$name.out"; then bytes=1; fi
  if cmp -s "$out/$name.expected" "$out/$name.values"; then values=1; fi
  printf "%s\t%s\t%s\t%s\n" "$name" "$(sha256sum "$out/$name.out" | cut -d' ' -f1)" "$bytes" "$values"
}
for n in bell compose kronecker life rule30 rule90; do
  run "$n" "compiler/pueir/closure/dex/$n.dx" "compiler/pueir/native/dex/$n.out"
done
for n in CAReconcile Life2D; do
  run "$n" "compiler/pueir/native/dex/$n.dx" "compiler/pueir/native/dex/$n.out"
done
for n in CA8 CABoundary Life512 LifeBoundary; do
  run "$n" "compiler/pueir/native/equivalence/dex/$n.dx" "compiler/pueir/native/equivalence/dex/$n.out"
done
# Mutate only matrix input A00=1 -> 2; exact new result 24,28,43,50.
sed 's/then 1\.0 else 2\.0/then 2.0 else 2.0/' compiler/pueir/closure/dex/compose.dx >"$out/compose-perturbed.dx"
native "$out/compose-perturbed.dx" >"$out/compose-perturbed.out" 2>"$out/compose-perturbed.err"
grep -x '> \[\[24\., 28\.\], \[43\., 50\.\]\]' "$out/compose-perturbed.out"
# Change seed position only. Synchronous Rule30 and Rule90 on same ring.
sed 's/initAt 0/initAt 5/' compiler/pueir/native/equivalence/dex/CABoundary.dx >"$out/CA-perturbed.dx"
native "$out/CA-perturbed.dx" >"$out/CA-perturbed.out" 2>"$out/CA-perturbed.err"
grep -x '> \[False, False, False, False, True, True, True, False, False, False, False\]' "$out/CA-perturbed.out"
grep -x '> \[False, False, False, False, True, False, True, False, False, False, False\]' "$out/CA-perturbed.out"
# Existing LifeLocal function, distinct alive input, 2 neighbors.
sed '/^for a:/,$d' compiler/pueir/native/equivalence/dex/Life512.dx >"$out/life-perturbed.dx"
printf '%s\n' 'lifeLocal False True True False False False False False False' 'lifeLocal True True True False False False False False False' >> "$out/life-perturbed.dx"
native "$out/life-perturbed.dx" >"$out/life-perturbed.out" 2>"$out/life-perturbed.err"
grep '^> ' "$out/life-perturbed.out" > "$out/life-perturbed.values"
printf '> False\n> True\n' > "$out/life-perturbed.expected"
cmp "$out/life-perturbed.expected" "$out/life-perturbed.values"
# Historical identity is explicitly not a Life implementation.
grep -Fx '> [False, True, False, False, True, False, False, True, False]' "$out/life.out"
printf 'NATIVE_FIXTURES_EXECUTED=12/12\nNATIVE_INPUT_DEPENDENCE=3/3\nHISTORICAL_IDENTITY_MISMATCH=PRESERVED\n'
