# Đặc tả lõi IP I2C Master (lõi A — `i2c_master`)

Đề tài: *Thiết kế và kiểm chứng lõi IP I2C Master trên FPGA sử dụng Verilog/SystemVerilog* — Nhóm 11
Mã nguồn: `01_rtl/i2c_master.v` · Mục tiêu PPA (máy đọc được): `00_doc/ppa_targets.json`

## 1. Phạm vi

Lõi I2C **master đơn** (single master), địa chỉ 7 bit, Standard-mode (SCL ≤ 100 kHz) theo NXP UM10204. Một lệnh từ hệ thống là một giao dịch hoàn chỉnh từ START tới STOP. Lõi dùng được cho cả FPGA (Artix-7, board Basys 3) lẫn ASIC (đã tổng hợp lên SkyWater sky130_fd_sc_hd).

**Ngoài phạm vi:** nhiều master (phân xử), Fast-mode trở lên, địa chỉ 10 bit, timeout / tự giải phóng bus, giao tiếp bus hệ thống (APB/AXI — xem lõi B).

## 2. Chức năng

| Mã | Yêu cầu |
|---|---|
| F1 | Tạo START, repeated START (Sr), STOP đúng điều kiện SDA đổi khi SCL cao |
| F2 | Gửi byte địa chỉ 7 bit + R/W, MSB trước |
| F3 | Ghi 1–255 byte; `nbytes = 0` được hiểu là 1 |
| F4 | Đọc 1–255 byte; master ACK các byte trước, **NACK byte cuối** |
| F5 | Chế độ thanh ghi (`use_reg = 1`): ghi `S AW a R a D… P`; đọc `S AW a R a Sr AR a D… NA P` |
| F6 | Slave NACK ở bất kỳ byte nào master gửi → đặt `ack_err = 1`, phát STOP ngay, không gửi tiếp |
| F7 | Hỗ trợ clock stretching: chờ tới khi SCL thực sự lên 1 rồi mới đếm tiếp |
| F8 | `start` chỉ được nhận khi `busy = 0`; tham số được chốt lúc nhận, đổi sau đó không ảnh hưởng |
| F9 | Reset bất đồng bộ (`rst_n = 0`) đưa lõi về rảnh và thả cả SCL lẫn SDA |
| F10 | Tham số sai (`SYS_CLK_HZ ≤ 0`, `I2C_HZ ≤ 0`, QDIV < 1) bị chặn lúc elaboration (`$fatal`) |

## 3. Giao diện

Tham số: `SYS_CLK_HZ` (mặc định 100 000 000), `I2C_HZ` (mặc định 100 000). `QDIV = (SYS_CLK_HZ / I2C_HZ) / 4` chu kỳ clk cho mỗi phần tư chu kỳ SCL.

| Cổng | Hướng | Rộng | Chức năng |
|---|---|---|---|
| `clk` | vào | 1 | Clock hệ thống |
| `rst_n` | vào | 1 | Reset bất đồng bộ, tích cực thấp |
| `start` | vào | 1 | Xung yêu cầu giao dịch (chỉ nhận khi `busy = 0`) |
| `rw` | vào | 1 | 0 = ghi, 1 = đọc |
| `slave_addr` | vào | 7 | Địa chỉ slave |
| `use_reg` | vào | 1 | 1 = gửi byte địa chỉ thanh ghi trước dữ liệu |
| `reg_addr` | vào | 8 | Địa chỉ thanh ghi (khi `use_reg = 1`) |
| `nbytes` | vào | 8 | Số byte dữ liệu 1–255 (0 → 1) |
| `wdata` | vào | 8 | Byte cần ghi |
| `wdata_taken` | ra | 1 | Xung 1 chu kỳ: lõi vừa lấy `wdata`, đưa byte kế tiếp |
| `rdata` | ra | 8 | Byte vừa đọc |
| `rdata_valid` | ra | 1 | Xung 1 chu kỳ: `rdata` có byte mới |
| `busy` | ra | 1 | 1 khi đang giao dịch |
| `done` | ra | 1 | Xung 1 chu kỳ khi giao dịch kết thúc (sau STOP) |
| `ack_err` | ra | 1 | 1 = slave NACK; giữ tới lần start được nhận kế tiếp hoặc reset |
| `scl_i`, `sda_i` | vào | 1 | Mức đọc lại từ bus |
| `scl_oe`, `sda_oe` | ra | 1 | 1 = kéo dây xuống 0, 0 = thả (open-drain ở top: `assign sda = sda_oe ? 1'b0 : 1'bz;`) |

