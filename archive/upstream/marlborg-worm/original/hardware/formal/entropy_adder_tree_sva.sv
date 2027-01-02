//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
// All rights reserved.

module entropy_adder_tree_formal (
    input wire clk,
    input wire rst_n,
    input wire truncatorValid,
    input wire [11:0] thetaFixed,
    input wire [31:0] operationCount,
    input wire hashRemoved,
    input wire [15:0] deltaRules,
    input wire [31:0] hCogFixed
);

    default clocking @(posedge clk); endclocking
    default disable iff (!rst_n);

    // PROPERTY 1: Baseline entropy
    // When N=0, hash present, no rules -> H_cog = 1000 (0.1000 nats)
    property p_adder_baseline;
        (truncatorValid && (operationCount == 32'd0) && !hashRemoved && (deltaRules == 16'd0)) |=>
            (hCogFixed == 32'd1000);
    endproperty
    assert_baseline: assert property(p_adder_baseline);

    // PROPERTY 2: Hash removal adds exactly 400
    property p_hash_removal_effect;
        (truncatorValid && (operationCount == 32'd0) && hashRemoved && (deltaRules == 16'd0)) |=>
            (hCogFixed == 32'd1400);
    endproperty
    assert_hash_effect: assert property(p_hash_removal_effect);

    // PROPERTY 3: Marlborg growth is monotonic
    property p_marlborg_monotonic;
        (deltaRules > 16'd0) |=> (hCogFixed >= 32'd1000);
    endproperty
    assert_marlborg_mono: assert property(p_marlborg_monotonic);

    // PROPERTY 4: No overflow (stays within 32-bit range)
    property p_no_overflow;
        (hCogFixed < 32'd4_000_000);
    endproperty
    assert_no_overflow: assert property(p_no_overflow);

    // PROPERTY 5: Critical threshold (440 rules always dangerous)
    property p_440_rules_always_dangerous;
        (deltaRules >= 16'd440) |=> (hCogFixed > 32'd2000);
    endproperty
    assert_440_critical: assert property(p_440_rules_always_dangerous);

endmodule
