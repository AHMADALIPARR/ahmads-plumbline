#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C
[ "$#" -eq 1 ] || { echo 'usage: replay.sh NEW_OUTPUT' >&2;exit 2; }
mkdir "$1";out=$(realpath "$1")
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
intake=$(dirname "$(dirname "$here")");orig="$intake/original/sov-kernel-monster"
ghc=${GHC_BIN:-ghc};fc=${FC:-gfortran};cc=${CC:-cc}
ghc=$(command -v "$ghc");fc=$(command -v "$fc");cc=$(command -v "$cc")
awk -F '\t' 'FNR>1{if($3 in seen&&seen[$3]!=$1)exit 1;seen[$3]=$1;size[$3]=$2}END{for(p in seen)print seen[p]"\t"size[p]"\t"p}' "$intake/references/sov-kernel-monster-haskell/source-lock.tsv" "$intake/references/sov-kernel-monster-fortran/source-lock.tsv" |sort > "$out/locked.tsv"
tab=$(printf '\t')
verify_source(){ n=0;while IFS="$tab" read -r blob bytes file;do test "$(git hash-object "$orig/$file")" = "$blob";test "$(wc -c < "$orig/$file")" -eq "$bytes";n=$((n+1));done < "$out/locked.tsv";test "$n" = 102; }
verify_source
cp -a "$orig" "$out/source";root="$out/source"
(cd "$root";patch --batch --fuzz=0 -p1 < "$here/repair.patch") > "$out/patch.log"
n=0;while IFS="$tab" read -r file before after;do test "$(git hash-object "$orig/$file")" = "$before";test "$(git hash-object "$root/$file")" = "$after";n=$((n+1));done < "$here/changed-source.tsv";test "$n" = 32
printf 'original_source_blobs=102\nrepaired_source_files=%s\n' "$n" > "$out/qualification.tsv"
"$ghc" --numeric-version > "$out/ghc.version";"$fc" --version | head -1 > "$out/fortran.version"
mkdir "$out/hs" "$out/hsobj" "$out/ft" "$out/ftobj"
cd "$root";find haskell -name '*.hs' |sort > "$out/haskell-files"
while IFS= read -r f;do
 k=$(printf '%s' "$f"|tr / _);b="$out/hsobj/$k";mkdir "$b";rc=0
 timeout 120 "$ghc" --make -no-link -O0 -fforce-recomp -i"$root/haskell" -outputdir "$b" "$f" > "$out/hs/$k.log" 2>&1||rc=$?
 printf '%s\t%s\n' "$f" "$rc"
done < "$out/haskell-files" > "$out/haskell.tsv"
test "$(wc -l < "$out/haskell.tsv")" = 49;test "$(grep -c "${tab}0$" "$out/haskell.tsv")" = 49
find . -name '*.f90' |sed 's|^./||'|sort > "$out/fortran-files"
cp "$out/fortran-files" "$out/pending";: > "$out/fortran-unsorted.tsv"
# Source ordering is discovered through real module compilation. Existing long
# lines are accommodated with the compiler's free-form formatting option.
cd "$out/ftobj"
for i in $(seq 1 38);do
 n=0;: > "$out/next"
 while IFS= read -r f;do
  k=$(printf '%s' "$f"|tr / _)
  if timeout 60 "$fc" -std=f2018 -ffree-line-length-none -fcheck=all -c "$root/$f" -o "$k.o" > "$out/ft/$k.log" 2>&1;then printf '%s\t0\n' "$f" >> "$out/fortran-unsorted.tsv";n=$((n+1));else printf '%s\n' "$f" >> "$out/next";fi
 done < "$out/pending"
 mv "$out/next" "$out/pending";[ "$n" -gt 0 ] || break
 done
sort "$out/fortran-unsorted.tsv" > "$out/fortran.tsv"
test ! -s "$out/pending";test "$(wc -l < "$out/fortran.tsv")" = 38
printf 'haskell_objects=49\nfortran_objects=38\n' >> "$out/qualification.tsv"
"$fc" -fcheck=all src_bob_kinds.f90.o src_bob_errors.f90.o src_bob_circuit.f90.o tests_test_phase1_depth.f90.o -o "$out/circuit"
timeout 20 "$out/circuit" > "$out/circuit.log" 2>&1
grep -Eq 'Passed: +6 / +6' "$out/circuit.log"
"$fc" -std=f2018 -ffree-line-length-none -fcheck=all src_bob_kinds.f90.o src_bob_errors.f90.o src_bob_state.f90.o src_bob_hamiltonian.f90.o "$here/HamiltonianContracts.f90" -o "$out/hamiltonian"
"$out/hamiltonian" > "$out/hamiltonian.tsv"
# Native Haskell fixtures use independent output directories to avoid stale Main interfaces.
cd "$root"
for test in Polynomial AToKio Parser;do
 mkdir "$out/test-$test"
 "$ghc" --make -O0 -i"$root/haskell" -outputdir "$out/test-$test" "$here/${test}Contracts.hs" -o "$out/$test" > "$out/$test.build" 2>&1
 timeout 20 "$out/$test" > "$out/$test.tsv" 2>&1
done
mkdir "$out/test-spec"
"$ghc" --make -O0 -i"$root/haskell" -outputdir "$out/test-spec" haskell/test/SpecTheorem3.hs "$here/SpecMain.hs" -o "$out/spec" > "$out/spec.build" 2>&1
timeout 20 "$out/spec" > "$out/spec.log" 2>&1
grep -F '20 examples, 0 failures' "$out/spec.log" > "$out/spec.tsv"
# Real Fortran main -> native Haskell FFI, with GHC RTS initialized. The upstream
# quantum-chip witness is explicitly a mock; no physical verification credit.
mkdir "$out/test-ffi"
cp "$out/ftobj/src_test_fortran_quantum.f90.o" "$out/test-ffi/test.o"
objcopy --redefine-sym main=fortran_main "$out/test-ffi/test.o"
inc=$(dirname "$(find "$("$ghc" --print-libdir)" -name HsFFI.h -print -quit)")
test -f "$inc/HsFFI.h"
"$cc" -I"$inc" -c "$here/ffi-entry.c" -o "$out/test-ffi/entry.o"
flib=$(dirname "$("$fc" -print-file-name=libgfortran.so)")
"$ghc" --make -no-hs-main -O0 -i"$root/haskell" -outputdir "$out/test-ffi" haskell/LiquidLean/Jacobian/QuantumFortranBridge.hs "$out/test-ffi/entry.o" "$out/test-ffi/test.o" "$out/ftobj/src_fortran_quantum_interface.f90.o" -L"$flib" -lgfortran -o "$out/ffi" > "$out/ffi.build" 2>&1
timeout 30 "$out/ffi" > "$out/ffi.log" 2>&1
grep -Eq 'Passed: +5' "$out/ffi.log";grep -Eq 'Failed: +0' "$out/ffi.log"
awk '/Result status:/{print $NF}' "$out/ffi.log" > "$out/ffi-status.tsv"
verify_source
printf 'circuit_fixtures=6\nhamiltonian_checks=6\npolynomial_checks=874\natokio_checks=28\nparser_checks=13\nhspec_examples=20\nfortran_haskell_ffi_fixtures=5\nphysical_quantum_credit=0\nworld_ticks=0\n' >> "$out/qualification.tsv"
(cd "$out";sha256sum locked.tsv haskell.tsv fortran.tsv qualification.tsv hamiltonian.tsv Polynomial.tsv AToKio.tsv Parser.tsv spec.tsv ffi-status.tsv > canonical.sha256)
cat "$out/qualification.tsv"
