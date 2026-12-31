#!/bin/sh
# SOVEREIGN LEVIATHAN NODE LICENSE
# License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$root"
d=verify/contracts/world-reconstruction
pop=${POPLOG:-poplog}
command -v "$pop" >/dev/null || { echo "Missing $pop" >&2; exit 1; }
sha256sum -c "$d/poplog-source.sha256"
if [ "$#" -gt 0 ]; then mkdir "$1"; tmp=$(CDPATH= cd -- "$1" && pwd)
else tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT HUP INT TERM
fi
cp "$d/poplog-source.sha256" "$tmp/source-before.sha256"
cp runtime/poplog/world.p runtime/poplog/world-restore.p "$d"/ReplayWorld.p "$d"/lifecycle.journal "$tmp/"
fixture_sha=$(sha256sum "$d/lifecycle.journal" | cut -d' ' -f1)
cd "$tmp"
hash() { sha256sum "$1" | cut -d' ' -f1; }
size() { wc -c < "$1" | tr -d ' '; }
now() { date +%s%N; }
native() { timeout 120 "$pop" --no-gui pop11 "$@" </dev/null; }
restore() {
    [ "$(hash "$1")" = "$image_sha" ] || { echo IMAGE_HASH_MISMATCH; return 1; }
    native world-restore.p "$1"
}
replay() {
    [ "$(hash lifecycle.journal)" = "$fixture_sha" ] || { echo JOURNAL_HASH_MISMATCH; return 1; }
    native ReplayWorld.p
}
native ':popversion => sysexit();' > version.log 2>&1
cat version.log
start=$(now)
native world.p save world.img > save.log 2>&1
save_ns=$(( $(now) - start ))
test -s world.img
grep -F '(epoch 1)' world-state.txt
grep -F '(demon-d3 1000 quiesced none)' world-state.txt
mv world-state.txt checkpoint-state.txt
image_sha=$(hash world.img)
printf '%s  %s\n%s  %s\n' "$image_sha" world.img "$fixture_sha" lifecycle.journal > manifest.sha256
start=$(now)
restore world.img > restore.log 2>&1
restore_ns=$(( $(now) - start ))
grep -F 'RESTORE-WORLD: restored state written, exiting cleanly' restore.log
start=$(now)
replay > replay.log 2>&1
replay_ns=$(( $(now) - start ))
grep -F 'JOURNAL_TRANSITIONS=13' replay.log
for phrase in 'duplicate id, rejected' 'demon not idle, rejected' 'lease expired, rejected' 'unknown demon, rejected'; do
    grep -F "$phrase" save.log
    grep -F "$phrase" replay.log
done
cmp world-state.txt replay-state.txt
cmp world-state.txt "$root/runtime/poplog/world-state.txt"
printf 'journal_events\tjournal_bytes\timage_bytes\tsave_ns\trestore_ns\tfull_replay_ns\n13\t%s\t%s\t%s\t%s\t%s\n' "$(size lifecycle.journal)" "$(size world.img)" "$save_ns" "$restore_ns" "$replay_ns" > timing.tsv
printf 'image_sha256\tjournal_sha256\trestored_state_sha256\treplayed_state_sha256\n%s\t%s\t%s\t%s\n' "$image_sha" "$fixture_sha" "$(hash world-state.txt)" "$(hash replay-state.txt)" > semantic.tsv
mv world-state.txt restored-state.txt
mv replay-state.txt replayed-state.txt
cp world.img bad.img; printf tamper >> bad.img
if restore bad.img > bad-image.log 2>&1; then exit 1; fi
grep -x IMAGE_HASH_MISMATCH bad-image.log
test ! -e world-state.txt
cp lifecycle.journal proper.journal
printf 'START\n' >> lifecycle.journal
if replay > bad-journal.log 2>&1; then exit 1; fi
grep -x JOURNAL_HASH_MISMATCH bad-journal.log
test ! -e replay-state.txt
mv proper.journal lifecycle.journal
sha256sum -c manifest.sha256
cd "$root"
cmp "$tmp/source-before.sha256" "$d/poplog-source.sha256"
sha256sum -c "$tmp/source-before.sha256"
cat "$tmp/semantic.tsv" "$tmp/timing.tsv"
printf 'POPLOG_REPLAY_EQUIVALENCE=PASS\nPOPLOG_LIFECYCLE_REJECTIONS=4/4\nPOPLOG_EXTERNAL_ANCHOR_NEGATIVE_CONTROLS=2/2\n'
