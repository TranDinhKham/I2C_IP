# ============================================================================
# Vivado out-of-context synthesis of i2c_master_top for xc7a35tcpg236-1.
#   vivado -mode batch -source syn/run_syn.tcl      (from the i2c_master dir)
# Reports: syn/reports/vivado_utilization.rpt, vivado_timing.rpt
# NOTE: NOT RUN in this project - Vivado is not installed on the development
# machine (see README / 05_results.md). Yosys is used instead (syn/run_syn.sh).
# ============================================================================
set part xc7a35tcpg236-1
file mkdir syn/reports syn/out

read_verilog -sv {
    rtl/i2c_pkg.sv
    rtl/i2c_sync_filter.sv
    rtl/i2c_bit_ctrl.sv
    rtl/i2c_byte_ctrl.sv
    rtl/i2c_regs_apb.sv
    rtl/i2c_master_top.sv
}
read_xdc syn/i2c_master.xdc

synth_design -top i2c_master_top -part $part -mode out_of_context
report_utilization    -file syn/reports/vivado_utilization.rpt
report_timing_summary -file syn/reports/vivado_timing.rpt
report_drc            -file syn/reports/vivado_drc.rpt
write_verilog -force -mode funcsim syn/out/i2c_master_top_vivado_funcsim.v
puts "Vivado synthesis done"
