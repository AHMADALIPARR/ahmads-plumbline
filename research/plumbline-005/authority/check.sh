#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$root"
d=research/plumbline-005/authority
sha256sum -c "$d/source.sha256"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT HUP INT TERM
GHC=${GHC:-ghc}; PATSCC=${PATSCC:-patscc}; PATSOPT=${PATSOPT:-patsopt}; POPLOG=${POPLOG:-poplog}
hash() { sha256sum "$1" | cut -d' ' -f1; }
"$GHC" --make -O2 -Wall -Werror -hide-all-packages -package base -iomega-acceptance -ipueir/common/src -outputdir "$tmp/ghc" -o "$tmp/journal" "$d/Journal.hs"
"$PATSOPT" -IATS "$root/ats" -tc -d "$d/Authority.dats"
if "$PATSOPT" -IATS "$root/ats" -IATS "$d" -tc -d "$d/FalseConservation.dats" > "$tmp/false.log" 2>&1; then exit 1; fi
grep -q "error(3): unsolved constraint" "$tmp/false.log"
printf "FALSE_CONSERVATION\tREJECT\n"
cc -std=c99 -Wall -Wextra -Werror -c "$d/transaction.c" -o "$tmp/storage.o"
(cd "$tmp" && "$PATSCC" -DATS_MEMALLOC_LIBC -DPLUMBLINE_TEST_FAULTS -IATS "$root/ats" -I"$root/ats" -I"$root/$d" -o authority "$root/ats/linear_proofs.dats" "$root/ats/wire_boundary.c" "$root/$d/transaction.c" "$root/$d/Authority.dats")
(cd "$tmp" && "$PATSCC" -DATS_MEMALLOC_LIBC -IATS "$root/ats" -I"$root/ats" -I"$root/$d" -o authority-native "$root/ats/linear_proofs.dats" "$root/ats/wire_boundary.c" "$root/$d/transaction.c" "$root/$d/Authority.dats")
mkdir -m700 "$tmp/registry" "$tmp/pop"
ns=$(printf PLUMBLINE-005-CONTROL | sha256sum | cut -d' ' -f1)
empty=$(printf '' | sha256sum | cut -d' ' -f1)
journal="$tmp/registry/$ns/journal"
auth() { "$tmp/authority" "$tmp/journal" "$tmp/registry" "$ns" "$@"; }
native() { "$tmp/authority-native" "$tmp/journal" "$tmp/registry" "$ns" "$@"; }
state() { "$tmp/journal" status "$journal" "$ns"; }
expect_state() {
  actual=$(state | sed -n '1p' | tr '\t' ' ')
  test "$actual" = "STATE $*"
  printf 'STATE\t%s\n' "$*"
}
reject() {
  label=$1; shift
  before=$(hash "$journal")
  if auth "$@" > "$tmp/reject.log" 2>&1; then cat "$tmp/reject.log"; exit 1; fi
  test "$before" = "$(hash "$journal")"
  printf '%s\tREJECT\n' "$label"
}
payload() {
  sh "$root/research/plumbline-005/live-evidence/produce.sh" "$1" "$2" "$3" observe "$4" "$tmp/e-$1-$2" > "$tmp/live-$1-$2.log"
}
invoke() {
  kind=$1; id=$2; epoch=$3
  ev="$tmp/e-$id-$epoch"
  digest=$(hash "$ev/payload"); aux=$(hash "$ev/wire")
  auth "$kind" "$id" "$epoch" "$digest" "$aux" "$ev/payload" "$ev/wire" "$ev/wire"
}
reject_issue() {
  label=$1; kind=$2; id=$3; epoch=$4
  ev="$tmp/e-$id-$epoch"
  reject "$label" "$kind" "$id" "$epoch" "$(hash "$ev/payload")" "$(hash "$ev/wire")" "$ev/payload" "$ev/wire" "$ev/wire"
}
crash() {
  stage=$1; shift
  set +e
  PLUMBLINE_TEST_CRASH=$stage invoke "$@" > "$tmp/crash.log" 2>&1
  rc=$?
  set -e
  test "$rc" = 77
  printf 'CRASH_%s\t77\n' "$stage"
}
# Native non-fault build creates the authoritative registry.
native init 0 1 "$empty" "$empty" - - - >/dev/null
expect_state 1 0 0 0 0
reject DUPLICATE_REGISTRY init 0 1 "$empty" "$empty" - - -
payload 1 1 KEEP 1
payload 2 1 KEEP 1
payload 3 1 KEEP 1
payload 4 1 KEEP 1
payload 5 2 KEEP 1
payload 3 2 KEEP 1
payload 5 1 UNSUPPORTED_POLICY 1000000
# Copy-poison control: an accepted wire cannot bind altered payload bytes.
cp "$tmp/e-1-1/payload" "$tmp/forged"; printf x >> "$tmp/forged"
reject WRONG_PAYLOAD issue 1 1 "$(hash "$tmp/e-1-1/payload")" "$(hash "$tmp/e-1-1/wire")" "$tmp/forged" "$tmp/e-1-1/wire" "$tmp/e-1-1/wire"
# A pair of independent native processes races to issue the identical serial.
cp "$journal" "$tmp/prefix"
set +e
invoke issue 1 1 > "$tmp/race-a.log" 2>&1 & a=$!
invoke issue 1 1 > "$tmp/race-b.log" 2>&1 & b=$!
wait "$a"; ra=$?
wait "$b"; rb=$?
set -e
test "$ra:$rb" = 0:1 || test "$ra:$rb" = 1:0
head -c "$(wc -c < "$tmp/prefix")" "$journal" | cmp "$tmp/prefix" -
printf 'ISSUANCE_RACE\tONE_COMMITTED_ONE_REJECTED\n'
expect_state 1 1 1 0 0
before=$(hash "$journal")
crash before_rename commit 1 1
test "$before" = "$(hash "$journal")"
expect_state 1 1 1 0 0
crash after_rename commit 1 1
expect_state 1 1 0 1 0
reject_issue DOUBLE_COMMIT commit 1 1
crash after_sync issue 2 1
expect_state 1 2 1 1 0
reject_issue DOUBLE_ISSUE issue 2 1
ev="$tmp/e-2-1"
auth cancel 2 1 "$(hash "$ev/payload")" "$(hash "$ev/wire")" - - - >/dev/null
expect_state 1 2 0 1 1
reject DOUBLE_CANCEL cancel 2 1 "$(hash "$ev/payload")" "$(hash "$ev/wire")" - - -
invoke issue 3 1 >/dev/null
expect_state 1 3 1 1 1
head_at_save=$(state | awk -F '\t' '$1=="HEAD"{print $3}')
cp "$root/poplog/world/world.p" "$root/poplog/world/world-restore.p" "$root/$d/PersistentWorld.p" "$tmp/pop/"
printf "'authority-head-%s'\n" "$head_at_save" > "$tmp/pop/authority-head.txt"
(cd "$tmp/pop" && "$POPLOG" --no-gui pop11 PersistentWorld.p </dev/null > save.log 2>&1)
test -s "$tmp/pop/world.img"
grep -F '(epoch 1)' "$tmp/pop/checkpoint-state.txt" >/dev/null
grep -F "(authority-head-$head_at_save)" "$tmp/pop/checkpoint-state.txt" >/dev/null
image_hash=$(hash "$tmp/pop/world.img")
# Commit after checkpoint; the saved image still references the older live serial.
invoke commit 3 1 >/dev/null
invoke issue 4 1 >/dev/null
expect_state 1 4 1 2 1
reject_issue UNSUPPORTED_HIGH_REWARD issue 5 1
test "$image_hash" = "$(hash "$tmp/pop/world.img")"
(cd "$tmp/pop" && "$POPLOG" --no-gui pop11 world-restore.p world.img </dev/null > restore.log 2>&1)
grep -F 'RESTORE-WORLD: restored state written, exiting cleanly' "$tmp/pop/restore.log" >/dev/null
grep -F '(epoch 2)' "$tmp/pop/world-state.txt" >/dev/null
grep -F "(authority-head-$head_at_save)" "$tmp/pop/world-state.txt" >/dev/null
state_hash=$(hash "$tmp/pop/world-state.txt")
cp "$tmp/pop/world.img" "$tmp/pop/bad.img"; printf x >> "$tmp/pop/bad.img"
reject ALTERED_IMAGE restore 0 2 "$image_hash" "$state_hash" "$tmp/pop/bad.img" "$tmp/pop/bad.img" "$tmp/pop/world-state.txt"
sed "s/$head_at_save/$empty/" "$tmp/pop/world-state.txt" > "$tmp/pop/wrong-state.txt"
reject UNKNOWN_CHECKPOINT restore 0 2 "$image_hash" "$(hash "$tmp/pop/wrong-state.txt")" "$tmp/pop/world.img" "$tmp/pop/world.img" "$tmp/pop/wrong-state.txt"
auth restore 0 2 "$image_hash" "$state_hash" "$tmp/pop/world.img" "$tmp/pop/world.img" "$tmp/pop/world-state.txt" >/dev/null
printf 'POPLOG_NATIVE_RESTORE\tPASS\n'
expect_state 2 4 0 2 2
reject RESTORE_REPLAY restore 0 2 "$image_hash" "$state_hash" "$tmp/pop/world.img" "$tmp/pop/world.img" "$tmp/pop/world-state.txt"
reject_issue STALE_LIVE commit 4 1
reject_issue STALE_COMMITTED commit 3 1
reject_issue SERIAL_RESURRECTION issue 3 2
invoke issue 5 2 >/dev/null
expect_state 2 5 1 2 2
ev="$tmp/e-5-2"
set +e
native commit 5 2 "$(hash "$ev/payload")" "$(hash "$ev/wire")" "$ev/payload" "$ev/wire" "$ev/wire" > "$tmp/commit-a.log" 2>&1 & a=$!
native commit 5 2 "$(hash "$ev/payload")" "$(hash "$ev/wire")" "$ev/payload" "$ev/wire" "$ev/wire" > "$tmp/commit-b.log" 2>&1 & b=$!
wait "$a"; ra=$?
wait "$b"; rb=$?
set -e
test "$ra:$rb" = 0:1 || test "$ra:$rb" = 1:0
printf "COMMIT_RACE\tONE_COMMITTED_ONE_REJECTED\n"
expect_state 2 5 0 3 2
# The storage layer independently refuses a planner that rewrites the old prefix.
cat > "$tmp/rewrite-plan" <<EOF_PLAN
#!/bin/sh
if [ "\$1" = object ]; then exec "$tmp/journal" "\$@"; fi
printf "rewritten\\n" > "\$3"
printf "5 0 3 2 5 0 3 2\\n"
EOF_PLAN
chmod +x "$tmp/rewrite-plan"
before=$(hash "$journal")
if "$tmp/authority-native" "$tmp/rewrite-plan" "$tmp/registry" "$ns" restore 0 3 "$image_hash" "$state_hash" "$tmp/pop/world.img" "$tmp/pop/world.img" "$tmp/pop/world-state.txt" > "$tmp/rewrite.log" 2>&1; then exit 1; fi
test "$before" = "$(hash "$journal")"
printf "PREFIX_REWRITE\tREJECT\n"
# Copy-only tamper controls; the canonical registry is never rolled back.
mkdir -m700 "$tmp/tampered"
cp -a "$tmp/registry/$ns" "$tmp/tampered/$ns"
printf x >> "$tmp/tampered/$ns/journal"
if "$tmp/journal" status "$tmp/tampered/$ns/journal" "$ns" >/dev/null 2>&1; then exit 1; fi
printf 'CHAIN_TAMPER\tREJECT\n'
mkdir -m700 "$tmp/damaged"
cp -a "$tmp/registry/$ns" "$tmp/damaged/$ns"
printf x >> "$tmp/damaged/$ns/objects/$(hash "$tmp/e-1-1/payload")"
if "$tmp/journal" status "$tmp/damaged/$ns/journal" "$ns" >/dev/null 2>&1; then exit 1; fi
printf 'EVIDENCE_TAMPER\tREJECT\n'
mkdir -m700 "$tmp/missing"
cp -a "$tmp/registry/$ns" "$tmp/missing/$ns"
rm "$tmp/missing/$ns/journal"
if "$tmp/authority-native" "$tmp/journal" "$tmp/missing" "$ns" init 0 1 "$empty" "$empty" - - - >/dev/null 2>&1; then exit 1; fi
printf 'MISSING_HISTORY_REINIT\tREJECT\n'
state | awk -F '\t' '$1=="CAP" {print $1"\t"$2"\t"$3"\t"$4}'
sha256sum -c "$d/source.sha256" >/dev/null
printf 'NATIVE_TRANSACTION_GATE=PASS\n'
