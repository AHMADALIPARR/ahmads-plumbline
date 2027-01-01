#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
[ "$#" = 3 ] || { echo 'usage: native-build.sh VERIFIED_ARCHIVE_ROOT GENERATED_GODOT_SDK NEW_BUILD' >&2;exit 2; }
a=$(realpath "$1");sdk=$(realpath "$2");mkdir "$3";out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd);cd "$root"
d=research/oneiric/dreamplanet
cc=${CC:-cc};cxx=${CXX:-c++}
test "$(jq -r .header.precision "$sdk/extension_api.json")" = single
[ "$(jq -r '.header.version_major|tostring' "$sdk/extension_api.json")" = 4 ]
[ "$(jq -r '.header.version_minor|tostring' "$sdk/extension_api.json")" = 8 ]
[ "$(jq -r '.builtin_class_sizes[]|select(.build_configuration=="float_64")|.sizes[]|select(.name=="StringName" or .name=="String" or .name=="Variant")|.size' "$sdk/extension_api.json"|paste -sd, -)" = 8,8,24 ]
for lane in sta001 vasm001 parr oneiric;do (cd "$a/$lane";sha256sum -c archive.sha256) > "$out/$lane.verify.log";done
st="$a/sta001/integrated/rule90";o="$a/oneiric/oneiric-final2";v="$a/vasm001"
cmp "$st/haskell.tsv" "$st/lisp.tsv";cmp "$st/dex.tsv" "$st/dex-reference.tsv"
# The exact original table comes from the eight native/Go-admitted training rows.
awk -F '\t' 'length($2)!=3||length($3)!=3{exit 1}{i=4*substr($2,1,1)+2*substr($2,2,1)+substr($2,3,1);if(seen[i]++)exit 1;t[i]=substr($3,2,1)}END{if(NR!=8)exit 1;printf "static const uint8_t qualified_rule90[8]={";for(i=0;i<8;i++){if(!seen[i])exit 1;printf "%s%s",i?",":"",t[i]}print "};"}' "$o/train.tsv" > "$out/fixtures.inc"
awk -f "$d/prepare.awk" "$st/haskell.tsv" > "$out/scenarios.tsv"
printf 'struct scenario {unsigned width,ticks;const char *states;};\nstatic const scenario scenarios[]={\n' >> "$out/fixtures.inc"
awk -F '\t' '{printf "{%d,12,\"%s\"},\n",$2,$4}' "$out/scenarios.tsv" >> "$out/fixtures.inc"
printf '};\nstatic const char *vm_names[]={"poly01.elf","poly02.elf"};\nstatic const char *vm_hashes[]={' >> "$out/fixtures.inc"
mkdir "$out/fixtures"
for name in poly01 poly02;do cp "$v/native-fresh/images/$name.elf" "$out/fixtures/";printf '"%s",' "$(sha256sum "$out/fixtures/$name.elf"|cut -d' ' -f1)" >> "$out/fixtures.inc";done
printf '};\n' >> "$out/fixtures.inc"
# Reuse the already built portable static library, verified by archive hash.
cp "$a/parr/parr-native-final2/libparrmath.a" "$a/parr/parr-native-final2/parrmath.h" "$out/"
r=runtime/orchestrator/resonance
u=archive/upstream/vanishing-calculator/original/vanish-lisp
vr=kernel/calculus/vanishing/vasm002/resident
# Original build procedure generates the exact unchanged VM dispatch and lifecycle adapter.
sh "$vr/build.sh" "$u" "$out/vanish" > "$out/vanish-build.log" 2>&1
mkdir "$out/obj"
for p in "$r/sovereign_orchestrator.c" "$r/narray.c" "$r/deed/deed.c" "$r/generation/cooling.c" "$r/crypto/sha256.c" "$r/crypto/vendor/monocypher.c" "$r/crypto/vendor/monocypher-ed25519.c"; do
 obj="$out/obj/so-$(basename "$p" .c).o"
 "$cc" -std=c99 -O2 -fPIC -Wall -Wextra -Werror -pedantic -I"$r" -c "$p" -o "$obj"
done
for p in "$vr/resident.c" "$out/vanish/poly-resident.c" "$u/elf/abi/elfio.c" "$u/elf/abi/verify.c" "$u/elf/abi/sha256.c";do
 "$cc" -std=gnu11 -O2 -fPIC -Wall -Wextra -Werror -I"$vr" -I"$out/vanish" -I"$u/math" -I"$u/elf/abi" -c "$p" -o "$out/obj/vm-$(basename "$p" .c).o"
done
 "$cxx" -std=c++17 -O2 -fPIC -Wall -Wextra -Werror -I"$out" -I"$d/native" -c "$d/native/gf.cpp" -o "$out/obj/gf.o"
"$cxx" -std=c++17 -O2 -fPIC -Wall -Wextra -Werror -I"$out" -I"$r" -I"$vr" -I"$d/native" -c "$d/native/kernel.cpp" -o "$out/obj/host.o"
"$cxx" -std=c++17 -O2 -Wall -Wextra -Werror -I"$d/native" "$d/native/cli.cpp" "$out"/obj/*.o "$out/libparrmath.a" -o "$out/dreamplanet-native"
# Optional extension C++ file uses the official header dumped by the same Godot executable.
if [ -f "$d/native/extension.cpp" ];then
 "$cxx" -std=c++17 -O2 -fPIC -Wall -Wextra -Werror -fvisibility=hidden -I"$sdk" -I"$d/native" -c "$d/native/extension.cpp" -o "$out/extension.o"
 "$cxx" -shared "$out/extension.o" "$out/obj/gf.o" "$out/libparrmath.a" -o "$out/libdreamplanet.so"
fi
