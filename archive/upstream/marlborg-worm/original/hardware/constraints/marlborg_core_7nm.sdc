# ==========================================================================
# Marlborg-Wormhole 7nm Implementation Constraints (marlborg_core_7nm.sdc)
# Target: TSMC N7 FinFET | Frequency: 100 MHz (10.0ns)
# ==========================================================================

# 1. Operating Conditions & Units
set_units -time ns -resistance kOhm -capacitance pF -voltage V -current mA
set_operating_conditions -max ss_0p65v_125c -min ff_0p88v_m40c

# 2. Clock Definitions
create_clock -name sys_clk -period 10.00 -waveform {0 5.00} [get_ports clk]

# Clock variations for 7nm (OCV - On-Chip Variation)
set_clock_uncertainty -setup 0.050 [get_clocks sys_clk]
set_clock_uncertainty -hold 0.020 [get_clocks sys_clk]
set_clock_transition -max 0.040 [get_clocks sys_clk]

# 3. I/O Delays (20% of clock period for external routing)
set_input_delay -max 2.00 -clock sys_clk [all_inputs]
set_input_delay -min 0.20 -clock sys_clk [all_inputs]
set_output_delay -max 2.00 -clock sys_clk [all_outputs]
set_output_delay -min 0.20 -clock sys_clk [all_outputs]

# Asynchronous reset (no delay constraints)
set_false_path -from [get_ports rst_n]

# 4. Area & Physical Constraints
set_max_fanout 20 [current_design]
set_max_transition 0.150 [current_design]
set_max_capacitance 0.050 [current_design]

# 5. Multicycle Paths (Sovereign Shift Truncator: 14-cycle division)
set_multicycle_path -setup 13 -from [get_cells {truncator_inst/remainder_reg[*]}] \
                              -to   [get_cells {truncator_inst/theta_fixed_reg[*]}]
set_multicycle_path -hold  12 -from [get_cells {truncator_inst/remainder_reg[*]}] \
                              -to   [get_cells {truncator_inst/theta_fixed_reg[*]}]

# 6. Cryptographic Hard-Macro Isolation
# Prevent logic optimization across secure boundaries (side-channel barrier)
set_dont_touch [get_cells worm_chain_crypto_block] true
set_dont_touch [get_cells icp_auth_guard_block] true

# 7. Power Intent (UPF integration)
# Strain monitor remains powered during crypto sleep states
set_voltage_area -name VDD_ALWAYS_ON [get_cells strain_monitor_inst]
