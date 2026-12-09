# ==============================================================================
# build.tcl - Tong hop va trien khai tren Vivado (non-project mode)
# Cach chay (mo "Vivado Tcl Shell" hoac cmd co Vivado trong PATH):
#     cd <thu_muc_goc_goi_nop>
#     vivado -mode batch -source 04_synth/scripts/build.tcl
# Ket qua nam trong 04_synth/build/ (bao cao .rpt va file bitstream .bit)
#
# LUU Y: Vivado tren Windows hay loi voi duong dan co dau tieng Viet / dau cach.
#        Nen copy thu muc goc goi nop ra vi tri nhu D:\i2c_master roi chay.
#
# Top che do thanh ghi (basys3_top_reg.v + basys3_reg.xdc), ket qua o 04_synth/build_reg/:
#     vivado -mode batch -source 04_synth/scripts/build.tcl -tclargs reg
# ==============================================================================

set part   xc7a35tcpg236-1          ;# Artix-7 tren Basys 3
set root   [file normalize [file join [file dirname [info script]] .. ..]]
if {[llength $argv] > 0 && [lindex $argv 0] eq "reg"} {
    set top    basys3_top_reg
    set outdir [file join $root 04_synth build_reg]
} else {
    set top    basys3_top
    set outdir [file join $root 04_synth build]
}
file mkdir $outdir

# ------------------------------------------------------------------------------
# PHAN 1: Tong hop rieng loi IP (out-of-context) de danh gia tai nguyen va Fmax
#         cua IP, khong tinh logic cua board (nut nhan, LED, ...)
# ------------------------------------------------------------------------------
puts "===== PHAN 1: tong hop rieng loi IP i2c_master ====="
read_verilog [file join $root 01_rtl i2c_master.v]
synth_design -top i2c_master -part $part -mode out_of_context
create_clock -name clk -period 10.000 [get_ports clk]
set_clock_uncertainty -setup 0.200 [get_clocks clk]   ;# cung du tru voi basys3.xdc
set_clock_uncertainty -hold  0.050 [get_clocks clk]
report_utilization    -file [file join $outdir ip_utilization.rpt]
report_timing_summary -max_paths 20 -file [file join $outdir ip_timing.rpt]

# Tinh Fmax uoc luong tu WNS: Fmax = 1 / (T - WNS)
set wns  [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
set fmax [expr {1000.0 / (10.0 - $wns)}]
set fp [open [file join $outdir ip_fmax.txt] w]
puts $fp [format "WNS = %.3f ns  ->  Fmax uoc luong = %.1f MHz (sau tong hop)" $wns $fmax]
close $fp
puts [format "IP: WNS = %.3f ns, Fmax ~ %.1f MHz" $wns $fmax]
close_design

# ------------------------------------------------------------------------------
# PHAN 2: Trien khai day du top-level Basys 3 den bitstream
# ------------------------------------------------------------------------------
puts "===== PHAN 2: trien khai $top ====="
read_verilog [list \
    [file join $root 01_rtl i2c_master.v] \
    [file join $root 04_synth src debounce.v]   \
    [file join $root 04_synth src $top.v] ]
read_xdc [file join $root 04_synth src basys3.xdc]
if {$top eq "basys3_top_reg"} {
    read_xdc [file join $root 04_synth src basys3_reg.xdc]
}

synth_design -top $top -part $part
report_utilization    -file [file join $outdir post_synth_utilization.rpt]
report_timing_summary -file [file join $outdir post_synth_timing.rpt]

opt_design
place_design
phys_opt_design
route_design

report_utilization -hierarchical -file [file join $outdir post_route_util_hier.rpt]
report_utilization               -file [file join $outdir post_route_utilization.rpt]
report_timing_summary -max_paths 20 -file [file join $outdir post_route_timing.rpt]
report_power                     -file [file join $outdir post_route_power.rpt]
report_drc                       -file [file join $outdir post_route_drc.rpt]
report_io                        -file [file join $outdir post_route_io.rpt]
report_clock_interaction         -file [file join $outdir post_route_clock_interaction.rpt]
report_methodology               -file [file join $outdir post_route_methodology.rpt]

# Netlist sau route + file SDF de mo phong co timing (post-implementation sim)
write_verilog -force -mode timesim -sdf_anno true [file join $outdir ${top}_timesim.v]
write_sdf     -force [file join $outdir ${top}_timesim.sdf]

write_bitstream -force [file join $outdir $top.bit]
puts "===== XONG. Xem bao cao trong $outdir ====="
