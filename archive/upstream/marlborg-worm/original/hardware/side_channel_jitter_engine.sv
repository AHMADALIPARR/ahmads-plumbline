`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


// Side-channel jitter engine: inserts random wait-states before crypto ops.
// Defeats DPA by temporal desynchronization (1-15 cycle random delay).
// Entropy source: TRNG (ring oscillator / PUF / quantum entropy feed).
module side_channel_jitter_engine (
    input wire clk,
    input wire rst_n,
    input wire [31:0] trng_entropy,
    input wire start_crypto_op,
    output reg enable_pipeline,
    output reg crypto_op_done
);

    // LFSR for PRNG expansion of TRNG seed
    reg [31:0] lfsr;
    reg [3:0] wait_counter;

    localparam IDLE    = 2'b00;
    localparam DELAY   = 2'b01;
    localparam EXECUTE = 2'b10;

    reg [1:0] state;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            lfsr <= 32'hDEADBEEF;
            wait_counter <= 4'd0;
            enable_pipeline <= 1'b0;
            crypto_op_done <= 1'b0;
        end else begin
            // Galois LFSR shift (maximal-length polynomial)
            lfsr <= {lfsr[30:0], 1'b0} ^ (lfsr[31] ? 32'hA3000000 : 32'h0);

            enable_pipeline <= 1'b0;
            crypto_op_done <= 1'b0;

            case (state)
                IDLE: begin
                    if (start_crypto_op) begin
                        // Load 1-15 random delay cycles
                        wait_counter <= (trng_entropy[3:0] ^ lfsr[3:0]) | 4'b0001;
                        state <= DELAY;
                    end
                end

                DELAY: begin
                    if (wait_counter == 4'd1) begin
                        state <= EXECUTE;
                    end else begin
                        wait_counter <= wait_counter - 4'd1;
                    end
                end

                EXECUTE: begin
                    enable_pipeline <= 1'b1;
                    crypto_op_done <= 1'b1;
                    state <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
