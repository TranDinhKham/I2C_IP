# ==============================================================================
# sta.tcl - Phan tich thoi gian tinh (STA) truoc layout cho netlist Sky130
#           cua i2c_master, bang OpenSTA, 3 corner PVT.
#
# Chay: sta -no_init -exit asic/sta.tcl   (asic/run_frontend.py dat bien moi truong)
#   LIB_SS, LIB_TT, LIB_FF : thu vien 3 corner
#   NETLIST                : netlist mac cong (co hoac khong co scan)
#   SDC                    : asic/i2c_master.sdc
#   MODE                   : func  -> netlist chuc nang
#                            scan  -> netlist co scan, kiem tra ca 2 che do
#   VCD, VCD_SCOPE         : (tuy chon) VCD mo phong mac cong de tinh cong suat
#
# Corner / scene (slide "Phan tich thoi gian tinh": WORST / TYPICAL / BEST):
#   ss_100C_1v60 : transistor cham, nong, ap thap -> kiem tra SETUP (max delay)
#   tt_025C_1v80 : dien hinh                      -> bao cao tham khao, cong suat
#   ff_n40C_1v95 : transistor nhanh, lanh, ap cao -> kiem tra HOLD (min delay)
# Truoc layout chua co day noi that: dung wire load model "Small" cua thu vien
# de uoc luong tu dien day theo fanout; clock ly tuong (chua co cay clock).
# ==============================================================================

set mode [expr {[info exists ::env(MODE)] ? $::env(MODE) : "func"}]

# OpenSTA ban moi goi moi corner la mot "scene" (= mode SDC + thu vien + RC)
read_liberty $::env(LIB_SS)
read_liberty $::env(LIB_TT)
read_liberty $::env(LIB_FF)
read_verilog $::env(NETLIST)
link_design i2c_master

set_wire_load_mode top
set_wire_load_model -name Small
read_sdc $::env(SDC)
define_scene ss -liberty $::env(LIB_SS)
define_scene tt -liberty $::env(LIB_TT)
define_scene ff -liberty $::env(LIB_FF)

if {$mode == "scan"} {
    # Cong scan: scan_en/scan_in den tu bo dieu khien test, dong bo voi clk
    set_input_delay  3.0 -clock clk [get_ports {scan_en scan_in}]
    set_driving_cell -lib_cell sky130_fd_sc_hd__buf_2 -pin X [get_ports {scan_en scan_in}]
}

proc section {title} {
    puts ""
    puts "=============================================================================="
    puts " $title"
    puts "=============================================================================="
}

# Slack xau nhat (ns) cua mot corner: lay tu cac duong ton nhat moi nhom duong.
# Slack noi bo cua OpenSTA tinh bang giay (SI) -> nhan 1e9 ra ns.
proc worst_slack_ns {corner mm} {
    set worst 1e30
    foreach pe [find_timing_paths -path_delay $mm -scenes $corner] {
        set s [$pe slack]
        if {$s < $worst} { set worst $s }
    }
    return [expr {$worst * 1e9}]
}

proc summary {label} {
    foreach c {ss tt ff} {
        puts [format "SUMMARY %s corner=%s setup_wns=%8.3f ns  hold_wns=%8.3f ns" \
                  $label $c [worst_slack_ns $c max] [worst_slack_ns $c min]]
    }
}

proc report_mode {label} {
    section "$label: SETUP (max delay) - corner ss (cham nhat)"
    report_checks -path_delay max -scenes ss -group_path_count 3 \
        -fields {slew cap input_pins fanout} -digits 3
    section "$label: HOLD (min delay) - corner ff (nhanh nhat)"
    report_checks -path_delay min -scenes ff -group_path_count 3 \
        -fields {slew cap input_pins fanout} -digits 3
    section "$label: SETUP - corner tt"
    report_checks -path_delay max -scenes tt -digits 3
    section "$label: tong ket slack (moi corner gop lai)"
    report_tns -digits 3
    report_wns -digits 3
    report_worst_slack -max -digits 3
    report_worst_slack -min -digits 3
    section "$label: kiem tra design rule (slew / cap / fanout) va timing dac biet"
    report_check_types -max_slew -max_capacitance -max_fanout -violators -scenes ss
    report_check_types -recovery -removal -violators -digits 3
    summary $label
}

if {$mode == "scan"} {
    # Cung kiem tra setup/hold cua D va SCD trong .lib Sky130 khong co dieu
    # kien "when" theo SCE, nen set_case_analysis tren scan_en KHONG tat
    # duoc chung (da thay: o scan_en=0 duong hold te nhat van vao chan SCD;
    # set_disable_timing cung khong tat duoc cung kiem tra). Vi vay moi che
    # do dat false path toi chan du lieu ma FF khong lay mau o che do do.
    set scan_ffs [get_cells -filter "ref_name =~ sky130_fd_sc_hd__sdf*"]
    set scd_pins [get_pins -of_objects $scan_ffs -filter "name == SCD"]
    set d_pins   [get_pins -of_objects $scan_ffs -filter "name == D"]

    # Che do chuc nang: scan_en = 0, FF lay mau D
    set_case_analysis 0 [get_ports scan_en]
    set_false_path -to $scd_pins
    report_mode "SCAN-NETLIST/FUNC"
    unset_path_exceptions -to $scd_pins
    unset_case_analysis [get_ports scan_en]

    # Che do dich scan: scan_en = 1, FF lay mau SCD. Duong Q -> SCD giua
    # 2 FF canh nhau (rat ngan) la noi de vi pham HOLD nhat.
    set_case_analysis 1 [get_ports scan_en]
    set_false_path -to $d_pins
    report_mode "SCAN-NETLIST/SHIFT"
} else {
    report_mode "FUNC"

    section "Fmax uoc luong (corner ss, chi duong thanh ghi -> thanh ghi)"
    # Duong reg->reg cham nhat: slack setup = T - uncertainty - tre duong
    set p [lindex [find_timing_paths -path_delay max -scenes ss -from [all_registers -clock_pins] -to [all_registers -data_pins]] 0]
    if {$p != ""} {
        set slack [expr {[$p slack] * 1e9}]
        set period 10.0
        set unc 0.25
        set used [expr {$period - $slack}]
        puts [format "REG2REG_SS worst_slack=%.3f ns -> tre can thiet ~%.3f ns -> Fmax ~%.1f MHz" \
                  $slack $used [expr {1000.0 / $used}]]
    }

    section "Cong suat - corner tt"
    if {[info exists ::env(VCD)] && $::env(VCD) != ""} {
        puts "Hoat dong chuyen mach lay tu VCD mo phong mac cong: $::env(VCD)"
        read_vcd -scope $::env(VCD_SCOPE) $::env(VCD)
        report_activity_annotation
    } else {
        puts "Khong co VCD: dung hoat dong mac dinh (vectorless)"
    }
    report_power -scene tt -digits 6
}
