# Bao cao review tu dong

Thu muc ket qua: `ngay6`  
Log doi chieu (ban nop): `C:\Users\ADMIN\Downloads\TKVMS_LoiIP\23200086_NgoVietHoang-23200044_TranDinhKham\23200086_NgoVietHoang-23200044_TranDinhKham\02_verif\sim_result`

SHA256 `01_rtl/i2c_master.v`: `6f4e60f0eb8322a83420d4b39dd43c0eee3370e51b7db93d3ed80c1acf2e5d16`  
SHA256 `01_rtl_goc/i2c_master.v`: `f7b87e1f2a0895a5e3f800bac042dbb6dd7804eefcb7e49b5656235f5a25ce74`

## Ket luan: **DAT** - 49/49 muc

| Ma | Noi dung kiem | Ket qua | Chi tiet |
|---|---|---|---|
| R1 | Cong cu co du (yosys, iverilog, vvp, verilator) | DAT | Yosys     : Yosys 0.71+218 (git sha1 6291ebf7e, Release, GNU /usr/bin/x86_64-w64-mingw32-g++ 15.2.1); Icarus    : Icarus Verilog version 14.0 (devel) (s20260301-1436-gec8436c17-dirty); Verilator : Verilator 5.055 devel rev v5.054-573-g822dc1e5a (mod); Python    : Python 3.13.17; GCC       : g++.exe (MinGW-W64 x86_64-ucrt-posix-seh, built by Brecht Sanders, r3) 16.2.0 |
| R2a | Lint loi IP KHONG waiver: 0 canh bao | DAT |  |
| R2b | Lint toan bo (IP 4 cau hinh, IP+SVA, 2 top) + Yosys check, khong latch | DAT | 10 muc PASS, 0 muc FAIL |
| R2c | Ma nguon IP khong chua lint_off (waiver nam ngoai RTL) | DAT |  |
| R3a | RTL moi tuong duong RTL goc o 3 cau hinh QDIV (250/2/1) | DAT | 3/3 cau hinh chung minh |
| R3b | Doi chung am: ban cai loi bi phep kiem tuong duong bat | DAT |  |
| R4-goc | Regression tren RTL goc: moi muc deu dat | DAT | 16 PASS / 0 FAIL |
| R4-moi | Regression tren RTL moi: moi muc deu dat | DAT | 16 PASS / 0 FAIL |
| R5-s1 | Seed 1: so phep kiem goc = moi = ban nop | DAT | goc=2067 moi=2067 nop=2067 |
| R6-s1 | Seed 1: 0 vi pham trong 15 SVA (goc va moi) | DAT | goc=0 moi=0 |
| R7a-s1 | Seed 1: monitor thoi gian UM10204 0 loi (5 nhom x 2 RTL) | DAT | nhom loi: khong |
| R7b-s1 | Seed 1: hanh vi trung tung chu ky: $finish goc = moi; (moi - cho report) = ban nop; so mau timing trung | DAT | $finish goc=194919195000 moi=194919195000 (cho report 2 clk -> 194919175000) nop=194919175000 ps |
| R5-s42 | Seed 42: so phep kiem goc = moi = ban nop | DAT | goc=2060 moi=2060 nop=2060 |
| R6-s42 | Seed 42: 0 vi pham trong 15 SVA (goc va moi) | DAT | goc=0 moi=0 |
| R7a-s42 | Seed 42: monitor thoi gian UM10204 0 loi (5 nhom x 2 RTL) | DAT | nhom loi: khong |
| R7b-s42 | Seed 42: hanh vi trung tung chu ky: $finish goc = moi; (moi - cho report) = ban nop; so mau timing trung | DAT | $finish goc=193656675000 moi=193656675000 (cho report 2 clk -> 193656655000) nop=193656655000 ps |
| R5-s2026 | Seed 2026: so phep kiem goc = moi = ban nop | DAT | goc=2054 moi=2054 nop=2054 |
| R6-s2026 | Seed 2026: 0 vi pham trong 15 SVA (goc va moi) | DAT | goc=0 moi=0 |
| R7a-s2026 | Seed 2026: monitor thoi gian UM10204 0 loi (5 nhom x 2 RTL) | DAT | nhom loi: khong |
| R7b-s2026 | Seed 2026: hanh vi trung tung chu ky: $finish goc = moi; (moi - cho report) = ban nop; so mau timing trung | DAT | $finish goc=192574515000 moi=192574515000 (cho report 2 clk -> 192574495000) nop=192574495000 ps |
| R8-probe_param | probe_param: dong ket qua goc = moi = ban nop | DAT | 3 dong; vd: PARAM_PROBE_RESULT QDIV=1 SYS=400000 checks=45 errors=0 transactions=9 sva=0 |
| R8-probe_stretch | probe_stretch: dong ket qua goc = moi = ban nop | DAT | 25 dong; vd: STRETCH_PROBE_PASSED cases=24 checks=240 transactions=24 |
| R8-probe_reset | probe_reset: dong ket qua goc = moi = ban nop | DAT | 1 dong; vd: RESET_PROBE_SUMMARY checks=10 errors=0 sva=0 |
| R8-board | board: dong ket qua goc = moi = ban nop | DAT | 1 dong; vd: BOARD TEST PASSED (10 kiem tra) |
| R8-board_reg | board_reg: dong ket qua goc = moi = ban nop | DAT | 1 dong; vd: BOARD REG TEST PASSED (36 kiem tra) |
| R8-timing_monitor_good | timing_monitor_good: dong ket qua goc = moi = ban nop | DAT | 5 dong; vd: M1_TIMING vd_ack_max_ns=2500.000 limit_max=3450 samples=2 errors=0 |
| R13-s1 | Seed 1: mo hinh chuan 0 sai khac, goc = moi (so giao dich, so phep so sanh) | DAT | giao_dich/huy/so_sanh/sai goc=(147, 1, 7045, 0) moi=(147, 1, 7045, 0) |
| R13-s42 | Seed 42: mo hinh chuan 0 sai khac, goc = moi (so giao dich, so phep so sanh) | DAT | giao_dich/huy/so_sanh/sai goc=(147, 1, 7003, 0) moi=(147, 1, 7003, 0) |
| R13-s2026 | Seed 2026: mo hinh chuan 0 sai khac, goc = moi (so giao dich, so phep so sanh) | DAT | giao_dich/huy/so_sanh/sai goc=(147, 1, 6967, 0) moi=(147, 1, 6967, 0) |
| R14-goc | TB bo sung (reset + stretch o tung trang thai) dat tren RTL goc | DAT | REF=(18, 9, 386, 0) |
| R14-moi | TB bo sung (reset + stretch o tung trang thai) dat tren RTL moi | DAT | REF=(18, 9, 386, 0) |
| R15 | Mutation: RTL goc sach, mo hinh chuan bat MOI mutant | DAT | 8/8 mutant bi bat |
| R16 | Functional coverage 100 % bin, 0 cung chuyen trang thai khong hop le | DAT | 77/77 bin, illegal=0 |
| R17 | Code coverage i2c_master.v dat nguong (line>=95, branch>=90, expr>=90, toggle>=90 %) | DAT | line 100.0%, branch 100.0%, expr 100.0%, toggle 100.0% |
| R18 | Tong hop sky130_fd_sc_hd dat moi muc tieu PPA (dien tich, FF, tre ss, ro ri, netlist sach) | DAT | 4105 um2, 435 cell, 76 FF, duong gang ss 6889.18 ps, ro ri tt 1.71 nW |
| R19 | SDC rang buoc moi cong cua i2c_master (clock, I/O delay, false path co ly do) | DAT | 19 cong, thieu: khong |
| R21 | LEC: RTL tuong duong netlist sky130 (moi diem chung minh) + doi chung am bi bat | DAT | Of those cells 81 are proven and 0 are unproven |
| R22 | GLS netlist sky130: 3 luot dat (TB, mo hinh chuan, M1); seed 1 trung RTL (giao dich, so phep so sanh, so check = RTL - 1 check SVA) | DAT | GLS seed1 REF=(147, 1, 7045, 0) check=2066; RTL REF=(147, 1, 7045, 0) check=2067 |
| R23 | DFT: scan chain 76 FF, LEC scan tat = RTL, ATPG test coverage >= 95 %, moi vector dung tren netlist scan, doi chung am bi bat | DAT | FC 99.28 %, TC 100.00 %, 162 mau, du thua 21 |
| R24 | STA 3 corner (muc tieu tung corner: tt/ff 100 MHz, ss 95 MHz): setup/hold/recovery/removal >= 0, 0 DRV, cong suat dong tt (hoat dong do bang GLS) <= muc tieu; repair dat tren netlist chuc nang va scan | DAT | func/tt@100MHz su +5.239 ho +0.108; func/ss@95MHz su +0.110 ho +0.539; func/ff@100MHz su +5.725 ho +0.053; scan/tt@100MHz su +5.260 ho +0.147; scan/ss@95MHz su +0.023 ho +0.437; scan/ff@100MHz su +5.743 ho +0.100; P dong tt (scan, hoat dong tu GLS) 0.4549 mW <= 0.5 |
| R9-goc | Formal k-induction 15 assertion tren RTL goc | DAT |  |
| R9-moi | Formal k-induction 15 assertion tren RTL moi | DAT |  |
| R10-ip | Yosys synth_xilinx ip: LUT/FF goc = moi, FF = bao cao (76) | DAT | goc=139 LUT/76 FF, moi=139 LUT/76 FF |
| R10-top | Yosys synth_xilinx top: LUT/FF goc = moi, FF = bao cao (85) | DAT | goc=121 LUT/85 FF, moi=121 LUT/85 FF |
| R10-top_reg | Yosys synth_xilinx top_reg: LUT/FF goc = moi, FF = bao cao (231) | DAT | goc=260 LUT/231 FF, moi=260 LUT/231 FF |
| R20 | Tai nguyen FPGA (Yosys synth_xilinx) trong muc tieu: LUT <= 150, FF <= 100 | DAT | 139 LUT / 76 FF (Vivado ban nop: 89 / 76) |
| R11 | Thay doi RTL nho (<= 10 dong) va chi o bo chia tan | DAT | 5 dong +/- |
| R12a | RTL goc trong 01_rtl_goc trung SHA256 voi ban nop (f7b87e1f...) | DAT |  |
| R12b | File SVA khong bi sua (trung SHA ban nop 1a6c4595...) | DAT |  |

## Thay doi RTL (diff)

```diff
--- 01_rtl_goc/i2c_master.v
+++ 01_rtl/i2c_master.v
@@ -72,0 +73,3 @@
+    // Gia tri cuoi cua bo dem, cung do rong voi div_cnt (tranh so sanh 32 bit)
+    localparam integer         QDIV_M1   = QDIV - 1;
+    localparam [DIV_W-1:0]     QDIV_LAST = QDIV_M1[DIV_W-1:0];
@@ -129 +132 @@
-    wire qtick   = (div_cnt == QDIV - 1) && !stretch;
+    wire qtick   = (div_cnt == QDIV_LAST) && !stretch;
```
