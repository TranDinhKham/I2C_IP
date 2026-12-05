# 05 — Kết quả kiểm chứng và tổng hợp

Mọi con số trong tài liệu này lấy từ log thực tế của lần chạy chốt ngày 04/12/2026 trên RTL cuối cùng (spec v1.2):
`sim/out/final_*.txt`, `sim/out/<sim>/<test>.log`, `sim/out/coverage_report.txt`, `syn/reports/*`. Những gì chưa chạy được
ghi rõ **CHƯA CHẠY** kèm lý do. Phần Vivado được nhóm chạy bổ sung ngày 05/12/2026 trên máy Ngô Việt Hoàng (mục 8.1).

---

## 1. Tóm tắt theo tiêu chí hoàn thành

| Tiêu chí | Kết quả | Trạng thái |
|---|---|---|
| 100% test case PASS, không vi phạm assertion | T01–T19: **19/19 PASS** trên Verilator, **19/19** trên Icarus, **19/19** trên netlist; 0 lỗi assertion, 0 lỗi định thời/khung của monitor, 0 lỗi APB | Đạt |
| Functional coverage 100% | **110/110 bin (100%)** — 7 covergroup | Đạt |
| Code coverage ≥ 90% | line **94,3%**, toggle **98,5%**, expression **96,3%** trên `rtl/` (Verilator) | Đạt (các điểm chưa phủ được giải thích ở mục 6.3) |
| Thông số định thời trong giới hạn UM10204 (100 kHz và 400 kHz) | Mọi thông số đạt, có bảng so sánh ở mục 7 | Đạt |
| Chạy lại testbench trên netlist post-synthesis vẫn PASS | **19/19 PASS** (Yosys `synth_xilinx` + Icarus, zero-delay) | Đạt (netlist Yosys, không phải Vivado) |
| Lint sạch | Verilator `-Wall`: **0 cảnh báo** | Đạt |
| Báo cáo tài nguyên | 133 FF, 313 LUT, 0 latch (Yosys); Vivado 2023.2 (OOC, xc7a35tcpg236-1, PCLK 100 MHz) sau route: **261 LUT / 135 FF**, WNS **+3,430 ns**, WHS +0,144 ns, Fmax ước lượng ≈ 152 MHz | Đạt |

---

## 2. Công cụ đã dùng

| Công cụ | Phiên bản | Ghi chú |
|---|---|---|
| Verilator | 5.055 devel (OSS CAD Suite 2026-12-02) | lint, mô phỏng RTL chính, SVA, covergroup, code coverage |
| Icarus Verilog | 14.0 devel (OSS CAD Suite) | unit test, mô phỏng RTL thứ hai, mô phỏng netlist |
| Yosys | 0.71+185 | tổng hợp `synth_xilinx -family xc7` |
| g++ / make | MSYS2 ucrt64 g++ 14.1, make 4.4 | biên dịch mô phỏng Verilator |
| Vivado | 2023.2 | Tổng hợp + place & route OOC bằng `syn/run_syn.tcl` (chạy bổ sung ngày 05/12/2026, mục 8.1) |
| XSim, Questa | — | **CHƯA CHẠY** |

---

## 3. Lint
`sim/run_lint.sh` — Verilator 5.055 `--lint-only -Wall` với 6 top: `i2c_master_top`, `i2c_master_pad_wrapper`,
`i2c_sync_filter`, `i2c_bit_ctrl`, `i2c_byte_ctrl`, `i2c_regs_apb`. Kết quả: **0 cảnh báo, 0 lỗi** (`sim/out/lint.log`).
Không có cảnh báo nào bị tắt bằng pragma; `PADDR[1:0]` và các tín hiệu quan sát dành cho assertion/coverage được nối vào tín hiệu
`unused_*` (quy ước của Verilator).

---

## 4. Unit test và hồi quy lỗi (Icarus 14.0)

| Unit test | Số check | Kết quả |
|---|---|---|
| `tb_i2c_sync_filter` | 43 | PASS |
| `tb_i2c_bit_ctrl` | 148 | PASS |
| `tb_i2c_byte_ctrl` | 40 | PASS |
| `tb_i2c_regs_apb` | 199 | PASS |
| `tb_i2c_master_top` | 25 | PASS |

