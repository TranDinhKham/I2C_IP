# ==============================================================================
# i2c_master.sdc - Rang buoc thoi gian ASIC cho loi i2c_master (sky130_fd_sc_hd)
#   Dung cho STA truoc layout (OpenSTA, Ngay 6) va lam tham chieu cho tong hop.
#   Gia tri driver/load trung voi 06_asic/syn/abc.constr dung trong Yosys/ABC.
#
# Gia dinh he thong (ghi trong 00_doc/spec.md):
#   - clk 100 MHz tu bo tao clock cua SoC; truoc CTS -> clock ly tuong,
#     uncertainty gom jitter + skew du kien.
#   - Cong phia he thong (start, rw, ..., rdata, done...) dong bo voi clk,
#     logic ben ngoai duoc 30 % chu ky moi phia.
#   - rst_n: assert bat dong bo, NHA dong bo nho bo dong bo reset o cap tren
#     (khong nam trong loi) -> kiem recovery/removal nhu tin hieu dong bo.
#   - scl_i / sda_i: tu chan I2C, KHONG dong bo voi clk; di thang vao bo dong
#     bo 2 FF (scl_sync/sda_sync) -> false path toi FF dau tien.
#   - scl_oe / sda_oe: lai pad open-drain; thong so bus tinh bang micro giay
#     (UM10204) va da do bang monitor M1 trong mo phong -> khong rang buoc
#     theo chu ky clk.
# ==============================================================================

# ---- Clock ----
set CLK_PERIOD 10.0
create_clock -name clk -period $CLK_PERIOD [get_ports clk]
set_clock_uncertainty -setup 0.25 [get_clocks clk]
set_clock_uncertainty -hold  0.10 [get_clocks clk]
set_clock_transition 0.15 [get_clocks clk]

# ---- Cong phia he thong: dong bo voi clk ----
set IO_BUDGET [expr {0.3 * $CLK_PERIOD}]
set SYS_IN  [get_ports {start rw use_reg slave_addr[*] reg_addr[*] nbytes[*] wdata[*]}]
set SYS_OUT [get_ports {wdata_taken rdata[*] rdata_valid busy done ack_err}]
set_input_delay  -clock clk -max $IO_BUDGET $SYS_IN
set_input_delay  -clock clk -min 0.0        $SYS_IN
set_output_delay -clock clk -max $IO_BUDGET $SYS_OUT
set_output_delay -clock clk -min 0.0        $SYS_OUT

# ---- Reset: nha dong bo (bo dong bo reset nam o cap tren) ----
set_input_delay -clock clk -max $IO_BUDGET [get_ports rst_n]
set_input_delay -clock clk -min 0.0        [get_ports rst_n]
# rst_n den tu Q cua FF cuoi bo dong bo reset (cung clk). Hang so -min 0 o tren
# coi nhu reset nha DUNG canh clk - qua bi quan va khong dung cho moi corner.
# Cong cu cong nghiep dung SDC rieng tung corner; sta.py doc chi thi duoi day va
# tinh thoi diem toi cua rst_n = clk->Q cua FF nay theo bang cua CHINH corner
# dang phan tich (min cho removal, max cho recovery). OpenSTA bo qua dong nay.
# STA_DRIVEN_BY_FF rst_n sky130_fd_sc_hd__dfrtp_1

# ---- Chan I2C: bat dong bo / thong so tinh bang micro giay ----
set_false_path -from [get_ports {scl_i sda_i}]
set_false_path -to   [get_ports {scl_oe sda_oe}]

# ---- Moi truong dien ----
set_driving_cell -lib_cell sky130_fd_sc_hd__buf_2 -pin X [all_inputs -no_clocks]
set_load 0.0175 [all_outputs]
set_max_transition 1.5 [current_design]
set_max_fanout 16 [current_design]

# ---- Cong DFT (chi co trong netlist scan 06_asic/dft: i2c_master_scan) ----
# scan_en / scan_in: dong bo voi clk tu bo dieu khien test (ATE/TAP), cung ngan
# sach I/O 30 %; scan_out: ra bo dieu khien test. test_mode: tin hieu TINH trong
# suot phien test (khong doi theo clk) -> false path.
# Netlist chuc nang khong co cac cong nay -> cac lenh duoi khong co tac dung.
set_input_delay  -clock clk -max $IO_BUDGET [get_ports {scan_en scan_in}]
set_input_delay  -clock clk -min 0.0        [get_ports {scan_en scan_in}]
set_output_delay -clock clk -max $IO_BUDGET [get_ports scan_out]
set_output_delay -clock clk -min 0.0        [get_ports scan_out]
set_false_path -from [get_ports test_mode]
