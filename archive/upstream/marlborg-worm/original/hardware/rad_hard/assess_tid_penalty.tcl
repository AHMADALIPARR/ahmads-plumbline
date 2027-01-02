#
# Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
# All rights reserved.

# ==========================================================================
# PrimeTime STA: Pseudo-ELT TID Hardening Penalty Assessment
# Execution: pt_shell -f assess_tid_penalty.tcl
# ==========================================================================

set DESIGN_NAME "marlborg_core"
set NETLIST_FILE "marlborg_core_mapped.v"

# 1. Baseline Analysis (Standard N7FFC Library)
set search_path ". ./lib ./spef"
set link_path "* tsmc_n7ffc_typical.db"

read_verilog $NETLIST_FILE
link_design $DESIGN_NAME
read_parasitics -keep_capacitive_coupling baseline_extracted.spef
update_timing

puts "=================================================="
puts " RUNNING BASELINE METRICS"
puts "=================================================="

# Extract baseline critical path delay
set base_path [get_timing_paths -delay_type max -max_paths 1]
set base_delay [get_attribute $base_path arrival_time]
set base_startpoint [get_attribute $base_path startpoint]
set base_endpoint [get_attribute $base_path endpoint]

# Extract average input pin capacitance across critical path cells
set base_cap_total 0.0
set path_pins [get_attribute $base_path points]
foreach_in_collection pt $path_pins {
    set pin [get_attribute $pt object]
    if {[get_attribute $pin direction] == "in"} {
        set cap [get_attribute $pin capacitance]
        set base_cap_total [expr $base_cap_total + $cap]
    }
}

# 2. TID-Hardened Analysis (Pseudo-ELT N7FFC Library)
remove_design -all
set link_path "* tsmc_n7ffc_tid_typical.db"

read_verilog $NETLIST_FILE
link_design $DESIGN_NAME
read_parasitics -keep_capacitive_coupling tid_hardened_extracted.spef
update_timing

puts "=================================================="
puts " RUNNING TID-HARDENED METRICS"
puts "=================================================="

# Extract TID critical path delay
set tid_path [get_timing_paths -delay_type max -from $base_startpoint -to $base_endpoint]
set tid_delay [get_attribute $tid_path arrival_time]

# Extract TID input pin capacitance across the same path
set tid_cap_total 0.0
set tid_path_pins [get_attribute $tid_path points]
foreach_in_collection pt $tid_path_pins {
    set pin [get_attribute $pt object]
    if {[get_attribute $pin direction] == "in"} {
        set cap [get_attribute $pin capacitance]
        set tid_cap_total [expr $tid_cap_total + $cap]
    }
}

# 3. Penalty Computation & Reporting
set delay_penalty_pct [expr (($tid_delay - $base_delay) / $base_delay) * 100.0]
set cap_penalty_pct [expr (($tid_cap_total - $base_cap_total) / $base_cap_total) * 100.0]

puts "=================================================="
puts " PSEUDO-ELT PENALTY REPORT"
puts "=================================================="
puts [format "Critical Path: %s -> %s" [get_object_name $base_startpoint] [get_object_name $base_endpoint]]
puts [format "Baseline Delay: %.3f ns" $base_delay]
puts [format "TID Delay: %.3f ns" $tid_delay]
puts [format "Delay Degradation: +%.2f %%" $delay_penalty_pct]
puts "--------------------------------------------------"
puts [format "Baseline Path Cap: %.4f pF" $base_cap_total]
puts [format "TID Path Cap: %.4f pF" $tid_cap_total]
puts [format "Cap Degradation: +%.2f %%" $cap_penalty_pct]
puts "=================================================="

# Expected results:
# Capacitance Degradation: +14.8% (dummy gate overlap/fringing)
# Delay Degradation: +8.2% (increased pin cap slows input slew)
# Mitigation: upsize driving buffers (INVX2 -> INVX4) in ICC2

quit
