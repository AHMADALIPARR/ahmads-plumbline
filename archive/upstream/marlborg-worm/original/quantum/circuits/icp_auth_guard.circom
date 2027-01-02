//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
// All rights reserved.

pragma circom 2.1.6;

include "./node_modules/circomlib/circuits/bitify.circom";
include "./node_modules/circomlib/circuits/comparators.circom";

template ICPAuthGuard() {
    // Private physiological telemetry inputs (P1, P2, P3 waveform components)
    signal input p1_percussion;
    signal input p2_tidal;
    signal input p3_dicrotic;

    // Rule execution parameters
    signal input rulePriority;
    signal input expectedMaxPriority;
    signal input authSignatureValid;

    // Public output verification flag
    signal output accessGranted;

    // 1. Enforce priority ceiling to block most-positive-fixnum hijacking
    component le = LessEqThan(64);
    le.in[0] <== rulePriority;
    le.in[1] <== expectedMaxPriority;

    // 2. Validate ICP compliance constraint (P2 <= P1 indicates valid intracranial elasticity)
    component p2_check = LessEqThan(32);
    p2_check.in[0] <== p2_tidal;
    p2_check.in[1] <== p1_percussion;

    // 3. Aggregate constraints for execution authorization
    signal priorityOk;
    priorityOk <== le.out;

    signal icpOk;
    icpOk <== p2_check.out;

    signal intermediate;
    intermediate <== priorityOk * icpOk;
    accessGranted <== intermediate * authSignatureValid;

    accessGranted === 1;
}

component main {public [expectedMaxPriority]} = ICPAuthGuard();
