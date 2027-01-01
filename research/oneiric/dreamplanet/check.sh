#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" = 2 ] || { echo "usage: check.sh VERIFIED_ARCHIVE_ROOT NEW_OUTPUT" >&2;exit 2; }
a=$(realpath "$1");mkdir "$2";out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd);cd "$root"
d=research/oneiric/dreamplanet
godot=${GODOT:-godot};go=${OMEGA_GO:-go};cpu=${DREAMPLANET_CPU:-2}
# The engine is an optional host only; its SDK is dumped from the actual executable.
export HOME="$out/home" XDG_CACHE_HOME="$out/home/cache" XDG_DATA_HOME="$out/home/data" XDG_CONFIG_HOME="$out/home/config"
mkdir -p "$XDG_CACHE_HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$out/sdk"
"$godot" --version > "$out/godot.version"
"$go" version > "$out/go.version"
(cd "$out/sdk";"$godot" --headless --dump-gdextension-interface --dump-extension-api) > "$out/sdk-dump.log" 2>&1
(cd "$out/sdk";sha256sum gdextension_interface.h extension_api.json > "$out/sdk.sha256")
export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
(cd compiler/pueir/kernel/go;"$go" test -count=1 ./...;"$go" build -buildvcs=false -o "$out/go-native" .) > "$out/go-regression.log" 2>&1
sh "$d/native-build.sh" "$a" "$out/sdk" "$out/native" > "$out/native-build.log" 2>&1
sh "$d/admission.sh" "$a" "$out/native" "$out/go-native" "$out/evidence" > "$out/admission.log" 2>&1
export DREAMPLANET_NATIVE="$out/native/dreamplanet-native" DREAMPLANET_FIXTURE_DIR="$out/native/fixtures" DREAMPLANET_GO="$out/go-native" DREAMPLANET_EVIDENCE="$out/evidence"
cp -R "$d/project" "$out/project"
cp -R "$d/extension-project" "$out/extension-project"
mkdir -p "$out/extension-project/bin" "$out/extension-project/.godot"
cp "$out/native/libdreamplanet.so" "$out/extension-project/bin/"
# Explicit list of the single known experiment extension. No editor startup required.
printf 'res://dreamplanet.gdextension\n' > "$out/extension-project/.godot/extension_list.cfg"
"$godot" --headless --path "$out/project" --script evaluation.gd > "$out/host.log" 2>&1
grep -x "$(printf 'FAILURES\t0')" "$out/host.log"
"$godot" --headless --path "$out/project" --quit-after 10 > "$out/scene.log" 2>&1
# Script loading errors can produce an exit code of zero in some editor/scene paths.
if grep -Ei 'SCRIPT ERROR|Parse Error|ERROR:' "$out/scene.log";then exit 1;fi
taskset -c "$cpu" "$godot" --headless --path "$out/extension-project" --script benchmark.gd > "$out/extension.log" 2>&1
grep -x "$(printf 'EXTENSION_FAILURES\t0')" "$out/extension.log"
awk -F '\t' 'NF==2&&$1=="EXTENSION_GF_SHA256"{print}NF==2&&$1=="EXTENSION_FAILURES"{print}' "$out/extension.log" > "$out/extension-canonical.tsv"
awk -F '\t' '$1=="BENCH"{print $2 FS $3 FS $4 FS $5 FS $6}' "$out/extension.log" > "$out/timings.tsv"
# All 30 timed calls execute the same native checksum for the same batch.
awk -F '\t' '{n++;if(($2 in sums)&&sums[$2]!=$5)exit 1;sums[$2]=$5}END{if(n!=30)exit 1}' "$out/timings.tsv"
grep -E '^(PRIOR_GO|OMEGA|DREAMPLANET_GO|GO_TAMPER|CA|GF_SHA256|VM|AUTHORITY|INVALID_SCENARIO|FAILURES)[[:space:]]' "$out/host.log" > "$out/host-canonical.tsv"
wc -c "$out/native/libdreamplanet.so" > "$out/extension-size.txt"
printf 'HOST_EXIT\t0\nSCENE_HEADLESS_EXIT\t0\nGDEXTENSION_EXIT\t0\nGDEXTENSION_GF_CASES\t65536\nBENCHMARK_BATCH_SAMPLES\t30\nOPERATIONAL_WORLD_COMMITS\t0\nG7\tUNSEALED\n' > "$out/qualification.tsv"
cat "$out/evidence/qualification.tsv" >> "$out/qualification.tsv"
(cd "$out";sha256sum host-canonical.tsv extension-canonical.tsv qualification.tsv evidence/replay.sha256 sdk.sha256 > replay.sha256)
cat "$out/qualification.tsv"