Hồi quy các kịch bản tái hiện lỗi của review RTL (`sim/run_review_regress.sh`, `tb/unit/review/`):

| Kịch bản | Lỗi | Quét | Kết quả |
|---|---|---|---|
| `tb_race_orphan` | B08 | 13 offset | PASS (0 vi phạm) |
| `tb_race_go` | B08 | 10 offset | PASS (0 vi phạm) |
| `tb_orphan` | B08 | 12 offset | PASS (0 vi phạm P1/P2) |
| `tb_en_inflight` | B09 | 15 offset | PASS |
| `tb_en_inflight_al` | B09 | 11 offset | PASS |
| `tb_missed_start` (PRER = 9) | B10 | 41 offset | PASS (41/41 AL ngay) |
| `tb_missed_start_fm` (PRER = 49) | B10 | 41 offset | PASS (41/41) |
| `tb_busy_enfall` | B11 | 16 offset | PASS (16/16) |

---

## 5. Hồi quy hệ thống T01–T19

Số check của scoreboard và số byte trên bus được so sánh với mô hình tham chiếu. Ba luồng cho **cùng số liệu** (T15 dùng
cùng chuỗi ngẫu nhiên, trạng thái PRNG cuối `65e8f6ed` trên cả ba).

| Test | Verilator (RTL) | Icarus (RTL) | Icarus (netlist) | Check | Byte bus |
|---|---|---|---|---|---|
| T01 reset_check | PASS | PASS | PASS | 20 | 0 |
| T02 reg_rw | PASS | PASS | PASS | 61 | 0 |
| T03 write_1byte | PASS | PASS | PASS | 17 | 3 |
| T04 write_multi | PASS | PASS | PASS | 538 | 132 |
| T05 read_1byte | PASS | PASS | PASS | 45 | 9 |
| T06 read_multi | PASS | PASS | PASS | 368 | 74 |
| T07 repeated_start | PASS | PASS | PASS | 90 | 19 |
| T08 addr_nack | PASS | PASS | PASS | 45 | 6 |
| T09 data_nack | PASS | PASS | PASS | 48 | 9 |
| T10 clock_stretch | PASS | PASS | PASS | 262 | 52 |
| T11 speed_100k_400k | PASS | PASS | PASS | 242 | 48 |
| T12 arbitration_lost | PASS | PASS | PASS | 99 | 17 |
| T13 reset_mid_transfer | PASS | PASS | PASS | 132 | 26 |
| T14 interrupt | PASS | PASS | PASS | 71 | 14 |
| T15 random_regression (N = 200, seed 1) | PASS | PASS | PASS | 12147 | 2710 |
| T16 en_abort | PASS | PASS | PASS | 148 (netlist: 147) | 22 |
| T17 illegal_cmd | PASS | PASS | PASS | 118 | 6 |
| T18 glitch_filter | PASS | PASS | PASS | 95 | 0 (monitor tắt khi bơm glitch) |
| T19 bus_busy_external | PASS | PASS | PASS | 62 | 15 |
| **Tổng** | **19/19** | **19/19** | **19/19** | | |

Ghi chú:
- T16 trên netlist có ít hơn 1 check: kiểm tra "abort xảy ra trong byte READ" dùng tín hiệu nội `byte_state`, không có trong netlist (hủy theo thời gian thay vì theo trạng thái).
- Trên Verilator, các SVA (AS01–AS08, AS10, AS12) chạy suốt mọi test; checker mức chân (AS02, AS06, AS09, AS11) chạy trên cả ba luồng. Không có vi phạm nào.
- T15 trộn 98 lần ghi (8 có NACK dữ liệu), 64 lần đọc ngẫu nhiên có Sr, 21 lần đọc địa chỉ hiện tại, 17 lần địa chỉ vắng mặt, 57 giao dịch có clock stretching, cả hai tốc độ.

---

## 6. Coverage (Verilator, gộp 19 test — `sim/out/coverage_report.txt`)

### 6.1 Functional coverage

