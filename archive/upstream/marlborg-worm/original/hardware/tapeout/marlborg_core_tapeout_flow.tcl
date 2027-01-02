#
# Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
# All rights reserved.

# ==========================================================================
# Marlborg-Wormhole 7nm Tapeout Flow (marlborg_core_tapeout_flow.tcl)
# Target: TSMC N7FFC (7nm FinFET) | Core Voltage: 0.72V | IO Voltage: 1.8V
# ==========================================================================

# 1. ENVIRONMENT SETUP
set_env(APR_HOME) "/tools/synopsys/IC_Compiler2-2020.03"
set_env(FLEXLM_TIMEOUT) 10000000
setenv SYNOPSYS_DISABLE_PROTECTED_ERRORS 1

# 2. READ DESIGN & LIBRARIES
read_hdl -format verilog \
  SovereignShiftTruncator.v \
  EntropyAdderTree.v \
  WormChainInterface.v \
  strain_monitor.v \
  wddl_and.v \
  side_channel_jitter_engine.v \
  icp_auth_guard_circom.v

link -design marlborg_core -library tsmc_n7ffc_typical.lib

# 3. APPLY PHYSICAL CONSTRAINTS (FROM OUR SDC)
read_sdc marlborg_core_7nm.sdc

# 4. FLOORPLANNING
create_floorplan -die_area {0 0 100 100} -core_area {10 10 90 90}
create_power_grid -horizontal -vertical -spacing 2.0 -width 1.2

# 5. PLACEMENT (WITH CRYPTO ISOLATION)
place_opt -disable_timing_driven
place_opt -timing_driven -effort high

# ISOLATE CRYPTO BLOCKS PER SDC
create_placement_blockage -name worm_chain_blockage \
  -rectangle {40 40 60 60} \
  -cells [get_cells worm_chain_crypto_block]
set_placement_fixed [get_cells worm_chain_crypto_block] -fix

create_placement_blockage -name icp_auth_blockage \
  -rectangle {30 30 50 50} \
  -cells [get_cells icp_auth_guard_block]
set_placement_fixed [get_cells icp_auth_guard_block] -fix

# 6. CLOCK TREE SYNTHESIS (CTS)
clock_opt -clock sys_clk -buffer_list {CLKBUFX2 CLKBUFX4} -invertible_buffers
cts_clk -clock sys_clk -buffer_list {CLKBUFX2 CLKBUFX4} -skew_group sys_clk

# 7. ROUTING
route_opt -effort high -disable_timing_driven
route_opt -effort high -timing_driven

# 8. POWER GRID INTEGRATION
create_power_stripe -horizontal -voltage VDD -width 1.2 -spacing 2.0
create_power_stripe -vertical -voltage VDD -width 1.2 -spacing 2.0
create_power_stripe -horizontal -voltage VSS -width 1.2 -spacing 2.0
create_power_stripe -vertical -voltage VSS -width 1.2 -spacing 2.0

# 9. SIGNOFF CHECKS
report_timing -delay_type max -max_paths 10 -slack_lesser_than 0
report_timing -delay_type min -max_paths 10 -slack_greater_than 0
report_power -hierarchical
report_area
report_drc
report_lvs

# 10. GDSII STREAMOUT
write -format gdsii -hierarchy -output marlborg_core.gds

# 11. POWER INTENT (UPF) GENERATION
create_upf -name marlborg_core_upf -supply_set VDD_ALWAYS_ON \
  -ports [get_ports VDD_ALWAYS_ON] -supply_set VDD_MAIN \
  -ports [get_ports VDD_MAIN] -supply_set VSS \
  -ports [get_ports VSS]
write_upf -output marlborg_core.upf
