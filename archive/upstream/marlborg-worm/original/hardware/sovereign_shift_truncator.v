`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


module sovereign_shift_truncator (
    input wire clk,
    input wire rst_n,
    output reg [11:0] theta_fixed,
    output reg trunc_valid
);

// Fixed-point parameters
// theta = 89/2462, scaled by 2^12 = 4096
// Result: 89 * 4096 / 2462 = 148.16... -> 148
localparam [15:0] NUMERATOR = 16'd89;
localparam [15:0] DENOMINATOR = 16'd2462;

// Internal registers for division algorithm
reg [31:0] remainder;
reg [11:0] quotient;
reg [4:0] bit_counter;
reg computing;

// Non-restoring division: computes (NUMERATOR * 4096) / DENOMINATOR
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        remainder <= 32'd0;
        quotient <= 12'd0;
        bit_counter <= 5'd0;
        theta_fixed <= 12'd0;
        trunc_valid <= 1'b0;
        computing <= 1'b0;
    end else begin
        trunc_valid <= 1'b0;

        if (!computing) begin
            // Initialize: remainder = NUMERATOR * 4096
            remainder <= {4'd0, NUMERATOR, 12'd0};
            quotient <= 12'd0;
            bit_counter <= 5'd12;
            computing <= 1'b1;
        end else if (bit_counter > 5'd0) begin
            // Trial subtraction
            if (remainder >= {16'd0, DENOMINATOR}) begin
                remainder <= remainder - {16'd0, DENOMINATOR};
                quotient <= {quotient[10:0], 1'b1};
            end else begin
                quotient <= {quotient[10:0], 1'b0};
            end

            // Shift remainder for next bit
            remainder <= remainder << 1;
            bit_counter <= bit_counter - 5'd1;
        end else begin
            // Done: output result
            theta_fixed <= quotient;
            trunc_valid <= 1'b1;
            computing <= 1'b0;
        end
    end
end

endmodule
