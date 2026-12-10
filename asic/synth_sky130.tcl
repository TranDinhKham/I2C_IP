# ==============================================================================
# synth_sky130.tcl - Tong hop i2c_master len thu vien cell chuan SkyWater Sky130 HD
#
# Chay: yosys -c asic/synth_sky130.tcl   (asic/run_frontend.py dat bien moi truong)
#   LIB      : file .lib corner tt (sky130_fd_sc_hd__tt_025C_1v80.lib)
#   RTL      : rtl/i2c_master.v
#   OUT_DIR  : thu muc ghi netlist va bao cao
#
# Synthesis = translate + optimize + map (slide "Tong hop mach"):
#   1. translate : read_verilog, hierarchy, proc  -> mach logic tong quat
#   2. optimize  : synth (opt, share, ...)         -> toi uu logic
#   3. map       : dfflibmap (FF) + abc (to hop)   -> cell that cua Sky130
# ==============================================================================
yosys -import

set lib $::env(LIB)
set rtl $::env(RTL)
set out $::env(OUT_DIR)

# Cell khong dung: cell low-power dac biet (lpflow), probe, cell tao tu dien
# (decap/fill/tap), bo dem do tre (dlygate, dlymetal) chi danh cho back-end,
# va cell clock (clkbuf, clkinv) danh cho cay clock (CTS) o back-end.
set dont_use {*lpflow* *probe* *decap* *fill* *tap* *dlygate* *dlymetal* *clkdlybuf* *clkbuf* *clkinv*}
set du_args {}
foreach c $dont_use { lappend du_args -dont_use $c }

# ---- 1. Translate ----
read_liberty -lib $lib
read_verilog -defer $rtl
hierarchy -check -top i2c_master
yosys proc
# Kiem tra: RTL khong duoc sinh latch
tee -o $out/latch_check.txt select -assert-none t:\$dlatch t:\$adlatch t:\$dlatchsr
# -nofsm: giu nguyen ma hoa trang thai cua RTL (state 4 bit nhi phan) de buoc
# kiem tra tuong duong doi chieu duoc tung flip-flop voi RTL.

# ---- 2. Optimize (logic tong quat, chua phu thuoc cong nghe) ----
synth -top i2c_master -flatten -nofsm
tee -o $out/generic_stat.txt stat

# ---- 3. Map len thu vien Sky130 ----
dfflibmap -liberty $lib {*}$du_args
opt
# Muc tieu tre 10000 ps (chu ky clk 10 ns); file constr: cell lai ngo vao, tai ngo ra
abc -liberty $lib -D 10000 -constr $out/abc.constr {*}$du_args
opt_clean -purge

# Hang so 0/1 -> cell tie (conb); khong de assign trong netlist
setundef -zero
hilomap -singleton -hicell sky130_fd_sc_hd__conb_1 HI -locell sky130_fd_sc_hd__conb_1 LO
splitnets
opt_clean -purge
insbuf -buf sky130_fd_sc_hd__buf_2 A X

# ---- Kiem tra va bao cao ----
tee -o $out/check.txt check -assert -mapped
tee -o $out/area.rpt stat -liberty $lib
write_verilog -noattr -noexpr -nohex -nodec $out/i2c_master_sky130.v
