`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


module tb_power_gated_strain_monitor;
    reg clk = 0;
    reg rst_n = 0;
    reg sleep_mode = 0;
    reg [31:0] hCogFixed;
    reg [31:0] hSafeFixed = 32'd2000;
    wire strainHigh;
    wire strainCritical;
    wire [31:0] icpFixed;

    power_gated_strain_monitor dut (
        .clk(clk),
        .rst_n(rst_n),
        .sleep_mode(sleep_mode),
        .hCogFixed(hCogFixed),
        .hSafeFixed(hSafeFixed),
        .strainHigh(strainHigh),
        .strainCritical(strainCritical),
        .icpFixed(icpFixed)
    );

    always #5 clk = ~clk;

    initial begin
        rst_n = 0;
        hCogFixed = 32'd0;
        #20 rst_n = 1;

        // Test 1: Normal operation (below threshold)
        hCogFixed = 32'd1200;
        #20;
        assert(!strainHigh && !strainCritical)
            else $error("TEST 1 FAILED: False alarm below threshold");
        $display("TEST 1 PASSED: Below threshold, no alarm");

        // Test 2: High strain (above 70%)
        hCogFixed = 32'd1500;
        #20;
        assert(strainHigh && !strainCritical)
            else $error("TEST 2 FAILED: strainHigh not asserted at 1500");
        $display("TEST 2 PASSED: High strain detected");

        // Test 3: Critical strain (above 85%)
        hCogFixed = 32'd1800;
        #20;
        assert(strainHigh && strainCritical)
            else $error("TEST 3 FAILED: strainCritical not asserted at 1800");
        $display("TEST 3 PASSED: Critical strain detected");

        // Test 4: Enter sleep mode - state retained
        sleep_mode = 1;
        #20;
        assert(strainHigh && strainCritical)
            else $error("TEST 4 FAILED: State not retained during sleep");
        $display("TEST 4 PASSED: State retained during sleep");

        // Test 5: Input changes during sleep are ignored
        hCogFixed = 32'd500;
        #20;
        assert(strainHigh && strainCritical)
            else $error("TEST 5 FAILED: Responded to input during sleep");
        $display("TEST 5 PASSED: Input ignored during sleep");

        // Test 6: Exit sleep mode - reflects current input
        sleep_mode = 0;
        #20;
        assert(!strainHigh && !strainCritical)
            else $error("TEST 6 FAILED: Did not update on wake");
        $display("TEST 6 PASSED: Correct state after wake");

        $display("ALL POWER GATING TESTS PASSED");
        $finish;
    end
endmodule
