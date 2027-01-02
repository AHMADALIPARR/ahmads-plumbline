#!/bin/sh
# Original supplied sources remain immutable and distinct from BOB IDE.
set -eu
umask 077
export LC_ALL=C
[ "$#" -eq 1 ] || { echo "usage: replay.sh NEW_OUTPUT" >&2;exit 2; }
mkdir "$1";out=$(realpath "$1");mkdir "$out/build"
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd);cd "$root"
d=runtime/janet/bob-reference
h=quantum/geometry/janet-black-hole
u=archive/upstream/user-supplied-janet
a=archive/upstream/bob-ide-janet
src="$a/original/quantum-piper/kernels/fortran/src"
b="$out/build"
janet=${JANET_BIN:-janet};fc=${FC:-gfortran};cc=${CC:-cc}
(cd "$u";sha256sum -c source.sha256) > "$out/supplied-source-check.tsv"
count=0;tab=$(printf '\t')
while IFS="$tab" read -r blob path;do
 test "$(git hash-object "$a/original/$path")" = "$blob";count=$((count+1))
done < "$a/source-lock.tsv"
test "$count" = 9
printf 'supplied_artifacts=3\nbob_ide_original_blobs=9\n' > "$out/qualification.tsv"
"$janet" -v > "$out/janet-version.tsv"
for file in bob_quantum.janet bh_arrays.janet.fragment;do
 rc=0;"$janet" "$u/original/$file" > "$out/original-$file.log" 2>&1||rc=$?
 test "$rc" -ne 0;grep -q 'splice can only be used' "$out/original-$file.log"
 printf '%s\t%s\n' "$file" "$rc" >> "$out/original-exits.tsv"
done
rc=0;"$cc" -std=c99 -fsyntax-only -x c "$a/original/quantum-piper/kernels/fortran/bob_quantum.h" > "$out/header.log" 2>&1||rc=$?
test "$rc" -ne 0;printf 'bob_ide_header_exit\t%s\n' "$rc" >> "$out/original-exits.tsv"
rc=0;(cd "$b";"$fc" -std=f2018 -fsyntax-only "$root/$src/bob_kinds.f90" "$root/$src/bob_errors.f90" "$root/$src/bob_state.f90") > "$out/state-original.log" 2>&1||rc=$?
test "$rc" -ne 0;grep -q 'isnan' "$out/state-original.log"
printf 'bob_ide_state_exit\t%s\n' "$rc" >> "$out/original-exits.tsv"
# Exact source-derived compatibility build (ISNAN -> standard IEEE_IS_NAN).
sed 's/use bob_errors/use bob_errors\n    use, intrinsic :: ieee_arithmetic, only: ieee_is_nan/;s/isnan(/ieee_is_nan(/g' "$src/bob_state.f90" > "$b/state-fixed.f90"
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all "$d/reference.c" -lm -o "$b/ref"
"$b/ref" > "$out/native-reference.tsv"
for mode in opt checked;do
 flags=-O2;[ "$mode" = opt ] || flags='-O0 -fcheck=all'
 (cd "$b";"$fc" -std=f2018 $flags -fwrapv -fPIC -shared "$root/$src/bob_kinds.f90" "$root/$src/bob_errors.f90" "$root/$src/bob_rng.f90" state-fixed.f90 "$root/$src/bob_gates.f90" "$root/$d/bridge.f90" -o "$mode.so")
 "$janet" "$d/replay.janet" "$b/$mode.so" > "$out/janet-$mode.tsv"
 awk -f "$d/compare.awk" "$out/native-reference.tsv" "$out/janet-$mode.tsv" > "$out/ffi-$mode.tsv"
done
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all "$h/reference.c" -lm -o "$b/bh-ref"
"$b/bh-ref" > "$out/bh-reference.tsv"
"$janet" "$h/replay.janet" > "$out/bh-janet.tsv"
awk -f "$h/compare.awk" "$out/bh-reference.tsv" "$out/bh-janet.tsv" > "$out/bh-qualification.tsv"
printf 'rng_exact=1024\nstate_amplitude_pairs=392\nstate_invalid_controls=33\nbh_rows=512\nbh_components=4608\nbh_invalid_controls=5\noriginal_abi_qualified=0\nnew_dependencies=0\nworld_ticks=0\n' >> "$out/qualification.tsv"
(cd "$out";sha256sum supplied-source-check.tsv qualification.tsv janet-version.tsv original-exits.tsv native-reference.tsv janet-opt.tsv janet-checked.tsv ffi-opt.tsv ffi-checked.tsv bh-reference.tsv bh-janet.tsv bh-qualification.tsv > canonical.sha256)
cat "$out/qualification.tsv" "$out/ffi-opt.tsv" "$out/bh-qualification.tsv"