| Covergroup | Bin đạt | % |
|---|---|---|
| `cg_bit_fsm` (16 trạng thái + 30 chuyển, gồm 15 chuyển "về IDLE" do hủy/AL) | 46/46 | 100 |
| `cg_byte_fsm` (6 trạng thái + 13 chuyển) | 19/19 | 100 |
| `cg_cmd` (7 tổ hợp lệnh hợp lệ + ACK/NACK khi đọc) | 9/9 | 100 |
| `cg_byte` (RxACK = ACK / NACK) | 2/2 | 100 |
| `cg_master_ack` (master ACK / NACK khi đọc) | 2/2 | 100 |
| `cg_txn` (độ dài 1 / 2 / 3–15 / ≥ 16; có/không Sr; có/không stretching; 100k/400k; ghi/đọc; 3 cross với tốc độ) | 28/28 | 100 |
| `cg_al` (A1 bit dữ liệu, A1 bit NACK, A4, A6) | 4/4 | 100 |
| **Tổng** | **110/110** | **100** |

Không có bin nào bị loại khỏi tính toán ngoài các nhánh phòng thủ không đến được đã nêu trong kế hoạch kiểm chứng (mục 6.1).

### 6.2 Code coverage

| File | Line/block | Toggle | Expression |
|---|---|---|---|
| `i2c_bit_ctrl.sv` | 82/87 (94,3%) | 317/326 (97,2%) | 69/75 (92,0%) |
| `i2c_byte_ctrl.sv` | 37/42 (88,1%) | 184/184 (100%) | 5/5 (100%) |
| `i2c_master_top.sv` | — | 191/194 (98,5%) | — |
| `i2c_regs_apb.sv` | 35/35 (100%) | 257/260 (98,8%) | 78/78 (100%) |
| `i2c_sync_filter.sv` | 10/10 (100%) | 54/54 (100%) | 4/4 (100%) |
| **Tổng** | **164/174 (94,3%)** | **1003/1018 (98,5%)** | **156/162 (96,3%)** |

Verilator không có FSM coverage riêng; coverage trạng thái và chuyển trạng thái FSM lấy từ covergroup (mục 6.1, 100%).

### 6.3 Các điểm chưa phủ và lý do

| Điểm | Lý do |
|---|---|
| `i2c_bit_ctrl` nhánh `default` của `case (cmd)` và của FSM; `i2c_byte_ctrl` nhánh `default`, nhánh `else` của B_IDLE (go không có bit lệnh), nhánh B_START → READ / STOP / kết thúc | Không đến được: mã hóa FSM đủ trạng thái; `i2c_regs_apb` chặn các tổ hợp lệnh tương ứng (spec 7.2). Là nhánh phòng thủ |
| `i2c_bit_ctrl` A3 (STO_BUF không thấy STOP), A5 (STOP lạ khi owner), A6 khi `owner = 1`, A4 ở mức bit_ctrl (dòng 203) | Đã kiểm ở unit test `tb_i2c_bit_ctrl` và kịch bản `tb_missed_start` (chạy trên Icarus nên không được tính vào coverage Verilator). Ở mức hệ thống, A4 được bắt ở `regs` trước khi tới bit_ctrl |
| Toggle `u1m1[17:16]`, `u2m1[17]`, `u2m1[0]` | Hằng số về cấu trúc (bit mở rộng 0 / bit cố định 1) |
| Toggle `mute_q[4]` | `DET_MUTE = 12 < 16` nên bit 4 không bao giờ lên |
| Toggle `PREADY`, `PSLVERR` | Hằng số theo đặc tả (luôn 1 / luôn 0) |

---

## 7. Định thời đo được so với UM10204

Đo bởi `i2c_bus_monitor` trong T11 (100 kHz: PRER = 199; 400 kHz: PRER = 49; PCLK 100 MHz). Kết quả **giống hệt nhau** trên
Verilator, Icarus và netlist. Giới hạn: UM10204 Rev. 7, Bảng 11 (tSP: Bảng 10). Bus mô phỏng lý tưởng (không có rise/fall time).

### 7.1 Standard-mode (100 kHz)

