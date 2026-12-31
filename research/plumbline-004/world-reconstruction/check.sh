#!/bin/sh
# SOVEREIGN LEVIATHAN NODE LICENSE
# License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$root"
d=research/plumbline-004/world-reconstruction
base=research/plumbline-002
journal=$base/fixtures.tsv
sbcl=${SBCL:-sbcl}
command -v "$sbcl" >/dev/null || { echo "Missing $sbcl" >&2; exit 1; }
"$sbcl" --version
sha256sum -c "$d/source.sha256"
if [ "$#" -gt 0 ]; then mkdir "$1"; tmp=$(CDPATH= cd -- "$1" && pwd)
else tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT HUP INT TERM
fi
cp "$d/source.sha256" "$tmp/source-before.sha256"
hash() { sha256sum "$1" | cut -d' ' -f1; }
size() { wc -c < "$1" | tr -d ' '; }
now() { date +%s%N; }
native() { "$sbcl" "$@"; }
compare() {
    cmp "$1.ledger" "$base/evidence/shared.tsv"
    cmp "$1.events" "$base/evidence/events.txt"
    cmp "$1.speculative" "$base/evidence/fixtures-speculation.tsv"
    cmp "$1.queries" "$d/expected-queries.tsv"
}
run_full() {
    native --script "$d/Replay.lisp" full "$journal" "$1.state" "$1.ledger" "$1.events" "$1.speculative" "$1.queries"
}
restore() {
    image=$1 suffix=$2 image_sha=$3 suffix_sha=$4 out=$5
    [ "$(hash "$image")" = "$image_sha" ] || { echo IMAGE_HASH_MISMATCH; return 1; }
    [ "$(hash "$suffix")" = "$suffix_sha" ] || { echo JOURNAL_HASH_MISMATCH; return 1; }
    native --core "$image" "$suffix" "$out.state" "$out.ledger" "$out.events" "$out.speculative" "$out.queries"
}
start=$(now)
run_full "$tmp/full" >"$tmp/full.log" 2>&1
full_ns=$(( $(now) - start ))
compare "$tmp/full"
printf 'full_events\tjournal_bytes\tfull_ns\n%s\t%s\t%s\n' "$(wc -l < "$journal")" "$(size "$journal")" "$full_ns" > "$tmp/full-timing.tsv"
printf 'cut\treplay_events\tfull_state_sha256\trestored_state_sha256\tjournal_sha256\tsuffix_sha256\n' >"$tmp/semantic.tsv"
printf 'cut\timage_bytes\tsuffix_bytes\tsave_ns\trestore_replay_ns\timage_sha256\n' >"$tmp/physical.tsv"
total=$(wc -l < "$journal")
for cut in 9 14 21; do
    prefix=$tmp/prefix-$cut.tsv
    suffix=$tmp/suffix-$cut.tsv
    core=$tmp/core-$cut
    out=$tmp/restored-$cut
    head -n "$cut" "$journal" >"$prefix"
    tail -n "+$((cut+1))" "$journal" >"$suffix"
    cat "$prefix" "$suffix" >"$tmp/recombined.tsv"
    cmp "$journal" "$tmp/recombined.tsv"
    suffix_sha=$(hash "$suffix")
    start=$(now)
    native --script "$d/Replay.lisp" save "$prefix" "$core" >"$tmp/save-$cut.log" 2>&1
    save_ns=$(( $(now) - start ))
    test -s "$core"
    core_sha=$(hash "$core")
    printf '%s  %s\n%s  %s\n' "$core_sha" "$core" "$suffix_sha" "$suffix" >"$tmp/manifest-$cut.sha256"
    start=$(now)
    restore "$core" "$suffix" "$core_sha" "$suffix_sha" "$out" >"$tmp/restore-$cut.log" 2>&1
    restore_ns=$(( $(now) - start ))
    compare "$out"
    for field in state ledger events speculative queries; do cmp "$tmp/full.$field" "$out.$field"; done
    sha256sum -c "$tmp/manifest-$cut.sha256"
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$cut" "$((total-cut))" "$(hash "$tmp/full.state")" "$(hash "$out.state")" "$(hash "$journal")" "$suffix_sha" >>"$tmp/semantic.tsv"
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$cut" "$(size "$core")" "$(size "$suffix")" "$save_ns" "$restore_ns" "$core_sha" >>"$tmp/physical.tsv"
done
cp "$core" "$tmp/bad.core"
printf tamper >>"$tmp/bad.core"
if restore "$tmp/bad.core" "$suffix" "$core_sha" "$suffix_sha" "$tmp/bad-image" >"$tmp/bad-image.log" 2>&1; then exit 1; fi
grep -x IMAGE_HASH_MISMATCH "$tmp/bad-image.log"
test ! -e "$tmp/bad-image.state"
{ tail -n 1 "$suffix"; head -n 1 "$suffix"; } >"$tmp/reordered.tsv"
if restore "$core" "$tmp/reordered.tsv" "$core_sha" "$suffix_sha" "$tmp/bad-journal" >"$tmp/bad-journal.log" 2>&1; then exit 1; fi
grep -x JOURNAL_HASH_MISMATCH "$tmp/bad-journal.log"
test ! -e "$tmp/bad-journal.state"
cmp "$tmp/source-before.sha256" "$d/source.sha256"
sha256sum -c "$tmp/source-before.sha256"
cat "$tmp/semantic.tsv" "$tmp/physical.tsv" "$tmp/full-timing.tsv"
printf 'CHECKPOINT_REPLAY_EQUIVALENCE=3/3\nFRESH_QUERY_EQUIVALENCE=12/12\nEXTERNAL_ANCHOR_NEGATIVE_CONTROLS=2/2\n'
