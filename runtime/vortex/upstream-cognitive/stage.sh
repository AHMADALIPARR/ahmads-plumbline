#!/bin/sh
# Source this function; never replace either original loader or runtime.
stage_world() {
    world=$1
    mkdir -p "$world/smalltalk"
    cp "$root/runtime/panic/panic-gst-loader.st" "$world/"
    cp "$root/runtime/panic/smalltalk/StateMachine.st" "$world/smalltalk/"
    cp "$root/runtime/vortex/snakltalk-gst-loader.st" "$root/runtime/vortex/snakltalk.st" "$root/runtime/vortex/snakltalk-vortex.st" "$world/"
    cp "$root/archive/upstream/sov-kernel-monster-smalltalk/derivative/BobQuantumMath.gst.st" "$world/"
    cp "$here/BobRNG.gst.st" "$here/CognitiveVortex.gst.st" "$here/PanicCognitiveSession.gst.st" "$world/"
    cp "$here/Load.gst.st" "$world/panic-gst-test.st"
    cp "$here/SessionTest.gst.st" "$world/snakltalk-test.st"
}
run_world() (
    cd "$1"
    # Both historical loaders use fixed /tmp dialect translation paths.
    flock /tmp/plumbline-panic.lock flock /tmp/plumbline-snakltalk.lock timeout 60 "${GST:-gst}" -q panic-gst-loader.st </dev/null
)
# GNU Smalltalk can exit zero on compile/execute diagnostics; fail closed.
no_diagnostics() {
    if grep -Eq '(^Object: .* error:|did not understand|UndefinedObject>>|Parse error|expected object|Unterminated string)' "$1"; then return 1; fi
}
