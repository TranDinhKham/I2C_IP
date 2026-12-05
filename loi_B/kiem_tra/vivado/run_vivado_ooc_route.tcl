# ============================================================================
# Vivado 2023.2 - out-of-context synthesis + implementation (place & route)
# for i2c_master_top (loi B, RTL goc commit f3a7fbc), part xc7a35tcpg236-1.
#   cd vivado
#   vivado -mode batch -source run_vivado_ooc_route.tcl -log vivado_build.log -nojournal
# Step 1 = syn/run_syn.tcl of the repo (unchanged): synth_design OOC + XDC
#          (PCLK period 10.000 ns).
# Step 2 = opt_design, place_design, phys_opt_design, route_design.
# All reports go to syn/reports/.
# ============================================================================

# --- 1. Tong hop (script goc cua repo) --------------------------------------
source syn/run_syn.tcl

report_utilization -hierarchical -file syn/reports/synth_utilization_hier.rpt
report_power                     -file syn/reports/synth_power.rpt
report_timing -max_paths 10 -sort_by slack -file syn/reports/synth_timing_top10.rpt

# --- 2. Thuc thi (implementation) -------------------------------------------
opt_design
place_design
phys_opt_design
route_design

report_utilization                         -file syn/reports/route_utilization.rpt
report_utilization -hierarchical           -file syn/reports/route_utilization_hier.rpt
report_timing_summary -max_paths 10        -file syn/reports/route_timing_summary.rpt
report_timing -max_paths 10 -sort_by slack -file syn/reports/route_timing_top10.rpt
report_drc                                 -file syn/reports/route_drc.rpt
report_methodology                         -file syn/reports/route_methodology.rpt
report_power                               -file syn/reports/route_power.rpt
report_route_status                        -file syn/reports/route_status.rpt

# --- 3. Ket qua tom tat -------------------------------------------------------
set period 10.000
set wns [get_property SLACK [lindex [get_timing_paths -max_paths 1 -nworst 1 -setup] 0]]
set whs [get_property SLACK [lindex [get_timing_paths -max_paths 1 -nworst 1 -hold] 0]]
set fmax [format "%.1f" [expr {1000.0 / ($period - $wns)}]]
set lut [llength [get_cells -hierarchical -filter {PRIMITIVE_GROUP == LUT}]]
set ff  [llength [get_cells -hierarchical -filter {PRIMITIVE_GROUP == FLOP_LATCH}]]
puts "KQ_VIVADO WNS=$wns WHS=$whs FMAX_UOC_LUONG_MHZ=$fmax LUT=$lut FF=$ff (chu ky PCLK $period ns)"
