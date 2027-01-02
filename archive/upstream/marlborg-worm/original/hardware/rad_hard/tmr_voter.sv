`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


// Triple Modular Redundancy (TMR) with Recursive Voting
// Space-grade SEU tolerance: single-event upset in any one replica is masked.
// Layout: 10λ physical separation between replicas (prevents multi-bit SEU).
module tmr_voter #(
    parameter WIDTH = 32
)(
    input wire clk,
    input wire rst_n,
    input wire [WIDTH-1:0] logic_0,
    input wire [WIDTH-1:0] logic_1,
    input wire [WIDTH-1:0] logic_2,
    output reg [WIDTH-1:0] voted_output,
    output reg seu_detected
);

    // Level-1: Triplicated voters (each independently computes majority)
    wire [WIDTH-1:0] vote_0, vote_1, vote_2;

    genvar i;
    generate
        for (i = 0; i < WIDTH; i = i + 1) begin : bitwise_vote
            // Voter 0
            assign vote_0[i] = (logic_0[i] & logic_1[i]) |
                               (logic_1[i] & logic_2[i]) |
                               (logic_0[i] & logic_2[i]);
            // Voter 1
            assign vote_1[i] = (logic_0[i] & logic_1[i]) |
                               (logic_1[i] & logic_2[i]) |
                               (logic_0[i] & logic_2[i]);
            // Voter 2
            assign vote_2[i] = (logic_0[i] & logic_1[i]) |
                               (logic_1[i] & logic_2[i]) |
                               (logic_0[i] & logic_2[i]);
        end
    endgenerate

    // Final voter: majority of the three L1 voters
    wire [WIDTH-1:0] final_vote;
    generate
        for (i = 0; i < WIDTH; i = i + 1) begin : final_majority
            assign final_vote[i] = (vote_0[i] & vote_1[i]) |
                                   (vote_1[i] & vote_2[i]) |
                                   (vote_0[i] & vote_2[i]);
        end
    endgenerate

    // SEU detection: any disagreement among replicas
    wire mismatch_01, mismatch_12, mismatch_02;
    assign mismatch_01 = (logic_0 != logic_1);
    assign mismatch_12 = (logic_1 != logic_2);
    assign mismatch_02 = (logic_0 != logic_2);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            voted_output <= {WIDTH{1'b0}};
            seu_detected <= 1'b0;
        end else begin
            voted_output <= final_vote;
            seu_detected <= mismatch_01 | mismatch_12 | mismatch_02;
        end
    end

endmodule