| Thông số | Dự tính (spec 8.5) | Đo min | Đo max | Giới hạn UM10204 | Biên (so với min đo) | Đạt |
|---|---|---|---|---|---|---|
| f_SCL | 98,81 kHz | 98,814 kHz | 98,814 kHz | ≤ 100 kHz | −1,2% | ✓ |
| Chu kỳ SCL (PCLK) | 5u + L + c = 1012 | 1012 | 1012 | — | khớp chính xác | ✓ |
| tLOW | ≥ 6,02 µs | 6,020 µs | 6,110 µs | ≥ 4,7 µs | +1,32 µs | ✓ |
| tHIGH | 4,10 µs | 4,100 µs | 12,100 µs | ≥ 4,0 µs | +0,10 µs | ✓ |
| tHD;STA | 6,00 µs | 6,000 µs | 6,000 µs | ≥ 4,0 µs | +2,0 µs | ✓ |
| tSU;STA (Sr) | 6,10 µs | 6,100 µs | 6,100 µs | ≥ 4,7 µs | +1,4 µs | ✓ |
| tSU;STO | 6,10 µs | 6,100 µs | 6,100 µs | ≥ 4,0 µs | +2,1 µs | ✓ |
| tBUF | ≥ 18 µs | 18,120 µs | 18,150 µs | ≥ 4,7 µs | +13,4 µs | ✓ |
| tHD;DAT = tVD;DAT (DUT phát) | 2,02 µs | 2,020 µs | 2,110 µs | ≤ 3,45 µs | −1,34 µs | ✓ |
| tSU;DAT | 4,00 µs | 4,000 µs | 5,755 µs | ≥ 0,25 µs | +3,75 µs | ✓ |

### 7.2 Fast-mode (400 kHz)

| Thông số | Dự tính (spec 8.5) | Đo min | Đo max | Giới hạn UM10204 | Biên | Đạt |
|---|---|---|---|---|---|---|
| f_SCL | 381,7 kHz | 381,679 kHz | 381,679 kHz | ≤ 400 kHz | −4,6% | ✓ |
| Chu kỳ SCL (PCLK) | 262 | 262 | 262 | — | khớp chính xác | ✓ |
| tLOW | ≥ 1,52 µs | 1,520 µs | 1,610 µs | ≥ 1,3 µs | +0,22 µs | ✓ |
| tHIGH | 1,10 µs | 1,100 µs | 3,100 µs | ≥ 0,6 µs | +0,50 µs | ✓ |
| tHD;STA | 1,50 µs | 1,500 µs | 1,500 µs | ≥ 0,6 µs | +0,90 µs | ✓ |
| tSU;STA (Sr) | 1,60 µs | 1,600 µs | 1,600 µs | ≥ 0,6 µs | +1,00 µs | ✓ |
| tSU;STO | 1,60 µs | 1,600 µs | 1,600 µs | ≥ 0,6 µs | +1,00 µs | ✓ |
| tBUF | ≥ 4,5 µs | 4,620 µs | 9,300 µs | ≥ 1,3 µs | +3,32 µs | ✓ |
| tHD;DAT = tVD;DAT (DUT phát) | 0,52 µs | 0,520 µs | 0,610 µs | ≤ 0,9 µs | −0,29 µs | ✓ |
| tSU;DAT | 1,00 µs | 1,000 µs | 1,255 µs | ≥ 0,1 µs | +0,90 µs | ✓ |
| tSP (xung bị loại) | ≤ 50 ns | — | — | phải loại ≤ 50 ns | — | ✓ (T18 + `tb_i2c_sync_filter`: xung 10–50 ns bị loại, 80 ns đi qua) |

Ghi chú: giá trị max của tHIGH (12,1 µs / 3,1 µs) là pha cao của bit STOP hoặc START kéo dài, không bị giới hạn. Trong mọi test
khác (T01–T19), monitor cũng kiểm toàn bộ các thông số trên ở mọi bit và không báo vi phạm nào. Lưu ý về biên tHIGH ở Sm
trên board thực: xem spec 8.5.

---

## 8. Tổng hợp logic (Yosys 0.71, `synth_xilinx -family xc7`)

