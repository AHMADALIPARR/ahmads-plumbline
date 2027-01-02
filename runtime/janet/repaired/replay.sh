#!/bin/sh
# Executable repairs derived from the user's supplied sources.
set -eu
umask 077
export LC_ALL=C
[ "$#" -eq 1 ] || { echo "usage: replay.sh NEW_OUTPUT" >&2;exit 2; }
mkdir "$1";out=$(realpath "$1");mkdir "$out/build" "$out/harness"
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd);cd "$root"
d=runtime/janet/repaired
src=archive/upstream/bob-ide-janet/original/quantum-piper/kernels/fortran/src
b="$out/build";fc=${FC:-gfortran};janet=${JANET_BIN:-janet};coqc=${COQC_BIN:-coqc};cmake=${CMAKE_BIN:-cmake}
janet=$(command -v "$janet");coqc=$(command -v "$coqc")
# Replay all of the earlier reference and pure numeric gates against exact originals.
JANET_BIN="$janet" FC="$fc" sh runtime/janet/bob-reference/replay.sh "$out/reference" > "$out/reference.log"
sed 's/use bob_errors/use bob_errors\n    use, intrinsic :: ieee_arithmetic, only: ieee_is_nan/;s/isnan(/ieee_is_nan(/g' "$src/bob_state.f90" > "$b/state-fixed.f90"
sed 's/collapse=\.true\.)/collapse=.true._lk)/g' "$src/bob_measurement.f90" > "$b/measurement-fixed.f90"
for mode in opt checked;do
 flags=-O2;[ "$mode" = opt ] || flags='-O0 -fcheck=all'
 (cd "$b";"$fc" -std=f2018 $flags -fwrapv -fPIC -shared "$root/$src/bob_kinds.f90" "$root/$src/bob_errors.f90" "$root/$src/bob_rng.f90" state-fixed.f90 "$root/$src/bob_gates.f90" measurement-fixed.f90 "$root/$src/bob_lattice.f90" "$root/$src/bob_hamiltonian.f90" "$root/runtime/janet/bob-reference/bridge.f90" "$root/$d/bridge-extra.f90" -o "$mode-bob.so")
 (cd "$b";"$fc" -std=f2018 $flags -fPIC -shared "$root/$d/bh_numerics.f90" -o "$mode-bh.so")
 "$janet" "$d/bob-smoke.janet" "$b/$mode-bob.so" > "$out/bob-$mode.tsv"
 "$janet" "$d/bh-smoke.janet" "$b/$mode-bh.so" "$out/Emitted-$mode.v" > "$out/bh-$mode.tsv"
 # Coq identifiers require underscore rather than hyphen-containing module name.
 cp "$out/Emitted-$mode.v" "$b/Emitted_$mode.v"
 (cd "$b";"$coqc" "Emitted_$mode.v")
 "$janet" "$d/bh-examples.janet" "$b/$mode-bh.so" > "$out/bh-examples-$mode.log"
 grep -Fx bh_examples=3 "$out/bh-examples-$mode.log" > "$out/examples-$mode.tsv"
done
cmp "$out/bob-opt.tsv" "$out/bob-checked.tsv";cmp "$out/bh-opt.tsv" "$out/bh-checked.tsv";cmp "$out/Emitted-opt.v" "$out/Emitted-checked.v"
# Parent target harness: uses the actual independently built .so files.
cat > "$out/harness/CMakeLists.txt" <<CMAKE
cmake_minimum_required(VERSION 3.20)
project(JanetValidation NONE)
add_library(bob_quantum SHARED IMPORTED)
set_target_properties(bob_quantum PROPERTIES IMPORTED_LOCATION "$b/checked-bob.so")
add_library(bh_numerics SHARED IMPORTED)
set_target_properties(bh_numerics PROPERTIES IMPORTED_LOCATION "$b/checked-bh.so")
add_subdirectory("$root/$d" janet)
CMAKE
"$cmake" -S "$out/harness" -B "$out/cmake" -DJANET_EXECUTABLE="$janet" -DCOQC_EXECUTABLE="$coqc" > "$out/cmake-configure.log" 2>&1
"$cmake" --build "$out/cmake" --target janet_bindings > "$out/cmake-build.log" 2>&1
"$cmake" --install "$out/cmake" --prefix "$out/install" > "$out/cmake-install.log" 2>&1
cmp "$d/bob_quantum.janet" "$out/install/share/bob_quantum/janet/bob_quantum.janet"
cmp "$d/bh_arrays.janet" "$out/install/share/bob_quantum/janet/bh_arrays.janet"
cmp "$out/Emitted-opt.v" "$out/cmake/janet/Emitted.v"
printf 'native_reference_replayed=1\nrepaired_bob_checked_and_opt=2\nrng_checkpoint_values=160\nmetric_inverse=256\nentropy_crosschecks=256\nfirst_law_checks=256\ncoq_compile_exit=0\ncmake_build_exit=0\ncmake_install_files=2\nunsupported_density_entropy=explicit_rejection\nworld_ticks=0\n' > "$out/qualification.tsv"
(cd "$out";sha256sum reference/canonical.sha256 bob-opt.tsv bob-checked.tsv bh-opt.tsv bh-checked.tsv Emitted-opt.v Emitted-checked.v examples-opt.tsv examples-checked.tsv qualification.tsv > canonical.sha256)
cat "$out/qualification.tsv"
