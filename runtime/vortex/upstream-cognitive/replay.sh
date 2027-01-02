#!/bin/sh
set -eu
umask 077
[ "$#" -eq 1 ] || { echo "usage: replay.sh FRESH_OUTPUT_DIRECTORY" >&2;exit 2; }
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/../../.." && pwd)
mkdir "$1";out=$(realpath "$1")
work=$(mktemp -d);trap 'rm -rf "$work"' EXIT HUP INT TERM
. "$here/stage.sh"
export PATH="$(dirname "$(command -v "${GST:-gst}")"):$PATH"
# Existing native restore driver invokes gst by name.
command -v gst >/dev/null
export LANG=C.utf8 LC_ALL=C.utf8
a="$root/archive/upstream/sov-kernel-monster-smalltalk"
b="$root/archive/upstream/bob-ide-janet"
tab=$(printf '\t')
tail -n +2 "$a/source-lock.tsv" | while IFS="$tab" read -r path mode blob bytes; do
    test "$(git hash-object "$a/original/$path")" = "$blob"
    test "$(wc -c < "$a/original/$path")" = "$bytes"
    printf '%s\t%s\n' "$path" "$blob"
done > "$out/smalltalk-source-lock.tsv"
test "$(wc -l < "$out/smalltalk-source-lock.tsv")" = 9
while IFS="$tab" read -r blob path; do
    test "$(git hash-object "$b/original/$path")" = "$blob"
    printf '%s\t%s\n' "$path" "$blob"
done < "$b/source-lock.tsv" > "$out/bob-source-lock.tsv"
test "$(wc -l < "$out/bob-source-lock.tsv")" = 12
"${GST:-gst}" --version > "$out/gst-version.txt"
"${FC:-gfortran}" --version > "$out/fortran-version.txt"
mkdir "$work/rng"
src="$b/original/quantum-piper/kernels/fortran/src"
(cd "$work/rng"; "${FC:-gfortran}" -std=f2018 -O2 -fwrapv "$src/bob_kinds.f90" "$src/bob_errors.f90" "$src/bob_rng.f90" "$here/RngReference.f90" -o ref; ./ref) > "$out/rng-reference.tsv"
"${GST:-gst}" -q "$here/BobRNG.gst.st" "$here/RngTest.st" > "$out/rng-smalltalk.tsv" 2>&1
cmp "$out/rng-reference.tsv" "$out/rng-smalltalk.tsv"
test "$(wc -l < "$out/rng-smalltalk.tsv")" = 1024
"${GST:-gst}" -q "$a/derivative/BobQuantumMath.gst.st" "$here/BobRNG.gst.st" "$here/CognitiveVortex.gst.st" "$here/Controls.st" > "$out/controls.tsv" 2>&1
no_diagnostics "$out/controls.tsv"
grep -qx COGNITIVE_CONTROLS=8 "$out/controls.tsv"
stage_world "$work/world"
cp "$here/Scenario.st" "$work/world/SessionScenario.st"
printf '10\n' > "$work/world/cut.txt"
run_world "$work/world" > "$out/full.log" 2>&1
no_diagnostics "$out/full.log"
grep -E '^STEP[[:space:]]|^SEMANTIC[[:space:]]|^FINAL_PASS$' "$out/full.log" > "$out/full.tsv"
grep -qx FINAL_PASS "$out/full.tsv"
test "$(grep -c '^STEP' "$out/full.tsv")" = 10
test "$(grep -c '^SEMANTIC' "$out/full.tsv")" = 1
grep '^STEP' "$out/full.tsv" > "$out/fsm.tsv"
cmp "$here/expected-fsm.tsv" "$out/fsm.tsv"
run_world "$work/world" > "$out/fresh.log" 2>&1
no_diagnostics "$out/fresh.log"
grep -E '^STEP[[:space:]]|^SEMANTIC[[:space:]]|^FINAL_PASS$' "$out/fresh.log" > "$out/fresh.tsv"
cmp "$out/full.tsv" "$out/fresh.tsv"
for cut in $(seq 0 9); do
    printf '%s\n' "$cut" > "$work/world/cut.txt"
    run_world "$work/world" > "$out/cut-$cut.log" 2>&1
    no_diagnostics "$out/cut-$cut.log"
    grep -qx CHECKPOINT_SAVED "$out/cut-$cut.log"
    image="$work/world/cognitive-panic.im"
    sha256sum "$image" | cut -d' ' -f1 > "$work/checkpoint.sha256"
    bash "$root/runtime/vortex/snakltalk-restore.sh" "$image" "$work/checkpoint.sha256" "$here/Restore.st" 60 > "$out/restore-$cut.log" 2>&1
    no_diagnostics "$out/restore-$cut.log"
    grep '^BEFORE' "$out/cut-$cut.log" > "$work/before"
    grep '^BEFORE' "$out/restore-$cut.log" > "$work/after"
    cmp "$work/before" "$work/after"
    { grep '^STEP' "$out/cut-$cut.log" || test "$cut" = 0; grep -E '^STEP[[:space:]]|^SEMANTIC[[:space:]]|^FINAL_PASS$' "$out/restore-$cut.log"; } > "$work/continued"
    cmp "$out/full.tsv" "$work/continued"
    printf '%s\tPASS\n' "$cut" >> "$out/checkpoints.tsv"
