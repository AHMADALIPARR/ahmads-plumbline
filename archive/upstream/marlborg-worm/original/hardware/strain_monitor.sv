`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


module strain_monitor (
    input wire clk,
    input wire rst_n,
    input wire [31:0] hCogFixed,
    input wire [31:0] hSafeFixed,
    output wire strainHigh,
    output wire strainCritical,
    output wire [31:0] icpFixed
);

    // Thresholds: 70% and 85% of hSafeFixed
    // For hSafeFixed=2000: high=1400, critical=1700
    localparam [31:0] STRAIN_HIGH_THRESHOLD = 32'd1400;
    localparam [31:0] STRAIN_CRITICAL_THRESHOLD = 32'd1700;

    // Compute ICP = max(0, hCogFixed - hSafeFixed)
    wire [31:0] icp_comb;
    assign icp_comb = (hCogFixed > hSafeFixed) ? (hCogFixed - hSafeFixed) : 32'd0;

    // Strain level detection
    wire strain_high_comb;
    wire strain_critical_comb;
    assign strain_high_comb = (icp_comb > STRAIN_HIGH_THRESHOLD);
    assign strain_critical_comb = (icp_comb > STRAIN_CRITICAL_THRESHOLD);

    // Register outputs for timing closure
    reg strain_high_reg;
    reg strain_critical_reg;
    reg [31:0] icp_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            strain_high_reg <= 1'b0;
            strain_critical_reg <= 1'b0;
            icp_reg <= 32'd0;
        end else begin
            strain_high_reg <= strain_high_comb;
            strain_critical_reg <= strain_critical_comb;
            icp_reg <= icp_comb;
        end
    end

    assign strainHigh = strain_high_reg;
    assign strainCritical = strain_critical_reg;
    assign icpFixed = icp_reg;

endmodule
