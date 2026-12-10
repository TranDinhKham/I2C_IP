# ==============================================================================
# i2c_master.sdc - Rang buoc thoi gian cho loi i2c_master (luong ASIC front-end)
#
# Dung cho: STA truoc layout bang OpenSTA (asic/sta.tcl), thu vien Sky130 HD.
# Don vi: thoi gian ns, dien dung pF (theo thu vien sky130_fd_sc_hd).
#
# Gia thiet ve moi truong (lop IP nam trong mot SoC):
#   - clk 100 MHz tu bo tao clock cua SoC, chua co cay clock (truoc CTS) nen
#     dung clock ly tuong + uncertainty de du phong skew/jitter sau nay.
#   - Cac cong giao tiep he thong (start, rw, slave_addr, ... , wdata va cac
#     ngo ra wdata_taken, rdata, busy, done, ack_err) noi voi logic dong bo cung
#     clk trong SoC: chi duoc dung 30 % chu ky o phia ngoai IP.
#   - scl_i, sda_i den tu pad I2C, bat dong bo voi clk, va da qua bo dong bo
#     2 flip-flop trong RTL -> khong rang buoc (false path) toi FF dong bo dau.
#   - rst_n: reset bat dong bo nhung NHA dong bo (SoC co bo dong bo reset) ->
#     co input delay de STA kiem tra recovery/removal cua cac FF.
#   - scl_oe, sda_oe di ra pad: rang buoc nhu ngo ra dong bo.
# ==============================================================================

set CLK_PERIOD 10.0
set IO_PCT     0.30

# ---- Clock ----
create_clock -name clk -period $CLK_PERIOD [get_ports clk]
# Uncertainty truoc CTS (chua co cay clock that):
#   setup: 0.25 ns = du phong skew + jitter (jitter lam ngan chu ky -> anh huong setup)
#   hold : 0.10 ns = chi du phong skew. Hold so sanh tren CUNG mot canh clock nen
#          jitter chu ky khong anh huong. Voi 0.25 ns cho ca hold, duong Q->D truc
#          tiep cua bo dong bo 2 FF (scl_sync[0] -> scl_in) am -0.003 ns o corner ff;
#          hold that duoc kiem tra lai va sua (chen buffer) sau CTS o back-end.
set_clock_uncertainty -setup 0.25 [get_clocks clk]
set_clock_uncertainty -hold  0.10 [get_clocks clk]
set_clock_transition  0.15 [get_clocks clk]   ;# slew clock ly tuong truoc CTS

# ---- Ngo vao dong bo voi clk ----
set sys_inputs [get_ports {start rw slave_addr[*] use_reg reg_addr[*] nbytes[*] wdata[*] rst_n}]
set_input_delay  [expr $CLK_PERIOD * $IO_PCT] -clock clk $sys_inputs
set_input_delay  [expr $CLK_PERIOD * $IO_PCT] -clock clk [get_ports {scl_i sda_i}]

# ---- Ngo ra ----
set_output_delay [expr $CLK_PERIOD * $IO_PCT] -clock clk [all_outputs]

# ---- Moi truong dien ----
# Ngo vao duoc lai boi 1 buffer co vua; ngo ra tai 4 cong vao co vua (~0.01 pF)
set_driving_cell -lib_cell sky130_fd_sc_hd__buf_2 -pin X [all_inputs]
set_load 0.01 [all_outputs]

# ---- Duong khong can kiem tra ----
# SCL/SDA bat dong bo, vao thang bo dong bo 2 FF (scl_sync, sda_sync)
set_false_path -from [get_ports {scl_i sda_i}]

# ---- Gioi han thiet ke (design rule) ----
set_max_transition 1.5 [current_design]
set_max_fanout     16  [current_design]
