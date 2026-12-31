#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
[ "$#" = 4 ] || { echo 'usage: check.sh REPO_ROOT EVENTS_FILE FIXTURE_TSV FRESH_OUTPUT_DIR' >&2; exit 2; }
here=$(CDPATH='' cd "$(dirname "$0")" && pwd)
root=$(CDPATH='' cd "$1" && pwd)
events=$(realpath "$2")
fixtures=$(realpath "$3")
(cd "$root" && sha256sum -c "$here/source.sha256")
mkdir "$4"
out=$(realpath "$4")
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
${GHC:-ghc} --numeric-version > "$out/ghc-version.txt"
${GHC:-ghc} -O2 -outputdir build -i"$root/runtime/panic" -i"$root/quantum/utqc/hs" -i"$root/compiler/pueir/common/src" "$here/Replay.hs" -o replay > "$out/ghc-build.log" 2>&1
./replay "$events" > "$out/haskell.tsv"
mkdir -p panic/smalltalk
cp "$root/runtime/panic/panic-gst-loader.st" panic/
cp "$root/runtime/panic/smalltalk/StateMachine.st" panic/smalltalk/
cp "$here/Replay.st" panic/panic-gst-test.st
cp "$events" panic/events.txt
export LANG=C.utf8 LC_ALL=C.utf8
${GST:-gst} --version > "$out/gst-version.txt"
(cd panic && flock /tmp/plumbline-panic.lock timeout 90 "${GST:-gst}" panic-gst-loader.st </dev/null) > "$out/smalltalk.log" 2>&1
# Compare measured traces, including actual transition log increments.
grep -E '^(FSM[[:space:]]|RECOVERY_|FSM_INPUT_EVENTS=|FSM_FINAL=|CONTINUATION_)' "$out/haskell.tsv" > "$out/haskell-fsm.tsv"
grep -E '^(FSM[[:space:]]|RECOVERY_|FSM_INPUT_EVENTS=|FSM_FINAL=|CONTINUATION_)' "$out/smalltalk.log" > "$out/smalltalk-fsm.tsv"
cmp "$out/haskell-fsm.tsv" "$out/smalltalk-fsm.tsv"
cmp "$out/haskell.tsv" "$here/observed-trace.tsv"
mkdir vortex
cp "$root/runtime/vortex/snakltalk-gst-loader.st" "$root/runtime/vortex/snakltalk.st" "$root/runtime/vortex/snakltalk-vortex.st" vortex/
cp "$here/VortexSave.st" vortex/snakltalk-test.st
cp "$fixtures" vortex/fixtures.tsv
(cd vortex && flock /tmp/plumbline-snakltalk.lock timeout 1200 "${GST:-gst}" snakltalk-gst-loader.st </dev/null) > "$out/vortex-save.log" 2>&1
grep -Fx 'VORTEX_SAVE=vortex-epistemic-agent-epoch-1.im' "$out/vortex-save.log"
image="$tmp/vortex/vortex-epistemic-agent-epoch-1.im"
sha256sum "$image" | cut -d' ' -f1 > "$out/image.sha256"
# Authenticator invokes gst by name: GST override must also be in PATH.
bash "$root/runtime/vortex/snakltalk-restore.sh" "$image" "$out/image.sha256" "$here/VortexRestore.st" 600 > "$out/vortex-restore.log" 2>&1
grep -Fx 'VORTEX_QUARANTINE_DISJOINT=PASS' "$out/vortex-restore.log"
cp "$image" "$tmp/tampered.im"; printf 'tamper' >> "$tmp/tampered.im"
if bash "$root/runtime/vortex/snakltalk-restore.sh" "$tmp/tampered.im" "$out/image.sha256" "$here/VortexRestore.st" 600 > "$out/vortex-tamper.log" 2>&1; then exit 1; fi
grep -F 'HASH MISMATCH' "$out/vortex-tamper.log"
! grep -q '^VORTEX_' "$out/vortex-tamper.log"
