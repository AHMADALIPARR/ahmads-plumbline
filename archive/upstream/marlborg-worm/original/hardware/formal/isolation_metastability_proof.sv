`timescale 1ns/1ps
//
// Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC


// Formal proof: power gating sequence does not introduce metastability.
// Guarantees isolation asserts before power collapses and does not release
// until power is fully restored and stable.
module isolation_metastability_proof (
    input wire clk,
    input wire rst_n,
    input wire sleep_mode,
    input wire iso_en,
    input wire vdd_main_stable,
    input wire [31:0] gated_data,
    input wire [31:0] iso_data
);

    default clocking @(posedge clk); endclocking
    default disable iff (!rst_n);

    // PROPERTY 1: Isolation Precedes Power Down
    // Isolation must assert (drop to 0) strictly before VDD_MAIN becomes unstable.
    property p_iso_before_sleep;
        $fell(vdd_main_stable) |-> $past(!iso_en, 1);
    endproperty
    assert_iso_before_sleep: assert property(p_iso_before_sleep);

    // PROPERTY 2: Power Stabilizes Before Isolation Release
    // VDD_MAIN must be fully stable before isolation is released (rises to 1).
    property p_power_before_iso_release;
        $rose(iso_en) |-> $past(vdd_main_stable, 1);
    endproperty
    assert_power_before_iso_release: assert property(p_power_before_iso_release);

    // PROPERTY 3: Zero-Metastability Clamping
    // When isolated, output data holds deterministic clamped state (0),
    // preventing floating voltages from causing intermediate CMOS logic levels.
    property p_deterministic_clamp;
        (!iso_en) |-> (iso_data == 32'b0);
    endproperty
    assert_deterministic_clamp: assert property(p_deterministic_clamp);

    // PROPERTY 4: Valid Data Transfer Only When Powered
    // Data from main domain is only passed if power is stable and isolation inactive.
    property p_safe_data_transfer;
        (iso_en && vdd_main_stable) |-> (iso_data == gated_data);
    endproperty
    assert_safe_data_transfer: assert property(p_safe_data_transfer);

endmodule
