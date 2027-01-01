#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
export LC_ALL=C
umask 077
[ "$#" = 1 ] || { echo 'usage: verify.sh NEW_OUTPUT (CC/AR/NM/READELF/RUNNER optional)' >&2;exit 2; }
out=$(realpath -m "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=research/oneiric/parrmath/portable
cc=${CC:-cc};nm=${NM:-nm};readelf=${READELF:-readelf}
sh "$d/build.sh" "$out"
"$nm" -D --defined-only "$out/libparrmath.so" | awk '{print $NF}' | sort > "$out/exports.tsv"
printf '%s\n' parr_aes_inv_sbox parr_aes_sbox parr_gf_inv parr_gf_mul > "$out/expected-exports.tsv"
cmp "$out/exports.tsv" "$out/expected-exports.tsv"
"$readelf" -h "$out/libparrmath.so" > "$out/elf-header.txt"
"$readelf" -d "$out/libparrmath.so" > "$out/elf-dynamic.txt"
"$readelf" -d "$out/libparrmath.so"|awk '/NEEDED/{print}' > "$out/needed.txt"
"$cc" ${CC_SETUP_FLAGS:-} ${LINK_SETUP_FLAGS:-} -std=c99 -O3 -Wall -Wextra -Werror -pedantic -I"$out" -I"$d" "$d/check-abi.c" "$out/libparrmath.a" -o "$out/check-static"
"$cc" ${CC_SETUP_FLAGS:-} ${LINK_SETUP_FLAGS:-} -std=c99 -O3 -Wall -Wextra -Werror -pedantic -I"$out" -I"$d" "$d/check-abi.c" -L"$out" -lparrmath -Wl,-rpath,'$ORIGIN' -o "$out/check-shared"
run() { if [ -n "${RUNNER:-}" ];then "$RUNNER" "$@";else "$@";fi; }
run "$out/check-static" > "$out/static.tsv"
run "$out/check-shared" > "$out/shared.tsv"
cmp "$out/static.tsv" "$out/shared.tsv"
awk -F '\t' '$1=="M"{m++}$1=="I"{i++}$1=="S"{s++}$1=="R"{r++}$1=="INVALID_ARGUMENT_CONTROLS"{if($2!="9/9")exit 1;n++}END{if(m!=65536||i!=256||s!=256||r!=256||n!=1)exit 1;printf "MULTIPLICATION\t%d\nINVERSE\t%d\nSBOX_FORWARD\t%d\nSBOX_REVERSE\t%d\nINVALID_ARGUMENTS\t9/9\n",m,i,s,r}' "$out/static.tsv" > "$out/qualification.tsv"
for linkage in static shared;do
 for rep in 1 2 3 4 5;do
  start=$(date +%s%N);run "$out/check-$linkage" bench > "$out/$linkage-bench-$rep.tsv"
  printf '%s\t%s\t%s\n' "$linkage" "$rep" "$(( $(date +%s%N)-start ))" >> "$out/timings.tsv"
  cmp "$out/static-bench-1.tsv" "$out/$linkage-bench-$rep.tsv"
 done
done
printf 'STATIC_BYTES\t%s\nSHARED_BYTES\t%s\n' "$(wc -c < "$out/libparrmath.a")" "$(wc -c < "$out/libparrmath.so")" > "$out/sizes.tsv"
(cd "$out";sha256sum core.inc static.tsv shared.tsv exports.tsv qualification.tsv static-bench-1.tsv > replay.sha256)
cat "$out/qualification.tsv" "$out/sizes.tsv"
