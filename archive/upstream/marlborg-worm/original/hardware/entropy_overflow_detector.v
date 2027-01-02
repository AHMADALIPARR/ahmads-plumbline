`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


module entropy_overflow_detector (
    input wire clk,
    input wire rst_n,
    input wire [15:0] s_bh_fixed,
    input wire [15:0] h_measured_fixed,
    input wire priority_ok,
    output reg access_granted,
    output reg overflow_flag
);

// Authorization logic: access only when entropy is within bounds AND priority valid
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        access_granted <= 1'b0;
        overflow_flag <= 1'b0;
    end else begin
        // Overflow: entropy exceeds bound while priority is valid
        overflow_flag <= (h_measured_fixed > s_bh_fixed) & priority_ok;
        // Access: both checks must pass
        access_granted <= priority_ok & (h_measured_fixed <= s_bh_fixed);
    end
end

endmodule
