//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
// All rights reserved.

module icp_guard_formal_verification (
    input wire clk,
    input wire rst_n,
    input wire [15:0] s_bh_fixed,
    input wire [15:0] h_measured_fixed,
    input wire priority_ok,
    input wire access_granted,
    input wire overflow_flag
);

    // Bind evaluation to the system clock
    default clocking @(posedge clk); endclocking
    default disable iff (!rst_n);

    // PROPERTY 1: Entropy Overflow Absolute Block
    // If measured entropy exceeds safe bounds, access MUST NOT be granted in the next cycle.
    property p_entropy_blocks_access;
        (h_measured_fixed > s_bh_fixed) |=> !(access_granted);
    endproperty
    assert_entropy_blocks: assert property(p_entropy_blocks_access);

    // PROPERTY 2: Priority Hijack Absolute Block
    // If priority is out of bounds, access MUST NOT be granted, ignoring entropy state.
    property p_priority_blocks_access;
        (!priority_ok) |=> !(access_granted);
    endproperty
    assert_priority_blocks: assert property(p_priority_blocks_access);

    // PROPERTY 3: State Corruption Detection (The Overflow Flag)
    // If an attacker with valid priority hits the entropy wall, the system MUST flag it.
    property p_overflow_flag_triggers;
        ((h_measured_fixed > s_bh_fixed) && priority_ok) |=> (overflow_flag);
    endproperty
    assert_overflow_flag: assert property(p_overflow_flag_triggers);

    // PROPERTY 4: Liveness (No Deadlock)
    // If the system is strictly within biological bounds and priority is valid, access is granted.
    property p_liveness_valid_access;
        ((h_measured_fixed <= s_bh_fixed) && priority_ok) |=> (access_granted);
    endproperty
    assert_valid_access: assert property(p_liveness_valid_access);

endmodule
