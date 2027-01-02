//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
// All rights reserved.

pragma circom 2.1.6;

include "./node_modules/circomlib/circuits/bitify.circom";
include "./node_modules/circomlib/circuits/comparators.circom";

template ICPAuthGuardFixed() {
    // Scaled entropy inputs (H * 10^4 and S_BH * 10^4)
    signal input p1_percussion_fixed; // S_BH fixed-point (12 bits: max 4095)
    signal input p2_tidal_fixed; // Current entropy H fixed-point (12 bits)

    // Rule execution parameters
    signal input rulePriority; // Priority bound (20 bits: max 1,048,575)
    signal input expectedMaxPriority;
    signal input authSignatureValid; // Binary flag (0 or 1)

    signal output accessGranted;

    // 1. Enforce priority ceiling (20 bits)
    component priorityCheck = LessEqThan(20);
    priorityCheck.in[0] <== rulePriority;
    priorityCheck.in[1] <== expectedMaxPriority;

    // 2. Enforce fixed-point entropy bounds: H_fixed <= S_BH_fixed (12 bits)
    component entropyCheck = LessEqThan(12);
    entropyCheck.in[0] <== p2_tidal_fixed;
    entropyCheck.in[1] <== p1_percussion_fixed;

    // 3. Aggregate constraints
    signal intermediate;
    intermediate <== priorityCheck.out * entropyCheck.out;
    accessGranted <== intermediate * authSignatureValid;

    accessGranted === 1;
}

component main {public [p1_percussion_fixed, expectedMaxPriority]} = ICPAuthGuardFixed();
