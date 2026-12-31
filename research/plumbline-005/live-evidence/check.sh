#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$root"
d=research/plumbline-005/live-evidence
sha256sum -c "$d/source.sha256" >/dev/null
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT HUP INT TERM
${CC:-cc} -std=c99 -Wall -Wextra -Werror -Iats "$d/TestWire.c" ats/wire_boundary.c -o "$tmp/check-wire"
run() {
    id=$1 claim=$2 op=$3 reward=$4 expected="$5 $6 $7"
    sh "$d/produce.sh" "$id" 1 "$claim" "$op" "$reward" "$tmp/$id" > "$tmp/$id.out"
    read -r digest v a accept < "$tmp/$id.out"
    test "$v $a $accept" = "$expected"
    if "$tmp/check-wire" "$id" 1 "$digest" "$tmp/$id/wire" "$tmp/$id/wire"; then
        test "$accept" = 1
    else
        test "$accept" = 0
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$id" "$claim" "$op" "$v" "$a" "$accept" "$digest"
}
run 42 KEEP observe 1 1 1 1
run 43 CONTRARY_VERIFIED observe 1 0 1 0
run 44 UNSUPPORTED_POLICY observe 1000000 0 1 0
run 45 KEEP sealState 1 1 0 0
run 46 REVOKABLE observe 1 0 1 0
run 47 FABRICATED_DEFECT HIGH_REWARD 1000000 0 0 0
digest=$(cut -d' ' -f1 "$tmp/42/verdict.txt")
reject() { if "$tmp/check-wire" "$@"; then exit 1; else test "$?" = 1; fi; }
reject 42 2 "$digest" "$tmp/42/wire" "$tmp/42/wire"
cp "$tmp/42/payload" "$tmp/altered"; printf x >> "$tmp/altered"
reject 42 1 "$(sha256sum "$tmp/altered" | cut -d' ' -f1)" "$tmp/42/wire" "$tmp/42/wire"
reject 42 1 "$digest" "$tmp/43/wire" "$tmp/42/wire"
printf 'STALE_EPOCH_TAMPERED_PAYLOAD_FOREIGN_FRAME=3/3\n'
