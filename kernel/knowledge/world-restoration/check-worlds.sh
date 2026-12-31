#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH='' cd -- "$here/../../.." && pwd)
mode=${1:-all}
case "$mode" in smalltalk|poplog|all) ;; *) echo 'usage: check-worlds.sh [all|smalltalk|poplog] [fresh-log-directory]' >&2; exit 2;; esac
if [ "$#" -ge 2 ]; then mkdir "$2"; out=$(CDPATH='' cd -- "$2" && pwd); else out=$(mktemp -d); fi
printf 'WORLD_LOGS=%s\n' "$out"
(cd "$root" && sha256sum -c "$here/source.sha256")
failed=0
gst_test() (
    set -eu
    command -v gst >/dev/null || { echo 'SMALLTALK=BLOCKED missing gst'; return 1; }
    gst --version | tee "$out/gst-version.txt"
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    cd "$tmp"
    cp "$root"/runtime/vortex/snakltalk*.st .
    # The original GST loader uses fixed /tmp conversion names; serialize
    # concurrent invocations from this harness.
    export LANG=C.utf8 LC_ALL=C.utf8
    flock /tmp/plumbline-snakltalk.lock timeout 1200 gst snakltalk-gst-loader.st </dev/null >"$out/gst-save.log" 2>&1
    grep -F 'SNAKLTALK_CHECKS: 38/38' "$out/gst-save.log"
    image=vortex-agent-2-epoch-1.im
    test -s "$image"
    sha256sum "$image" | tee "$out/gst-image.sha256" | cut -d' ' -f1 > expected-image-hash.txt
    # The original external authenticator executes the supplied -f script only
    # after hashing the new checkpoint. Use absolute paths because it cd's.
    bash "$root/runtime/vortex/snakltalk-restore.sh" "$tmp/$image" "$tmp/expected-image-hash.txt" "$here/knowledge-check.st" 600 >"$out/gst-restore.log" 2>&1
    grep -x 'WORLD_KNOWLEDGE_CHECKS=15' "$out/gst-restore.log"
    cp "$image" bad.im
    printf 'tamper' >> bad.im
    if bash "$root/runtime/vortex/snakltalk-restore.sh" "$tmp/bad.im" "$tmp/expected-image-hash.txt" "$here/knowledge-check.st" 600 >"$out/gst-tamper.log" 2>&1; then
        echo 'SMALLTALK=FAIL accepted tampered image'; return 1
    fi
    grep -F 'HASH MISMATCH' "$out/gst-tamper.log"
    ! grep -E 'WORLD PASS|WORLD_KNOWLEDGE_CHECKS|match — loading' "$out/gst-tamper.log"
    printf 'SMALLTALK=PASS\n'
)
pop_test() (
    set -eu
    pop=${POPLOG:-poplog}
    command -v "$pop" >/dev/null || { echo 'POPLOG=BLOCKED missing native launcher'; return 1; }
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    cd "$tmp"
    cp "$root"/runtime/poplog/world.p "$root"/runtime/poplog/world-restore.p "$root"/runtime/poplog/endworld-test.p .
    printf "'POPLOG_VERSION' => popversion => sysexit();\n" > version.p
    timeout 30 "$pop" pop11 version.p </dev/null >"$out/poplog-version.log" 2>&1
    grep -F POPLOG_VERSION "$out/poplog-version.log"
    timeout 120 "$pop" pop11 world.p save world.img </dev/null >"$out/poplog-save.log" 2>&1
    test -s world.img
    test -s world-state.txt
    grep -F '(epoch 1)' world-state.txt
    grep -F '(demon-d3 1000 quiesced none)' world-state.txt
    grep -F 'demonhole-n4.pueir:148-logical:256-lowered' world-state.txt
    cp world-state.txt "$out/poplog-saved-state.txt"
    sha256sum world.img > "$out/poplog-image.sha256"
    digest=$(cut -d' ' -f1 "$out/poplog-image.sha256")
    authenticate() {
        actual=$(sha256sum "$1" | cut -d' ' -f1)
        [ "$actual" = "$digest" ] || { echo 'POPLOG HASH MISMATCH'; return 1; }
        timeout 120 "$pop" pop11 world-restore.p "$1" </dev/null
    }
    rm world-state.txt
    authenticate world.img >"$out/poplog-restore.log" 2>&1
    test -s world-state.txt
    cmp world-state.txt "$root/runtime/poplog/world-state.txt"
    cp world-state.txt "$out/poplog-restored-state.txt"
    cp world.img bad.img
    printf 'tamper' >> bad.img
    rm world-state.txt
    if authenticate bad.img >"$out/poplog-tamper.log" 2>&1; then
        echo 'POPLOG=FAIL accepted tampered image'; return 1
    fi
    grep -x 'POPLOG HASH MISMATCH' "$out/poplog-tamper.log"
    test ! -e world-state.txt
    timeout 120 "$pop" pop11 endworld-test.p </dev/null >"$out/poplog-end.log" 2>&1
    grep -F "END-WORLD: workers terminated, leases revoked" "$out/poplog-end.log"
    awk '/AFTER END-WORLD demons:/ { getline; if ($0 ~ /\[\]/) a=1 } /AFTER END-WORLD started:/ { getline; if ($0 ~ /<false>/) b=1 } END { exit !(a && b) }' "$out/poplog-end.log"
    sha256sum -c "$out/poplog-image.sha256"
    printf 'POPLOG=PASS\n'
)
# Execute each requested backend separately and record the actual status.
case "$mode" in smalltalk|all) gst_test & pid=$!; wait "$pid" || failed=1;; esac
case "$mode" in poplog|all) pop_test & pid=$!; wait "$pid" || failed=1;; esac
exit "$failed"