| Module | FF (FDCE + FDPE) | LUT | CARRY4 | MUXF7/F8 |
|---|---|---|---|---|
| `i2c_bit_ctrl` | 40 | 218 | 12 | 0 |
| `i2c_regs_apb` | 52 | 36 | 0 | 0 |
| `i2c_byte_ctrl` | 25 | 50 | 1 | 2 / 1 |
| `i2c_sync_filter` | 16 | 9 | 1 | 0 |
| **`i2c_master_top`** | **133** (118 + 15) | **313** (LUT2 48, LUT3 69, LUT4 59, LUT5 82, LUT6 55) | **14** | **2 / 1** |

- Tỷ lệ trên xc7a35t (20 800 LUT, 41 600 FF): khoảng **1,5% LUT**, **0,3% FF**. Ngoài ra Yosys giữ 29 cell INV (Vivado thường gộp vào LUT), 20 IBUF, 13 OBUF, 1 BUFG.
- **Latch: 0** — `select -assert-none` trên `$dlatch/$_DLATCH*` (trước ánh xạ) và `LDCE/LDPE` (sau ánh xạ) đều qua (`syn/reports/latch_check.txt`).
- **Mức logic** (đếm cấu trúc trên netlist, `syn/logic_levels.py`): đường dài nhất **7 mức** — LUT2 → 4 × CARRY4 (bộ định thời 18 bit) → LUT3 → LUT6 → FDCE trong `i2c_bit_ctrl`. Phân bố: 134 đầu vào FF có 0 mức, 122 có 1–3 mức, 43 có 4–7 mức.
- **Fmax:** Yosys không có phân tích định thời cho 7-series nên số mức logic chỉ là chỉ báo cấu trúc. Phân tích định thời thật bằng Vivado ở mục 8.1.
- Netlist (`syn/out/i2c_master_top_netlist.v`) chạy lại T01–T19: **19/19 PASS** (mục 5).

---

### 8.1 Vivado 2023.2 (out-of-context, chạy bổ sung)

Nhóm chạy nguyên `syn/run_syn.tcl` + `syn/i2c_master.xdc` (clock 100 MHz), rồi thêm opt, place, phys_opt, route ở chế độ
out-of-context trên xc7a35tcpg236-1. Log và report nằm trong thư mục `loi_B/kiem_tra/vivado/` của gói nộp nhóm.

| Chỉ số | Sau tổng hợp | Sau route |
|---|---|---|
| Slice LUT | 264 | 261 |
| Flip-flop | 135 | 135 |
| WNS / WHS | +3,981 ns / – | +3,430 ns / +0,144 ns |
| Fmax ước lượng `1000/(10 − WNS)` | – | ≈ 152 MHz |
| Công suất (vector-less) | 0,070 W | 0,070 W |

Log có 0 ERROR, 0 CRITICAL WARNING. 28 cảnh báo methodology TIMING-18 do build OOC chưa có input/output delay cho cổng APB
và I2C. Đây không phải build bitstream: lõi B chưa có top gắn chân board.

---

## 9. Danh sách hình waveform cần chụp cho báo cáo

File VCD sinh bằng Icarus (`PLUSARGS="+VCD" sim/run_icarus.sh <test>`), đã có sẵn trong `sim/out/waves/`; mở bằng GTKWave
(OSS CAD Suite). Thời điểm tính từ đầu mô phỏng. Tín hiệu nên đưa vào hình: `scl`, `sda`, `dut_scl_oe`, `dut_sda_oe`,
`slv_scl_oe`, `slv_sda_oe`, `aux_*`, `irq`, `dut.u_bit_ctrl.state_q`, `dut.u_byte_ctrl.state_q`, `dut.u_regs.st_tip`,
`dut.u_regs.st_if`, `dut.u_regs.st_al`, `dut.u_bit_ctrl.busy`.