## 4. Hợp đồng giao tiếp phía hệ thống

1. Khi `busy = 0`: đặt `rw, slave_addr, use_reg, reg_addr, nbytes`. Nếu ghi, đặt luôn byte đầu lên `wdata`.
2. Phát `start = 1` một chu kỳ. Lõi chốt mọi tham số, `busy` lên 1 ở chu kỳ sau.
3. **Ghi:** byte thứ k mà lõi gửi là giá trị `wdata` tại cạnh clk mà lõi lấy byte (xung `wdata_taken` thứ k). Lõi có buffer 1 byte: lấy byte 0 lúc start, sau đó lấy trước byte k+1 khi bắt đầu gửi byte k. Host có khoảng 1 byte I2C (cỡ 90 µs ở 100 kHz) để chuẩn bị. Bị NACK sau khi đã gửi `s` byte thì số xung `wdata_taken` = min(n, s + 1).
4. **Đọc:** mỗi xung `rdata_valid` kèm 1 byte trên `rdata`, đúng thứ tự trên dây.
5. Chờ `done`; đọc `ack_err`.

Hợp đồng này được mô hình chuẩn `02_verif/tb/i2c_ref_model.sv` kiểm chứng từng giao dịch.

## 5. Thông số thời gian bus (Standard-mode, UM10204)

Mỗi bit gồm 4 phần tư (QDIV chu kỳ clk mỗi phần tư; ở 100 MHz là 2,5 µs).

| Thông số | Ngưỡng | Thiết kế | Đo (monitor M1, mô phỏng) |
|---|---|---|---|
| f_SCL | ≤ 100 kHz | 100 kHz danh định | 99,9 kHz |
| tLOW / tHIGH | ≥ 4,7 / ≥ 4,0 µs | 5,0 / 5,0 µs | 5,00 / 5,01 µs |
| tHD;STA | ≥ 4,0 µs | 5,0 µs | 5,00 µs |
| tSU;STA (Sr) | ≥ 4,7 µs | 10,0 µs | 10,02 µs |
| tSU;STO | ≥ 4,0 µs | 5,0 µs | 5,01 µs |
| tBUF | ≥ 4,7 µs | ≥ 5,0 µs | 5,04 µs |
| tSU;DAT | ≥ 0,25 µs | 2,5 µs | 2,50 µs |
| tVD;DAT, tVD;ACK | ≤ 3,45 µs | 2,5 µs | 2,50 µs |

Kết quả đo trên bus số lý tưởng, chưa tính thời gian sườn lên và điện dung dây.

## 6. Mục tiêu PPA

Nguồn số liệu duy nhất là `00_doc/ppa_targets.json`. Các script kiểm tra tự đọc file này, không có con số nào bị viết cứng trong script.

### 6.1 ASIC — SkyWater sky130_fd_sc_hd, clk 100 MHz (tt, ff) / 95 MHz (ss)

