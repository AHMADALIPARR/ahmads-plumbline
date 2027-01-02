`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


// WDDL Dual-Rail AND Gate for cryptographic threshold comparisons.
// Guarantees constant power consumption regardless of input data.
// Precharge phase: both rails driven to 0.
// Evaluation phase: exactly one rail transitions to 1.
module wddl_and (
    input wire clk,
    input wire a_t,   // Input A True rail
    input wire a_f,   // Input A False rail
    input wire b_t,   // Input B True rail
    input wire b_f,   // Input B False rail
    output reg q_t,   // Output True rail
    output reg q_f    // Output False rail
);

    always @(posedge clk or negedge clk) begin
        if (!clk) begin
            // Precharge: pull all outputs to 0
            q_t <= 1'b0;
            q_f <= 1'b0;
        end else begin
            // Evaluation: exactly ONE output transitions 0->1
            q_t <= a_t & b_t;
            q_f <= a_f | b_f;   // De Morgan: (A & B)' = A' | B'
        end
    end

endmodule