| # | File | Test | Cửa sổ | Điểm cần chú thích |
|---|---|---|---|---|
| H1 | `t03_write_1byte.vcd` | T03 | 0 – 304 µs | Toàn bộ giao dịch ghi S, 0xA0, 0x10, 0x5A, P; START (SDA xuống khi SCL cao), ACK do slave kéo (`slv_sda_oe`), STOP; tHD;STA = 6,0 µs, tLOW = 6,02 µs, tHIGH = 4,10 µs; TIP/IF theo từng lệnh |
| H2 | `t03_write_1byte.vcd` | T03 | phóng to 1 bit | SDA đổi u + c = 2,02 µs sau cạnh xuống SCL; điểm lấy mẫu 1u sau khi thấy SCL cao; chu kỳ 10,12 µs; trạng thái `bit_ctrl` BIT_HOLD → BIT_SETUP → BIT_WAIT_SCL → BIT_HIGH1 → BIT_HIGH2 |
| H3 | `t05_read_1byte.vcd` | T05 | 304 – 522 µs | Đọc địa chỉ hiện tại: slave lái dữ liệu (0x84), master NACK ở bit 9, STOP; RXR cập nhật khi TIP về 0 |
| H4 | `t07_repeated_start.vcd` | T07 | 0 – 596 µs (Sm) và 756 – 940 µs (Fm) | Repeated START: tLOW trước Sr ≥ 3u, tSU;STA = 6,10 µs / 1,60 µs, tHD;STA; không có STOP giữa hai đoạn; hai Sr liên tiếp ở Fm |
| H5 | `t08_addr_nack.vcd` | T08 | 0 – 122 µs | Địa chỉ 0x23 không ai ACK: SDA = 1 ở bit 9, STATUS.RxACK = 1, lệnh STO giải phóng bus |
| H6 | `t10_clock_stretch.vcd` | T10 | 0 – 841 µs | Slave giữ SCL thấp 50 µs sau mỗi ACK: `dut_scl_oe` đã thả nhưng `scl` vẫn thấp (`slv_scl_oe`); `bit_ctrl` nằm ở BIT_WAIT_SCL; tHIGH sau khi nhả vẫn 4,10 µs |
| H7 | `t11_speed_100k_400k.vcd` | T11 | 0 – 942 µs và 2,31 – 2,56 ms | So sánh chu kỳ SCL 10,12 µs (PRER = 199) với 2,62 µs (PRER = 49) |
| H8 | `t12_arbitration_lost.vcd` | T12 (a) | 0 – 50 µs | Master phụ (`aux_sda_oe`) kéo SDA ở bit 7 của 0xA0 → DUT thả SDA rồi SCL, `st_al` = 1, IF = 1, TIP = 0; STOP của master phụ xóa BUSY |
| H9 | `t12_arbitration_lost.vcd` | T12 (b), (c), (d) | 359 – 395 µs; 1123 – 1350 µs; 1660 – 1700 µs | A4 (TIP không lên, AL ngay khi chấp nhận); A1 ở bit NACK; A6 (START lạ trong STA_SETUP) |
| H10 | `t13_reset_mid_transfer.vcd` | T13 (a) | trước 630 µs | PRESETn xuống giữa byte: `dut_scl_oe`/`dut_sda_oe`/`irq` về 0 tức thì; thanh ghi về giá trị reset |
| H11 | `t13_reset_mid_transfer.vcd` | T13 (b) | 1541 – 1893 µs | Reset khi slave giữ SDA thấp: BUSY vẫn 0 (không START giả, nhờ `settled`); STA\|WR kết thúc bằng AL (A2) |
| H12 | `t14_interrupt.vcd` | T14 | 0 – 150 µs và 363 – 380 µs | `irq` = IF & IEN theo từng lệnh, IACK xóa; ngắt do mất phân xử |
| H13 | `t16_en_abort.vcd` | T16 | quanh 157 µs, 317 µs, … | Mỗi lần xóa EN: `dut_sda_oe` thả trước, `dut_scl_oe` thả sau 1 chu kỳ; TIP = 0, BUSY = 0 |
| H14 | `t18_glitch_filter.vcd` | T18 | toàn bộ | Xung 10–50 ns (`glitch_scl_hi`, `aux_sda_oe`, `aux_scl_oe`) trên bus; `dut.u_sync_filter.scl_o/sda_o` không đổi |
| H15 | `sim/out/unit/tb_i2c_sync_filter.vcd` | unit | toàn bộ | Độ trễ 2 + FILTER_LEN = 9 chu kỳ, `settled`, xung < 7 chu kỳ bị loại |

---

## 10. Báo cáo theo giai đoạn

