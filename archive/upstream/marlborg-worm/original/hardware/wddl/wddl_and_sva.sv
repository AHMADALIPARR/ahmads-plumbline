`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


module wddl_and_formal (
    input wire clk,
    input wire a_t,
    input wire a_f,
    input wire b_t,
    input wire b_f,
    input wire q_t,
    input wire q_f
);

    // PROPERTY 1: Precharge Phase
    // During clock low, both outputs must be 0
    property p_wddl_precharge;
        @(negedge clk)
        (q_t === 1'b0) && (q_f === 1'b0);
    endproperty
    assert_precharge: assert property(p_wddl_precharge);

    // PROPERTY 2: Constant Hamming Weight
    // During evaluation (clock high), exactly one rail is 1
    property p_wddl_constant_hamming;
        @(posedge clk)
        (q_t ^ q_f === 1'b1);
    endproperty
    assert_hamming: assert property(p_wddl_constant_hamming);

    // PROPERTY 3: Complementarity
    // True and false rails are always complementary during evaluation
    property p_wddl_complementary;
        @(posedge clk)
        (q_t !== q_f);
    endproperty
    assert_complementary: assert property(p_wddl_complementary);

    // PROPERTY 4: No Glitches
    property p_wddl_no_glitches;
        @(posedge clk)
        !($isunknown(q_t)) && !($isunknown(q_f));
    endproperty
    assert_no_glitches: assert property(p_wddl_no_glitches);

endmodule
