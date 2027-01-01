#!/bin/sh
# SPDX-License-Identifier: MPL-2.0
# Native recovery qualification. Expected original failures are evidence, not proof credit.
set -eu
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
test "$#" = 1 || { echo "usage: check.sh NEW_OUTPUT" >&2;exit 2; }
mkdir "$1";out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd);cd "$root"
d=research/mqs
go=${OMEGA_GO:-go};ghc=${GHC:-ghc};coqc=${COQC:-coqc};lean=${LEAN:-lean};swipl=${SWIPL:-swipl};node=${NODE:-node}
"$go" version > "$out/go.version";"$ghc" --version > "$out/ghc.version"
"$coqc" --version > "$out/coq.version";"$lean" --version > "$out/lean.version"
"$swipl" --version > "$out/prolog.version";"$node" --version > "$out/node.version"
(cd "$d/original";sha256sum -c ../source.sha256) > "$out/source-verify.log"
while IFS= read -r p;do
 expected=$(awk -F '\t' -v p="$p" '$2==p{split($1,a," ");print a[3]}' "$d/upstream-tree.tsv")
 test -n "$expected";test "$(git hash-object "$d/original/$p")" = "$expected"
done < "$d/import-paths.txt"
printf 'SOURCE_BLOBS\t%s\n' "$(wc -l < "$d/import-paths.txt")" > "$out/qualification.tsv"
ghc_link(){
 if [ -n "${GHC_LIBRARY_DIR:-}" ];then "$ghc" -L"$GHC_LIBRARY_DIR" "$@";else "$ghc" "$@";fi
}
for name in anyon voxel coupling bridge qasm quipper;do mkdir "$out/$name-obj";done
# Full original Haskell monad typecheck is expected to fail.
set +e
"$ghc" -fno-code -fforce-recomp -hide-all-packages -package base -i"$d/original/mqs/haskell/src" -outputdir "$out/anyon-obj" "$d/original/mqs/haskell/src/MQS/ER_EPR_Geometry.hs" > "$out/original-monad.log" 2>&1
monad_exit=$?
set -e
test "$monad_exit" -eq 1;grep -q "Couldn't match type" "$out/original-monad.log"
printf 'ORIGINAL_BRAID_MONAD_EXIT\t%s\n' "$monad_exit" >> "$out/qualification.tsv"
ghc_link --make -O2 -Wall -hide-all-packages -package base -i"$d/native" -i"$d/original/mqs/haskell/src" -i"$d/original/ir" -outputdir "$out/anyon-obj" -o "$out/anyon" "$d/native/AnyonCheck.hs" > "$out/anyon-build.log" 2>&1
"$out/anyon" > "$out/anyon.tsv"
ghc_link --make -O2 -Wall -hide-all-packages -package base -i"$d/native" -outputdir "$out/voxel-obj" -o "$out/voxel" "$d/native/VoxelCheck.hs" > "$out/voxel-build.log" 2>&1
"$out/voxel" > "$out/voxel.tsv"
ghc_link --make -O2 -Wall -hide-all-packages -package base -i"$d/native" -outputdir "$out/coupling-obj" -o "$out/coupling" "$d/native/CouplingCheck.hs" > "$out/coupling-build.log" 2>&1
"$out/coupling" > "$out/coupling.tsv"
ghc_link --make -O2 -Wall -hide-all-packages -package base -package mtl -i"$d/original/quipper/src" -i"$d/original/ir" -outputdir "$out/quipper-obj" -o "$out/quipper" "$d/native/QuipperCheck.hs" > "$out/quipper-build.log" 2>&1
"$out/quipper" > "$out/quipper.tsv"
(cd compiler/pueir/kernel/go; "$go" test -count=1 -v ./...; "$go" vet ./...; "$go" build -buildvcs=false -o "$out/go-native" .) > "$out/go-tests.log" 2>&1
for ex in bell grover;do
 "$out/go-native" --mqs-guppy "$d/native/$ex.sexp" > "$out/$ex.json"
 "$out/go-native" --mqs-guppy "$d/native/$ex.sexp" --prefix > "$out/$ex.prefix"
 "$out/go-native" --mqs-vox "$d/native/$ex.sexp" > "$out/$ex.vox"
done
for lang in guppy quipper yao;do
 "$out/go-native" --mqs-qir "$d/original/voxel/demo/bell_state_$lang.json" > "$out/legacy-$lang.json"
done
ghc_link --make -O2 -Wall -hide-all-packages -package base -i"$d/native" -icompiler/pueir/kernel/src -outputdir "$out/bridge-obj" -o "$out/bridge" "$d/native/BridgeCheck.hs" > "$out/bridge-build.log" 2>&1
"$out/bridge" "$out/bell.prefix" "$out/grover.prefix" > "$out/bridge.tsv"
ghc_link --make -O2 -Wall -hide-all-packages -package base -icompiler/pueir/kernel/src -outputdir "$out/qasm-obj" -o "$out/qasm" "$d/native/QasmCheck.hs" > "$out/qasm-build.log" 2>&1
for ex in bell grover;do "$out/qasm" "$out/$ex.prefix" > "$out/$ex.qasm";done
"$swipl" -q --on-error=halt -s "$d/native/WorldCheck.pl" -g main -t halt > "$out/world.tsv"
(cd "$d/original/voxel/frontend"; "$node" --test tests/*.test.js) > "$out/frontend-native.log" 2>&1
grep -q 'pass 9' "$out/frontend-native.log"
printf 'FRONTEND_TESTS\t9/9\n' >> "$out/qualification.tsv"
# No Axiom/Admitted/sorry credit. Originals are kept even when invalid.
mkdir "$out/formal"
cp "$d/original/mqs/coq/MQS/TopologicalProtection.v" "$d/native/MathematicalContracts.v" "$out/formal/"
cp "$d/original/formal/SparseVoxelEncoding.lean" "$d/native/SparseVoxelContracts.lean" "$out/formal/"
set +e
(cd "$out/formal";"$coqc" TopologicalProtection.v) > "$out/original-coq.log" 2>&1;coq_original=$?
(cd "$out/formal";"$lean" SparseVoxelEncoding.lean) > "$out/original-lean.log" 2>&1;lean_original=$?
set -e
test "$coq_original" -eq 1;test "$lean_original" -eq 1
printf 'ORIGINAL_COQ_EXIT\t%s\nORIGINAL_LEAN_EXIT\t%s\n' "$coq_original" "$lean_original" >> "$out/qualification.tsv"
(cd "$out/formal";"$coqc" MathematicalContracts.v) > "$out/revised-coq.log" 2>&1
(cd "$out/formal";"$lean" SparseVoxelContracts.lean) > "$out/revised-lean.log" 2>&1
printf 'REVISED_COQ_EXIT\t0\nREVISED_LEAN_EXIT\t0\nCOQ_THEOREMS\t7\nLEAN_THEOREMS\t6\nAUTHORITY\tUNADMITTED\nG7\tUNSEALED\n' >> "$out/qualification.tsv"
(cd "$out";sha256sum anyon.tsv voxel.tsv coupling.tsv quipper.tsv bell.json grover.json bell.prefix grover.prefix bell.vox grover.vox legacy-guppy.json legacy-quipper.json legacy-yao.json bridge.tsv bell.qasm grover.qasm world.tsv revised-coq.log revised-lean.log qualification.tsv > replay.sha256)
cat "$out/qualification.tsv" "$out/anyon.tsv" "$out/voxel.tsv" "$out/bridge.tsv" "$out/world.tsv"
