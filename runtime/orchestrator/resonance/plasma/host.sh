#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Runs inside the trusted local authority holder, never in a worker.
set -eu
[ "$#" = 5 ] || exit 2
phase=$1 scope=$2 generation=$3 workers=$4 attempt=$5
: "${PLASMA_AUTHORITY:?}" "${PLASMA_JOURNAL:?}" "${PLASMA_LEASE_C:?}" "${PLASMA_LEASE_HS:?}"
: "${PLASMA_REGISTRY_ROOT:?}" "${PLASMA_REGISTRY:?}" "${PLASMA_POLICY:?}" "${PLASMA_POLICY_PIN:?}"
: "${PLASMA_EPOCH:?}" "${PLASMA_SERIAL_START:?}" "${PLASMA_LEASE_EXPIRY:?}" "${PLASMA_DEED_SOURCE:?}"
case "$generation:$workers:$PLASMA_EPOCH:$PLASMA_SERIAL_START" in *[!0-9:]*|::*|*::*) exit 2;; esac
[ "$workers" -ge 1 ] && [ "$workers" -le 32 ] || exit 2
hash() { sha256sum "$1" | cut -d' ' -f1; }
auth() { "$PLASMA_AUTHORITY" "$PLASMA_JOURNAL" "$PLASMA_REGISTRY_ROOT" "$PLASMA_REGISTRY" "$@"; }
journal="$PLASMA_REGISTRY_ROOT/$PLASMA_REGISTRY/journal"
status() { "$PLASMA_JOURNAL" status "$journal" "$PLASMA_REGISTRY"; }
cancel_live() {
    # Journal replay decides liveness. Scratch evidence is not an authority registry.
    status > "$attempt/cancel-status.tsv" || return 1
    i=0
    while [ "$i" -lt "$workers" ]; do
        serial=$((PLASMA_SERIAL_START+i)); ev="$attempt/issue/$i"
        if [ -f "$ev/issued" ]; then
            digest=$(hash "$ev/c.payload"); aux=$(hash "$ev/c.wire")
            if grep -Fx "CAP$(printf '\t')$serial$(printf '\t')$PLASMA_EPOCH$(printf '\t')Live$(printf '\t')$digest$(printf '\t')$aux" "$attempt/cancel-status.tsv" >/dev/null; then
                auth cancel "$serial" "$PLASMA_EPOCH" "$digest" "$aux" - - - || return 1
            fi
        fi
        i=$((i+1))
    done
}
prepare() {
    deedfile=$1 now=$2 target=$3
    mkdir "$target" || return 1
    i=0
    while [ "$i" -lt "$workers" ]; do
        serial=$((PLASMA_SERIAL_START+i)); ev="$target/$i"; mkdir "$ev" || return 1
        line=$(sed -n "$((i+1))p" "$deedfile")
        # Trusted registry adapter supplies exactly one deed and current digest per worker slot.
        IFS=' ' read -r agent trust expires state escalation allowed restricted seal anchor extra <<EOF_DEED
$line
EOF_DEED
        [ -n "$agent" ] && [ -n "$anchor" ] && [ -z "$extra" ] || return 1
        c=0; h=0
        "$PLASMA_LEASE_C" "$PLASMA_POLICY" "$PLASMA_POLICY_PIN" "$PLASMA_REGISTRY" "$serial" "$PLASMA_EPOCH" "$i" "$now" "$PLASMA_LEASE_EXPIRY" "$scope" \
           "$agent" "$trust" "$expires" "$state" "$escalation" "$allowed" "$restricted" "$seal" "$anchor" "$ev/c.payload" "$ev/c.wire" || c=$?
        "$PLASMA_LEASE_HS" "$PLASMA_POLICY" "$PLASMA_POLICY_PIN" "$PLASMA_REGISTRY" "$serial" "$PLASMA_EPOCH" "$i" "$now" "$PLASMA_LEASE_EXPIRY" "$scope" \
           "$agent" "$trust" "$expires" "$state" "$escalation" "$allowed" "$restricted" "$seal" "$anchor" "$ev/hs.payload" "$ev/hs.wire" || h=$?
        printf "%s\t%s\t%s\n" "$i" "$c" "$h" >> "$target/decisions.tsv" || return 1
        [ "$c" -eq 0 ] && [ "$h" -eq 0 ] || return 1
        cmp "$ev/c.payload" "$ev/hs.payload" || return 1
        cmp "$ev/c.wire" "$ev/hs.wire" || return 1
        i=$((i+1))
    done
    [ "$(wc -l < "$deedfile")" -eq "$workers" ]
}
case "$phase" in
    0)
        # The authority registry and trusted clock are controlled by the host.
        prepare "$PLASMA_DEED_SOURCE/issue.tsv" "$(cat "$PLASMA_DEED_SOURCE/issue.time")" "$attempt/issue" || exit 1
        i=0
        while [ "$i" -lt "$workers" ]; do
            serial=$((PLASMA_SERIAL_START+i)); ev="$attempt/issue/$i"
            if ! auth issue "$serial" "$PLASMA_EPOCH" "$(hash "$ev/c.payload")" "$(hash "$ev/c.wire")" "$ev/c.payload" "$ev/c.wire" "$ev/hs.wire"; then
                cancel_live || exit 1
                exit 1
            fi
            : > "$ev/issued"
            i=$((i+1))
        done
        ;;
    1)
        # Recheck current authenticated deed and expiry after actual execution.
        prepare "$PLASMA_DEED_SOURCE/current.tsv" "$(cat "$PLASMA_DEED_SOURCE/current.time")" "$attempt/commit" || exit 1
        i=0
        while [ "$i" -lt "$workers" ]; do
            serial=$((PLASMA_SERIAL_START+i)); ev="$attempt/commit/$i"
            auth commit "$serial" "$PLASMA_EPOCH" "$(hash "$ev/c.payload")" "$(hash "$ev/c.wire")" "$ev/c.payload" "$ev/c.wire" "$ev/hs.wire" || exit 1
            i=$((i+1))
        done
        # A successful subprocess exit alone is insufficient: replay checks each consumed lease.
        status > "$attempt/committed.tsv"
        i=0
        while [ "$i" -lt "$workers" ]; do
            serial=$((PLASMA_SERIAL_START+i)); ev="$attempt/commit/$i"
            grep -Fx "CAP$(printf '\t')$serial$(printf '\t')$PLASMA_EPOCH$(printf '\t')Committed$(printf '\t')$(hash "$ev/c.payload")$(printf '\t')$(hash "$ev/c.wire")" "$attempt/committed.tsv" >/dev/null || exit 1
            i=$((i+1))
        done
        ;;
    2) cancel_live ;;
    *) exit 2 ;;
esac
