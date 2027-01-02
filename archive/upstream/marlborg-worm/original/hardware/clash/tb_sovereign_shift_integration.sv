`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


module tb_sovereign_shift_integration;
    // Clock and reset
    reg clk = 0;
    reg rst_n = 0;
    wire en = 1'b1;

    // Truncator connections
    wire [11:0] theta_fixed;

    // Entropy overflow detector parameters
    localparam integer S_BH_FIXED = 2000;      // 0.20 * 10000
    localparam integer H_MEASURED_FIXED = 2500; // 0.25 * 10000 (overflow)
    localparam PRIORITY_OK = 1'b1;

    // Overflow detector connections
    wire access_granted;
    wire overflow_flag;

    // DUT: Clash-generated truncator
    SovereignShiftTruncator dut (
        .clk(clk),
        .rst(!rst_n),
        .en(en),
        .valid(1'b1),
        .thetaFixed(theta_fixed)
    );

    // SPICE-verified entropy overflow detector
    entropy_overflow_detector overflow_det (
        .clk(clk),
        .rst_n(rst_n),
        .s_bh_fixed(S_BH_FIXED[15:0]),
        .h_measured_fixed(H_MEASURED_FIXED[15:0]),
        .priority_ok(PRIORITY_OK),
        .access_granted(access_granted),
        .overflow_flag(overflow_flag)
    );

    // Clock generation: 100 MHz
    always #5 clk = ~clk;

    // Reset sequence
    initial begin
        rst_n = 0;
        #20 rst_n = 1;
    end

    // Monitor and verify
    initial begin
        @(posedge rst_n);

        // Wait for truncator to complete (14 cycles)
        repeat (14) @(posedge clk);

        // Verify truncation result
        if (theta_fixed !== 12'd148) begin
            $error("TRUNCATION FAILED: Expected 148, got %0d", theta_fixed);
        end else begin
            $display("TRUNCATION SUCCESS: theta_fixed = %0d (0x%h)", theta_fixed, theta_fixed);
        end

        // Verify entropy overflow detection
        @(posedge clk);
        if (overflow_flag !== 1'b1) begin
            $error("OVERFLOW DETECTION FAILED: Expected flag=1, got %0d", overflow_flag);
        end else begin
            $display("OVERFLOW DETECTION SUCCESS: Flag = %0d", overflow_flag);
        end

        if (access_granted !== 1'b0) begin
            $error("ACCESS GATE FAILED: Expected blocked, got granted");
        end else begin
            $display("ACCESS GATE SUCCESS: Blocked during overflow");
        end

        $finish;
    end

    // VCD dump
    initial begin
        $dumpfile("sovereign_shift_integration.vcd");
        $dumpvars(0, tb_sovereign_shift_integration);
    end
endmodule
