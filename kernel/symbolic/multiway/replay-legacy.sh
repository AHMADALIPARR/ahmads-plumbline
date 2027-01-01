#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
lane=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=${1:?repository root}
out=${2:?new output directory}
mkdir -p "$out"
test -z "$(ls -A "$out")"
out=$(CDPATH= cd -- "$out" && pwd)
root=$(CDPATH= cd -- "$root" && pwd)
braid="$root/wolfram/BraidNeighbors.wl"
pwc="$root/symbolic/pwc-runtime/bin/pwcscript"
meta="$root/metatron/meta-operator/tests/reference.pl"
# Record source bytes before execution. No in-place normalization.
sha256sum "$braid" "$pwc" "$meta" > "$out/source-before.sha256"
perl -c "$pwc" > "$out/pwc-syntax.txt" 2>&1
perl "$pwc" --version > "$out/pwc-version.txt"
set +e
perl "$pwc" -wl "$braid" > "$out/original.stdout" 2> "$out/original.stderr"
rc=$?
set -e
printf '%s\n' "$rc" > "$out/original.exit"
test "$rc" -eq 3
grep -F "unexpected token ','" "$out/original.stderr" >/dev/null
sed '3s/^/ClearAll[/' "$braid" > "$out/normalized.wl"
set +e
perl "$pwc" -wl "$out/normalized.wl" > "$out/normalized.stdout" 2> "$out/normalized.stderr"
rc=$?
set -e
printf '%s\n' "$rc" > "$out/normalized.exit"
test "$rc" -eq 3
grep -F "Sort of a non-list" "$out/normalized.stderr" >/dev/null
perl "$pwc" -wl -e 'Pick[{1,2},{True,False}]' > "$out/pick.stdout"
grep -Fx 'Pick[{1, 2}, {True, False}]' "$out/pick.stdout" >/dev/null
sed '/^simplePrefixLength\[w_List/,$d' "$out/normalized.wl" > "$out/exhaustive.wl"
perl "$lane/tests/braid_oracle.pl" --generate >> "$out/exhaustive.wl"
perl "$pwc" -wl "$out/exhaustive.wl" --quiet > "$out/exhaustive.stdout" 2> "$out/exhaustive.stderr"
test ! -s "$out/exhaustive.stderr"
perl "$lane/tests/braid_oracle.pl" "$out/exhaustive.stdout" > "$out/braid.json"
perl "$meta" > "$out/metaca.json"
perl -MJSON::PP -e 'local $/; $x=decode_json(<>); die "MetaCA mismatch" unless $x->{checks}==6935 && !$x->{failures} && !$x->{proofs_promoted}' "$out/metaca.json"
sha256sum "$braid" "$pwc" "$meta" > "$out/source-after.sha256"
cmp "$out/source-before.sha256" "$out/source-after.sha256"
cat "$out/braid.json" "$out/metaca.json"