| Giai đoạn | Đã làm | File tạo/sửa | Kết quả chạy thực tế | Tồn đọng |
|---|---|---|---|---|
| 1 Spec | Đặc tả + rà soát chéo 4 góc nhìn (54 phát hiện → 25 được chấp nhận) | `doc/01_spec.md` (v1.0 → v1.2) | — | — |
| 2 Kiến trúc | Sơ đồ khối, FSM, độ trễ, WaveDrom | `doc/02_architecture.md` | Các hằng số L = 10, c = 2 được unit test đo xác nhận | — |
| 3 RTL | 7 file RTL, 5 unit test, lint sau mỗi module; rà soát RTL có tái hiện (4 lỗi thật B08–B11) | `rtl/*`, `tb/unit/*` | Unit 5/5 PASS, lint 0 cảnh báo | Lỗi tìm sau khi viết xong cả 4 module (xem ghi chú dưới) |
| 4 Kế hoạch kiểm chứng | 19 test, 12 assertion, 7 covergroup, ánh xạ tính năng | `doc/03_verification_plan.md` | — | — |
| 5 Testbench | BFM, slave, monitor, driver, scoreboard, SVA, coverage, 19 test | `tb/*` | — | — |
| 6 Chạy kiểm chứng | Hồi quy 2 simulator, sửa lỗi, nhật ký lỗi | `doc/04_bug_log.md`, `sim/*` | 19/19 PASS × 2; coverage 100% / 94–98% | — |
| 7 Tổng hợp + post-synth | Yosys xc7, kiểm latch, mức logic, mô phỏng netlist | `syn/*` | 133 FF / 313 LUT / 0 latch; netlist 19/19 PASS; Vivado sau route 261 LUT / 135 FF, WNS +3,430 ns | — |
| 8 Tổng hợp kết quả | Tài liệu này, README | `doc/05_results.md`, `README.md` | — | — |

Ghi chú về quy trình: `i2c_sync_filter` và `i2c_bit_ctrl` được viết và PASS unit test
tuần tự; `i2c_byte_ctrl`, `i2c_regs_apb`, `i2c_master_top` được viết cùng lúc rồi kiểm tra unit test theo đúng thứ tự.

---

## 11. Hạn chế và việc còn lại

1. STA Vivado mới chạy ở chế độ out-of-context (mục 8.1), chưa có top gắn chân board và bitstream. Netlist dùng cho mô phỏng post-synthesis là của Yosys, không phải Vivado.
2. **XSim, Questa chưa chạy** — script đã có (`sim/run_xsim.sh`, `sim/run_questa.do`) nhưng chưa được thử, có thể cần chỉnh nhỏ.
3. Mô phỏng netlist là zero-delay (không SDF); bus là mô hình lý tưởng (không rise/fall time). Biên tHIGH ở Sm trên board thực xem spec 8.5.
4. Các điều kiện A3, A5, A6 (owner = 1) chỉ được kiểm ở mức unit test (Icarus), chưa có trong coverage Verilator của hệ thống.
5. Hệ nhiều master: chỉ hỗ trợ phát hiện mất phân xử, không có đồng bộ clock đầy đủ (spec 15).
6. Giới hạn tìm thêm khi nhóm kiểm tra chéo (testbench nhỏ trong `loi_B/kiem_tra/thi_nghiem/` của gói nộp):
   - **R01:** khi một master khác đang giữ bus, phần mềm tắt rồi bật EN sẽ xóa BUSY; lệnh START sau đó được nhận và lõi kéo SDA
     lúc SCL đang thấp. Phần mềm không nên tắt/bật EN khi bus đang bận.
   - **R02:** với PRER ≤ 2, mọi START đều báo mất phân xử; với PRER = 1–2, BUSY còn kẹt ở 1 sau STOP. Giới hạn của spec
     (PRER ≥ FILTER_LEN + 2) đã loại các giá trị này, nhưng RTL không chặn.
   - **R03:** ghi EN = 0 ngay sau cạnh xuống của SCL có thể tạo xung SCL thấp ngắn nhất 30 ns trên bus.
7. Testbench phải tránh một hành vi của Verilator 5.055 (biểu thức đối số task bị đánh giá lại nhiều lần — `04_bug_log.md` E14).
