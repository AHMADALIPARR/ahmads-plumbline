#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" = 2 ] || { echo "usage: scene-check.sh VERIFIED_DREAMPLANET_RUN NEW_OUTPUT" >&2;exit 2; }
a=$(realpath "$1");mkdir "$2";out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd);cd "$root"
(cd "$a";sha256sum -c replay.sha256) > "$out/replay-readback.log"
export HOME="$out/home" XDG_CACHE_HOME="$out/home/cache" XDG_DATA_HOME="$out/home/data" XDG_CONFIG_HOME="$out/home/config"
mkdir -p "$XDG_CACHE_HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
export DREAMPLANET_NATIVE="$a/native/dreamplanet-native" DREAMPLANET_FIXTURE_DIR="$a/native/fixtures" DREAMPLANET_GO="$a/go-native" DREAMPLANET_EVIDENCE="$a/evidence"
cp -R research/oneiric/dreamplanet/project "$out/project"
"${GODOT:-godot}" --headless --path "$out/project" --script scene-check.gd > "$out/scene-controls.log" 2>&1
grep -x "$(printf 'SCENE_CONTROL_FAILURES\t0')" "$out/scene-controls.log"
grep -x "$(printf 'SCENE_CONTROL_CASES\t9')" "$out/scene-controls.log"
grep '^SCENE_CONTROL_' "$out/scene-controls.log" > "$out/qualification.tsv"