done
cp "$image" "$work/tampered.im";printf x >> "$work/tampered.im"
if bash "$root/runtime/vortex/snakltalk-restore.sh" "$work/tampered.im" "$work/checkpoint.sha256" "$here/Restore.st" 60 > "$out/tampered.log" 2>&1; then exit 1;fi
grep -q 'HASH MISMATCH' "$out/tampered.log"
! grep -q '^BEFORE' "$out/tampered.log"
# Actual standalone production entry point, with deterministic public event data.
printf '%s\n' SHIFT NO_ACTION REDUCE NO_ACTION SHIFT REDUCE SYNC NO_ACTION ESCALATE_REQ SHIFT > "$work/events"
sh "$here/run.sh" "$work/events" 42 > "$out/dispatch.tsv"
{ sed '$d' "$out/full.tsv"; echo DISPATCH_COMPLETE; } > "$work/dispatch-expected"
cmp "$work/dispatch-expected" "$out/dispatch.tsv"
printf '%s\n' SHIFT BAD_EVENT > "$work/bad"
if sh "$here/run.sh" "$work/bad" 42 > "$out/bad-dispatch.log" 2>&1; then exit 1;fi
! grep -q '^STEP' "$out/bad-dispatch.log"
# Existing unmodified native Panic regression.
mkdir -p "$work/old-panic/smalltalk"
cp "$root/runtime/panic/panic-gst-loader.st" "$root/runtime/panic/panic-gst-test.st" "$work/old-panic/"
cp "$root/runtime/panic/smalltalk/StateMachine.st" "$work/old-panic/smalltalk/"
run_world "$work/old-panic" > "$out/panic-original.log" 2>&1
no_diagnostics "$out/panic-original.log"
grep -qx 'PANIC_CHECKS: 27/27' "$out/panic-original.log"
printf 'original_panic_checks\t27/27\nnonnormal_drain\tWITHHELD\noriginal_smalltalk_blobs\t9\noriginal_BOB_blobs\t12\nRNG_parity\t1024/1024\ncognitive_controls\t8/8\nFSM_events\t10/10\ncheckpoint_cuts\t10/10\ntampered_image\tREJECTED\nmalformed_event\tREJECTED\nworld_ticks\t0\n' > "$out/qualification.tsv"
(cd "$out";sha256sum smalltalk-source-lock.tsv bob-source-lock.tsv rng-reference.tsv rng-smalltalk.tsv controls.tsv fsm.tsv full.tsv fresh.tsv checkpoints.tsv dispatch.tsv qualification.tsv > canonical.sha256)
cat "$out/qualification.tsv"
