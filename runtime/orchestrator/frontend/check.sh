#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$root"
[ "$#" -eq 1 ] || { echo "usage: $0 NEW_OUTPUT_DIR" >&2; exit 2; }
mkdir "$1"; out=$(CDPATH= cd -- "$1" && pwd)
sh kernel/world/check.sh "$out/world"
sh runtime/orchestrator/resonance/plasma/check.sh "$out/plasma"
node runtime/orchestrator/frontend/host.js replay "$out" "$out/session"