| Chỉ tiêu | Mục tiêu | Đo được (Ngày 3 → Ngày 6) | Nguồn đo |
|---|---|---|---|
| Diện tích cell | ≤ 5 000 µm² | 4 021 µm² sau tổng hợp; ~4 111 µm² sau repair; 4 684,5 µm² netlist scan | Yosys `stat -liberty` |
| Số flip-flop | = 76 (bằng RTL) | 76 | Đếm cell `df*` trong netlist |
| Trễ tổ hợp thanh ghi → thanh ghi ở ss (−40 °C, 1,40 V) | ≤ 8 750 ps | 6 889 ps | ABC `stime -p` |
| Trễ tổ hợp từ cổng vào ở ss | ≤ 6 750 ps | gộp trong kiểm tra setup của STA (input delay 3 ns trong SDC) | `06_asic/sta/sta.py` |
| Setup/hold/recovery/removal ở tt, ss, ff (netlist scan) | WNS ≥ 0, 0 vi phạm DRV | setup tt +5,260 / ss +0,023 / ff +5,743 ns; hold tt +0,147 / ss +0,437 / ff +0,100 ns; DRV 0 | `06_asic/sta/sta.py` |
| Rò rỉ (tt, 25 °C) | ≤ 50 nW | 1,67 nW | Tổng `cell_leakage_power` |
| Công suất động @100 MHz (tt, netlist scan) | ≤ 0,5 mW | 0,455 mW (hoạt động đo bằng GLS); 0,580 mW nếu giả định α = 0,1 mọi net | `sta.py` + `gen_act_probe.py` |

Ngân sách trễ được suy ra từ SDC (`06_asic/constraints/i2c_master.sdc`):
- Đường thanh ghi → thanh ghi: 10 ns − 0,25 ns uncertainty − 1,0 ns dự trữ cho clk→Q và setup của FF ở corner ss = **8,75 ns**.
- Đường từ cổng vào: 10 ns − 3 ns (30 % cho logic bên ngoài) − 0,25 ns = **6,75 ns**.

**Mục tiêu tần số theo corner (quyết định Ngày 6).** STA cho thấy netlist scan ở ss (−40 °C, 1,40 V) thiếu 0,394 ns ở 100 MHz. Mục tiêu được đặt theo corner trong `ppa_targets.json` (`clock_mhz_by_corner`): **100 MHz ở tt và ff, 95 MHz ở ss** (chu kỳ 10,526 ns). Lý do:
- Lõi chỉ cần tạo SCL 100 kHz. QDIV = 250 ở 100 MHz; ở 95 MHz, SCL ≈ 95 kHz, các thông số tHIGH/tLOW/tSU/tHD đều dài thêm 5 % nên vẫn đúng UM10204 (đều là giới hạn tối thiểu).
- ss_n40C_1v40 là corner điện áp thấp (1,40 V so với 1,80 V danh định), dùng để kiểm biên; ở điện áp danh định (tt, ff) lõi chạy 100 MHz với dư > 5 ns.

STA tự viết (`06_asic/sta/sta.py`):
- tra bảng NLDM theo tải thật;
- kiểm setup/hold/recovery/removal, cổng ra, DRV;
- clock lý tưởng (trước CTS), không có tải dây (trước layout);
- chưa đối chiếu với OpenSTA.

**Công suất động** được tính từ hoạt động chuyển mạch đo bằng mô phỏng:
- mô phỏng GLS netlist scan ở chế độ chức năng, TB seed 42 `+CORE_ONLY`, 7,1 triệu chu kỳ;
- module `act_probe` đếm số lần đổi trạng thái của từng net (tương tự SAIF);
- hệ số hoạt động trung bình đo được là 0,026 lần đổi/chu kỳ;
- phần lớn công suất là công suất nội của chân clock FF;
- mô phỏng zero-delay đếm cả glitch trong cùng một bước thời gian, nên con số hơi bi quan;
- vẫn báo cáo trường hợp xấu α = 0,1 để tham khảo.

### 6.2 FPGA — Artix-7 xc7a35tcpg236-1, clk 100 MHz

| Chỉ tiêu | Mục tiêu | Đo được (Vivado 2023.2, bản nộp) |
|---|---|---|
| LUT (lõi, OOC) | ≤ 150 | 89 |
| FF (lõi, OOC) | ≤ 100 | 76 |
| WNS setup @100 MHz | ≥ 0 ns | +5,367 ns (lõi OOC), +5,262 ns (top sau route) |

## 7. Ràng buộc và giả định hệ thống

