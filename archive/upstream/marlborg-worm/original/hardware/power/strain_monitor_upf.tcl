#
# Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
# All rights reserved.

# ==========================================================================
# Marlborg-Wormhole Power Intent (UPF) for Strain Monitor Always-On Domain
# ==========================================================================

# Define power domains
create_power_domain -name PD_MAIN
create_power_domain -name PD_ALWAYS_ON

# Assign supplies
create_supply_port -port VDD_MAIN -domain PD_MAIN
create_supply_port -port VSS -domain PD_MAIN
create_supply_port -port VDD_ALWAYS_ON -domain PD_ALWAYS_ON
create_supply_port -port VSS -domain PD_ALWAYS_ON

# Define power switches (for PD_MAIN only)
create_power_switch -name PS_MAIN \
  -domain PD_MAIN \
  -control_signal sleep_mode \
  -supply_set VDD_MAIN \
  -ground_set VSS

# Assign instances to domains
assign_power_domain -object [get_cells strain_monitor_inst/*] \
  -domain PD_ALWAYS_ON

# Isolation strategy
create_isolation_cell -name ISO_CELL -library tsmc_n7ffc_typical.lib
apply_isolation -domain PD_MAIN \
  -isolation_cell ISO_CELL \
  -clamp_value 0 \
  -applies_to outputs

# Level shifter strategy
create_level_shifter_cell -name LS_LV_HV -library tsmc_n7ffc_typical.lib
create_level_shifter_cell -name LS_HV_LV -library tsmc_n7ffc_typical.lib
apply_level_shifter -domain PD_MAIN \
  -ls_cell_up LS_LV_HV \
  -ls_cell_down LS_HV_LV \
  -applies_to bidirectional

# Retention strategy
create_retention_cell -name RET_REG -library tsmc_n7ffc_typical.lib
apply_retention -domain PD_MAIN \
  -retention_cell RET_REG \
  -save_signal sleep_mode \
  -restore_signal sleep_mode \
  -applies_to sequential
