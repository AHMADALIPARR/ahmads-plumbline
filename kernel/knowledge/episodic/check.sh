#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$root"
[ "$#" = 1 ] || { echo "usage: $0 NEW_OUTPUT_DIR" >&2; exit 2; }
mkdir "$1"; out=$(CDPATH= cd -- "$1" && pwd)
d=kernel/knowledge/episodic; a=research/plumbline-005/authority; r=runtime/orchestrator/resonance
sbcl=${SBCL:-sbcl}; ghc=${GHC:-ghc}; cc=${CC:-cc}; patscc=${PATSCC:-patscc}; patsopt=${PATSOPT:-patsopt}
"$sbcl" --version; "$ghc" --version; "$patsopt" --version
sha256sum -c "$r/plasma/authority-source.sha256"
"$cc" -std=c99 -Wall -Wextra -Werror -pedantic -O2 -fPIC -shared "$r/crypto/sha256.c" -o "$out/sha256.so"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -iverify/omega -icompiler/pueir/common/src \
    -outputdir "$out/ref-build" -o "$out/reference" "$d/Reference.hs"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -iverify/omega -icompiler/pueir/common/src \
    -outputdir "$out/journal-build" -o "$out/journal" "$a/Journal.hs"
"$patsopt" -IATS "$root/verify/linear" -tc -d "$a/Authority.dats"
(cd "$out" && "$patscc" -DATS_MEMALLOC_LIBC -IATS "$root/verify/linear" -I"$root/verify/linear" -I"$root/$a" -o authority "$root/verify/linear/linear_proofs.dats" "$root/verify/linear/wire_boundary.c" "$root/$a/transaction.c" "$root/$a/Authority.dats")
"$sbcl" --script "$d/check.lisp" decay "$out/sha256.so" > "$out/lisp-decay.tsv"
"$out/reference" decay > "$out/haskell-decay.tsv"
cmp "$out/lisp-decay.tsv" "$out/haskell-decay.tsv"
test "$(wc -l < "$out/lisp-decay.tsv")" -eq 9797
printf 'EXACT_DECAY_RECORDS=9797\n'
"$sbcl" --script "$d/check.lisp" emit "$out/sha256.so" "$out/lisp.payload" "$out/lisp.wire"
"$out/reference" emit "$out/haskell.payload" "$out/haskell.wire"
cmp "$out/lisp.payload" "$out/haskell.payload"
cmp "$out/lisp.wire" "$out/haskell.wire"
printf 'CANONICAL_EPISODE_PAYLOAD_WIRE_PARITY=PASS\n'
hash() { sha256sum "$1" | cut -d' ' -f1; }
mkdir -m700 "$out/registry"
ns=$(printf 'PLUMBLINE-EPISODIC-FIXTURE' | sha256sum | cut -d' ' -f1)
empty=$(printf '' | sha256sum | cut -d' ' -f1)
auth() { "$out/authority" "$out/journal" "$out/registry" "$ns" "$@"; }
status() { "$out/journal" status "$out/registry/$ns/journal" "$ns"; }
digest=$(hash "$out/lisp.payload"); aux=$(hash "$out/lisp.wire")
auth init 0 1 "$empty" "$empty" - - - >/dev/null
auth issue 1 1 "$digest" "$aux" "$out/lisp.payload" "$out/lisp.wire" "$out/haskell.wire" >/dev/null
status > "$out/live.tsv"
auth commit 1 1 "$digest" "$aux" "$out/lisp.payload" "$out/lisp.wire" "$out/haskell.wire" >/dev/null
status > "$out/committed.tsv"
grep -Fx "CAP$(printf '\t')1$(printf '\t')1$(printf '\t')Committed$(printf '\t')$digest$(printf '\t')$aux" "$out/committed.tsv"
pin=$(hash "$out/committed.tsv"); live_pin=$(hash "$out/live.tsv")
"$sbcl" --script "$d/check.lisp" baseline "$out/sha256.so" "$out/committed.tsv" "$pin" "$out/live.tsv" "$live_pin" > "$out/baseline.tsv"
"$sbcl" --script "$d/check.lisp" save "$out/sha256.so" "$out/committed.tsv" "$pin" "$out/live.tsv" "$live_pin" "$out/world.core" > "$out/save.log"
test -s "$out/world.core"
mkdir "$out/relocated"; mv "$out/sha256.so" "$out/relocated/sha256.so"
(cd "$out"; sha256sum world.core relocated/sha256.so > checkpoint.sha256)
restore() {
    (cd "$out"; sha256sum -c checkpoint.sha256 >/dev/null) || return 1
    test "$(hash "$1")" = "$(awk '$2=="world.core"{print $1}' "$out/checkpoint.sha256")" || return 1
    "$sbcl" --noinform --core "$1" "$out/relocated/sha256.so"
}
restore "$out/world.core" > "$out/restored.tsv"
cmp "$out/baseline.tsv" "$out/restored.tsv"
cat "$out/restored.tsv"
cp "$out/world.core" "$out/tampered.core"; printf tampered >> "$out/tampered.core"
if restore "$out/tampered.core" > "$out/bad.log"; then exit 1; fi
test ! -s "$out/bad.log"; rm "$out/tampered.core"
printf 'NATIVE_LISP_IMAGE_RESTORE=PASS\nTAMPERED_IMAGE_REJECT=PASS\nEPISODIC_MEMORY_GATE=PASS\n'