| Hạng mục | Giả định | Ràng buộc |
|---|---|---|
| Clock | 100 MHz (tt, ff), 95 MHz (ss); trước CTS coi là lý tưởng | `create_clock 10 ns` trong SDC; STA dùng chu kỳ theo corner từ `ppa_targets.json`; uncertainty setup 0,25 / hold 0,10 ns, transition 0,15 ns |
| Cổng hệ thống | Đồng bộ với clk | input/output delay max 3 ns (30 %), min 0 |
| `rst_n` | Assert bất đồng bộ, **nhả đồng bộ** | Bắt buộc có bộ đồng bộ reset ở cấp trên; được kiểm recovery/removal như tín hiệu đồng bộ |
| `scl_i`, `sda_i` | Không đồng bộ với clk | Qua bộ đồng bộ 2 FF trong lõi; false path tới FF đầu |
| `scl_oe`, `sda_oe` | Lái pad open-drain | Thông số tính bằng µs (mục 5), không ràng buộc theo chu kỳ clk |
| Môi trường điện | — | driver `sky130_fd_sc_hd__buf_2`, tải 17,5 fF, max transition 1,5 ns, max fanout 16 |

Trên FPGA: `04_synth/src/basys3.xdc` (clock uncertainty, DRIVE/SLEW cho chân I2C, điều kiện vận hành, false path có giải thích).

## 8. Tiêu chí đạt của kiểm chứng

| Hạng mục | Tiêu chí | Công cụ |
|---|---|---|
| Lint | 0 cảnh báo Verilator `-Wall` trên lõi, không waiver | `02_verif/lint/run_lint.sh` |
| Mô phỏng | Mọi test T1–T21 đạt ở 3 seed; 0 vi phạm 15 SVA | Icarus |
| Mô hình chuẩn | 0 sai khác; bắt được 100 % mutant | `i2c_ref_model.sv`, `run_mutants.py` |
| Functional coverage | 100 % bin, 0 cung chuyển trạng thái không hợp lệ | `i2c_func_cov.sv` |
| Code coverage | line ≥ 95 %, branch ≥ 90 %, điều kiện ≥ 90 %, toggle ≥ 90 % | Verilator |
| Formal | 15 assertion chứng minh bằng k-induction | Yosys SAT |
| Thông số bus | Mọi thông số mục 5 đạt | Monitor M1 |

## 9. Truy vết yêu cầu → kiểm chứng

| Yêu cầu | Test | Assertion | Bin coverage |
|---|---|---|---|
| F1 | T1–T3, T9, T21; mô hình chuẩn (vị trí S/Sr/P) | A5, A6, A7, A15 | ST_START, ST_RESTART, TR_RESTART>START |
| F2 | T1, T4; mô hình chuẩn (byte địa chỉ) | — | TX_* |
| F3 | T8, T13, T15–T17 | A4, A14 | NB_GHI_* |
| F4 | T9–T11, T16, T17 | A12, A13 | NB_DOC_*, TR_READ_ACK>STOP |
| F5 | T8–T10, T13 | A15 | TX_GHI_THANH_GHI, TX_DOC_THANH_GHI |
| F6 | T4, T12, T14, T18, T19, T21 | A10, A11 | NACK_* (7 bin) |
| F7 | T5, T20, probe stretch, `tb_i2c_cov_extra` P2 | — | STR_* (9 bin) |
| F8 | T6 | A9 | MISC_START_KHI_BUSY_BI_BO_QUA |
| F9 | T7, probe reset, `tb_i2c_cov_extra` P1 | A3 | RST_* (9 bin) |
| F10 | `02_negative_control/tham_so_sai_*` | — | — |

## 10. Giới hạn đã biết

- Không phát hiện bus bận trước khi phát START, không phân xử nhiều master.
- Không có timeout: slave giữ SCL mãi thì lõi chờ mãi (sau reset, slave có thể vẫn giữ SDA; cần bus clear 9 xung SCL ở cấp hệ thống).
- Chỉ Standard-mode; thời gian bus đo với dây lý tưởng.
