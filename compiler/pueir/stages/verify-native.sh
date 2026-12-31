#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
# Native stage replay, independent Go transition replay and mutation tests.
# Formal Liquid obligations remain in verify.sh; this gate does not credit them.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
work="$root/compiler/pueir/stages"
go_dir="$root/compiler/pueir/kernel/go"
ghc=${OMEGA_GHC:-ghc}
go=${OMEGA_GO:-go}
for tool in "$ghc" "$go"; do
  command -v "$tool" >/dev/null 2>&1 || { echo "Missing tool: $tool" >&2; exit 1; }
done
"$ghc" --numeric-version
"$go" version
tmp=$(mktemp -d "${TMPDIR:-/tmp}/plumbline-omega.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
# Disable dependency downloads. The Go verifier imports only its standard library.
export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOFLAGS=
export GOCACHE="${GOCACHE:-$tmp/gocache}"
export GOPATH="${GOPATH:-$tmp/gopath}"
cd "$work"
mkdir -p "$tmp/objects"
for driver in OmegaDriver Sha256KatDriver NativeCompilerDriver OmegaFieldDriver OmegaPolyDriver OmegaResonanceDriver OmegaPrimeMaskDriver OmegaBoundaryDriver OmegaPirtmDriver OmegaQuantumDriver OmegaPaperDriver OmegaAdapterDriver ConsumerDemo; do
  out="$tmp/$driver"
  mkdir -p "$out"
  # Every driver owns Main; other freshly built dependency objects are reused.
  rm -f "$tmp/objects/Main.hi" "$tmp/objects/Main.o"
  source="$work/$driver.hs"
  if [ "$driver" = OmegaDriver ] || [ "$driver" = Sha256KatDriver ]; then source="$root/verify/omega/$driver.hs"; fi
  "$ghc" --make -Wall -Werror -Wno-error=incomplete-uni-patterns -O2 -hide-all-packages -package base \
    -i"$work" -i"$root/verify/omega" -i"$root/quantum/utqc/hs" \
    -i"$root/runtime/vortex" -i"$root/compiler/pueir/common/src" \
    -i"$root/compiler/pueir/native/circuit" -i"$root/compiler/pueir/kernel/src" \
    -hidir "$tmp/objects" -odir "$tmp/objects" -o "$out/run" "$source" >"$out/build.log" 2>&1 || { cat "$out/build.log" >&2; exit 1; }
  grep -A4 "warning:" "$out/build.log" || true
  "$out/run" >"$out/run.log" 2>&1 || { cat "$out/run.log" >&2; exit 1; }
  printf '%s: ' "$driver"; tail -n 1 "$out/run.log"
done
for name in OmegaGadtNegative OmegaGadtNeg1 OmegaGadtNeg2 OmegaGadtNeg3 OmegaGadtNeg4 OmegaGadtNeg5 OmegaGadtNeg6 OmegaGadtNeg7; do
  if "$ghc" -Wall -hide-all-packages -package base -i"$tmp/objects" -hidir "$tmp/objects" -odir "$tmp/objects" -c "$root/verify/omega/$name.hs" >"$tmp/$name.log" 2>&1; then
    echo "FAIL: $name compiled" >&2; exit 1
  fi
  expected="Couldn.t match"
  if [ "$name" = OmegaGadtNeg6 ]; then expected="Illegal term-level use of the type constructor or class"; fi
  if ! grep -q "$expected" "$tmp/$name.log" &&
     ! { [ "$name" = OmegaGadtNeg6 ] &&
         awk '/Data constructor not in scope:$/ { getline; if ($0 ~ /^[[:space:]]+Stage[[:space:]]*$/) found=1 } END { exit !found }' "$tmp/$name.log"; }; then
    cat "$tmp/$name.log" >&2; exit 1
  fi
  echo "$name: invalid phase construction rejected"
done
cd "$go_dir"
"$go" test -count=1 ./...
"$go" vet ./...
# All three fresh input circuits must replay. Keep raw records distinct
# and verify the documented collision of S5-S8 (not semantic equivalence).
for n in 1 2 4; do
  "$tmp/NativeCompilerDriver/run" --trace "$n" >"$tmp/live-$n.trace"
  "$go" run . --omega-trace "$tmp/live-$n.trace" >"$tmp/go-live-$n.log"
  printf 'DemonHole N=%s\n' "$n"
  cat "$tmp/go-live-$n.log"
  grep -qx "BDD_TARGET_TRUTH_TABLE=true" "$tmp/go-live-$n.log"
  head -n 1 "$tmp/live-$n.trace" >"$tmp/raw-$n"
  tail -n 4 "$tmp/live-$n.trace" >"$tmp/derived-$n"
done
for pair in "1 2" "1 4" "2 4"; do
  set -- $pair
  if cmp -s "$tmp/raw-$1" "$tmp/raw-$2"; then
    echo "FAIL: distinct raw record witness collapsed" >&2; exit 1
  fi
  cmp "$tmp/derived-$1" "$tmp/derived-$2"
done
printf 'DISTINCT_RAW_DERIVED_COLLISION=VERIFIED\nNATIVE_AND_GO_REPLAY=PASS\nFORMAL_LIQUID_GATE=SEPARATE\n'
