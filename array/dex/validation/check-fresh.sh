#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$root"
d=array/dex/validation
: "${DEX:?controller-pinned native executable}"
: "${DEX_ROOT:?pinned upstream tree}"
: "${DEX_SHA256:?independently recorded executable SHA256}"
: "${DEX_SOURCE_ARCHIVE:?original pinned source archive}"
: "${DEX_LLVM_ARCHIVE:?original LLVM 12 archive}"
: "${DEX_STACK_ARCHIVE:?original Stack archive}"
: "${DEX_LLVM_CONFIG:?native llvm-config path}"
: "${DEX_STACK:?native Stack path}"
GHC=${GHC:-ghc}; PATSCC=${PATSCC:-patscc}
[ "$#" = 1 ] || { echo 'usage: check-fresh.sh NEW_OUTPUT_DIR' >&2; exit 2; }
mkdir "$1"
out=$(CDPATH= cd -- "$1" && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT HUP INT TERM
sha256sum -c "$d/source.sha256"
sha256sum -c "$d/dex-native/source.sha256"
pin() { printf '%s  %s\n' "$1" "$2" | sha256sum -c -; }
pin fa3cdd55d1f14ad1f1cd52d52d665aac6bee1c8ef8420724f6bf71f866d8bb9b "$DEX_SOURCE_ARCHIVE"
pin a9ff205eb0b73ca7c86afc6432eed1c2d49133bd0d49e47b15be59bbf0dd292e "$DEX_LLVM_ARCHIVE"
pin 1fda71e657cd8d355625cc66b61b352699279dfee2664c014a392163bd19a952 "$DEX_STACK_ARCHIVE"
pin "$DEX_SHA256" "$DEX"
test "$("$DEX_LLVM_CONFIG" --version)" = 12.0.0
"$DEX_STACK" --version | grep -F 'Version 3.11.1'
test "$("$GHC" --numeric-version)" = 8.10.7
mkdir "$tmp/archive"
tar -xf "$DEX_SOURCE_ARCHIVE" -C "$tmp/archive"
pinned="$tmp/archive/dex-lang-25e2e389b90403ae2f8d67fb6d52f47d23c439ee"
(cd "$pinned" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$out/upstream-source.sha256"
(cd "$DEX_ROOT" && sha256sum -c "$out/upstream-source.sha256") > "$out/upstream-source.log"
pin 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d "$DEX_ROOT/src/lib/dexrt.bc"
# Native checker owns invocation and captures all outputs. Capture output
# separately so a failure cannot be passed through a pipeline.
sh "$d/dex-native/check.sh" "$out/native" > "$out/native.log"
"$GHC" --make -Wall -O2 -hide-all-packages -package base -i"$d" -icompiler/pueir/closure/src -icompiler/pueir/native/circuit -icompiler/pueir/kernel/src -icompiler/pueir/frontend -iquantum/circuits -iverify/refinement -outputdir "$tmp/compare" -o "$tmp/comparator" "$d/Compare.hs"
"$tmp/comparator" fresh "$out/native" > "$out/numerical.tsv"
"$GHC" --make -Wall -O2 -hide-all-packages -package base -icompiler/pueir/native/circuit -icompiler/pueir/kernel/src -icompiler/pueir/frontend -iquantum/circuits -iverify/refinement -outputdir "$tmp/ref6" -o "$tmp/driver6" compiler/pueir/native/equivalence/hs/Main6.hs
"$GHC" --make -Wall -O2 -hide-all-packages -package base -icompiler/pueir/native/semantic-closure/hs -icompiler/pueir/native/circuit -icompiler/pueir/kernel/src -icompiler/pueir/frontend -iquantum/circuits -iverify/refinement -outputdir "$tmp/ref5" -o "$tmp/driver5" compiler/pueir/native/semantic-closure/hs/Main5.hs
mkdir -p "$tmp/run/equivalence/hs" "$tmp/run/equivalence/dex" "$tmp/run/semantic-closure/hs" "$tmp/run/semantic-closure/fixtures" "$tmp/run/dex"
for x in CA8 CABoundary Life512 LifeBoundary; do cp "$out/native/$x.out" "$tmp/run/equivalence/dex/"; done
for x in rule30 rule90 bell compose kronecker life CAReconcile Life2D; do cp "$out/native/$x.out" "$tmp/run/dex/"; done
cp compiler/pueir/native/semantic-closure/fixtures/unified.sexp "$tmp/run/semantic-closure/fixtures/"
(cd "$tmp/run/equivalence/hs" && "$tmp/driver6" all) > "$out/reference6.log"
set +e
(cd "$tmp/run/semantic-closure/hs" && "$tmp/driver5" fixtures5) > "$out/reference5.log"
legacy_rc=$?
set -e
grep -F 'checks passed: 37, failed: 0' "$out/reference6.log"
# Legacy Bell/Kronecker tolerance is diagnostic only. Their independent
# kernel results are compared by the new strict comparator above.
test "$(grep -Ec "^(PASS|FAIL) fixtures5:" "$out/reference5.log")" = 13
if [ "$legacy_rc" != 0 ]; then
  grep "^FAIL " "$out/reference5.log" > "$out/legacy-tolerance-failures.log"
  if grep -vE "^FAIL fixtures5: (bell-state amplitudes|tensor kronecker)" "$out/legacy-tolerance-failures.log"; then exit 1; fi
fi
pin "$DEX_SHA256" "$DEX"
sha256sum -c "$d/source.sha256" >/dev/null
(cd "$DEX_ROOT" && sha256sum -c "$out/upstream-source.sha256") >/dev/null
# Independent controller record, not Dex-supplied gate flags.
{
printf 'DEX_COMMIT\t25e2e389b90403ae2f8d67fb6d52f47d23c439ee\nDEX_BINARY_SHA256\t%s\nLLVM\t12.0.0\nSTACK\t3.11.1\nGHC\t8.10.7\n' "$DEX_SHA256"
printf 'FLAGS\t--system-ghc --flag llvm-hs:-shared-llvm; CPU LLVM; DEX_ALLOW_CONTRACTIONS=0\n'
for x in numerical.tsv reference5.log reference6.log native.log upstream-source.sha256; do sha256sum "$out/$x"; done
} > "$out/qualification-reference.tsv"
"$GHC" --make -Wall -O2 -hide-all-packages -package base -iverify/omega -icompiler/pueir/common/src -outputdir "$tmp/admission" -o "$tmp/admit" "$d/Admission.hs"
(cd "$tmp" && "$PATSCC" -DATS_MEMALLOC_LIBC -IATS "$root/verify/linear" -I"$root/verify/linear" -o wire "$root/verify/linear/linear_proofs.dats" "$root/verify/linear/wire_boundary.c" "$root/verify/contracts/wire.dats")
mkdir "$out/authority"
"$tmp/admit" fresh "$out/authority" "$out/numerical.tsv" "$out/qualification-reference.tsv" "$out/native" > "$out/authority/gates.tsv"
tab=$(printf '\t')
while IFS="$tab" read -r id prov execution translation math auth digest allowed; do
  expected=REJECT; [ "$allowed" = 0 ] || expected=ACCEPT
  actual=$("$tmp/wire" "$id" 1 "$digest" "$out/authority/$id.reference" "$out/authority/$id.reference")
  test "$actual" = "$expected"
  printf '%s\t%s\n' "$id" "$actual"
done < "$out/authority/gates.tsv" > "$out/authority/decisions.tsv"
printf 'NATIVE_DEX_QUALIFICATION=PASS\n'
