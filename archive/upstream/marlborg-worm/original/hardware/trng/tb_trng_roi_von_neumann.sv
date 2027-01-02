`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


module tb_trng_roi_von_neumann;
    reg clk = 0;
    reg rst_n = 0;
    wire [31:0] entropy;

    trng_roi_von_neumann dut (
        .clk(clk),
        .rst_n(rst_n),
        .entropy(entropy)
    );

    always #5 clk = ~clk;

    // Collect entropy samples
    integer sample_idx = 0;
    integer fd;

    initial begin
        fd = $fopen("trng_samples.bin", "wb");
        rst_n = 0;
        #100 rst_n = 1;
    end

    always @(posedge clk) begin
        if (rst_n && entropy !== 32'b0) begin
            $fwrite(fd, "%u", entropy);
            sample_idx = sample_idx + 1;
            if (sample_idx >= 1000000) begin
                $fclose(fd);
                $display("Collected 1M entropy samples");
                $display("Run NIST SP 800-90B assessment:");
                $display("  ./assess_entropy -i trng_samples.bin -t 1000000");
                $finish;
            end
        end
    end

    initial begin
        #100000000; // 100ms timeout
        $display("TIMEOUT: Only collected %0d samples", sample_idx);
        $fclose(fd);
        $finish;
    end
endmodule
