# Kế hoạch hoàn thiện luồng front-end — Lõi A (i2c_master)

Đồ án: *Thiết kế và kiểm chứng lõi IP I2C Master trên FPGA sử dụng Verilog/SystemVerilog* — Nhóm 11
Phạm vi: chỉ **front-end** (từ đặc tả đến netlist cổng đã kiểm chứng, trước floorplan), lấp các ô ❌/⚠️ trong bảng review.

Lựa chọn của nhóm:

| Hạng mục | Chọn |
|---|---|
| Công cụ | OSS CAD Suite (Windows): yosys, iverilog, verilator, eqy, sby |
| Thư viện ASIC | SkyWater `sky130_fd_sc_hd`, 3 corner tt / ss / ff |
| DFT | Chèn scan chain + ATPG stuck-at đơn giản (Python) |
| Sửa RTL | Sửa nhỏ cho sạch lint, không đổi hành vi, chạy lại toàn bộ |
| STA | SDC + OpenSTA trên WSL2 (setup + hold, 3 corner) |
| Golden model | SystemVerilog trong testbench |
| Báo cáo | LaTeX (viết sẵn mục/bảng để dán vào) |
| Thời gian | ~1 tuần |

---

## 1. Review sâu hiện trạng

### 1.1 Điểm mạnh (giữ nguyên, nhấn mạnh khi bảo vệ)

- RTL gọn (396 dòng, 1 module), FSM 10 trạng thái, bộ chia 4 pha, có clock stretching, chặn tham số sai bằng `$fatal`.
- Kiểm chứng vượt mức thường thấy: 21 nhóm test × 3 seed (~2 060 phép kiểm/seed), monitor đo 11 thông số thời gian UM10204, 15 SVA, chứng minh k-induction bằng Yosys, mutation/negative control, mô phỏng board bằng Icarus và XSim.
- Báo cáo trung thực về giới hạn (không có board, chưa chạy SDF, chỉ QDIV 1/2 cho formal).
- Có SHA256 nguồn trong `summary.json` → tái lập được.

### 1.2 Lỗ hổng front-end (theo bảng review)

| # | Bước | Hiện trạng thực tế đã kiểm | Việc phải làm |
|---|---|---|---|
| 1 | Đặc tả PPA | Không có `doc/spec.md` trong gói nộp; đặc tả chỉ nằm rải trong báo cáo, **không có mục tiêu diện tích/công suất/Fmax bằng số** | Tạo `00_doc/spec.md` có bảng PPA đo được |
| 3 | Mô hình hành vi | TB chỉ kiểm qua bộ nhớ slave + monitor thời gian, **không có golden model** sinh chuỗi bus mong đợi | Model SV mức giao dịch + scoreboard |
| 6 | Lint + coverage | Lõi A **chưa từng chạy lint**; không có code/functional coverage (chỉ lõi B có) | Verilator `--lint-only -Wall`, coverage line/branch/toggle + bin chức năng |
| 7 | SDC | `basys3.xdc` chỉ có `create_clock` + `set_false_path` mọi I/O. Chấp nhận được cho FPGA nhưng không phải SDC ASIC | SDC đầy đủ cho ASIC; bổ sung chú thích/uncertainty cho XDC |
| 8 | Tổng hợp lên .lib | Chỉ Yosys `synth_xilinx` + Vivado (LUT) | Yosys + ABC map lên sky130_hd, báo cáo diện tích/cell/công suất |
| 9 | DFT | Không có | Thay FF bằng scan FF `sky130_fd_sc_hd__sdfrtp`, nối chain, ATPG + fault coverage |
| 10 | Kiểm chứng netlist | Vivado **đã sinh sẵn** `basys3_top_timesim.v` + `.sdf` nhưng **chưa từng mô phỏng**; không có kiểm tra tương đương | GLS trên netlist sky130 + chạy XSim timesim có SDF + LEC bằng eqy |
| 11 | STA trước layout | Chỉ STA Vivado 1 corner | OpenSTA tt/ss/ff, setup + hold, theo SDC ở bước 7 |

### 1.3 Nhận xét trên RTL / tài liệu (nhỏ, nên sửa luôn)

1. **Cảnh báo WIDTH dự kiến khi lint**: `div_cnt == QDIV - 1` (so sánh `DIV_W` bit với integer 32 bit), `div_cnt + 1'b1`, `phase + 2'd1`… → sửa bằng hằng có độ rộng (`QDIV_M1 = QDIV-1` ép về `DIV_W` bit). Không đổi hành vi.
2. `case (phase)` trong `S_ADDR_ACK`, `S_WRITE_ACK`, `S_READ` thiếu `default` (đã đủ 4 giá trị nên không sinh latch, nhưng lint/style nên thêm cho đồng nhất).
3. **Tính sẵn sàng cho ASIC/DFT**: tất cả FF cùng một clock, không clock gating, không latch, reset bất đồng bộ → rất thuận lợi cho full-scan. Nhưng `rst_n` phải điều khiển được trong chế độ test (thêm `test_mode`), và top `basys3_top.v` dùng giá trị khởi tạo `reg rst_sync = 2'b00` — chỉ đúng trên FPGA; với ASIC cần bộ đồng bộ reset "async assert / sync deassert" (sẽ ghi vào spec, không đụng top FPGA).
4. Lõi không phát hiện bus bận trước khi phát START và không có timeout — đã ghi là giới hạn, giữ nguyên (ngoài phạm vi front-end gap).
5. Bảng cổng ở mục 3.1 của PDF trích ra bị lệch cột (mô tả `rdata/rdata_valid`, `busy`, `done`… có vẻ trượt một dòng). Nhóm mở PDF xem lại bằng mắt; nếu đúng là lệch thì sửa khi cập nhật LaTeX.

---

## 2. Cấu trúc thư mục bổ sung

```
00_doc/spec.md                      # bước 1: đặc tả + bảng PPA mục tiêu/đo được
01_rtl/i2c_master.v                 # sửa lint (không đổi hành vi)
02_verif/tb/i2c_ref_model.sv        # bước 3: golden model mức giao dịch
02_verif/tb/i2c_bus_scoreboard.sv   #          so chuỗi sự kiện bus thực với model
02_verif/tb/i2c_func_cov.sv         # bước 6: bin chức năng (chạy được với Icarus)
02_verif/lint/  run_lint.sh, waiver.vlt, lint.log
02_verif/coverage/ run_cov.sh, coverage_report.txt
06_asic/
  lib/          (tải về, KHÔNG nộp) sky130 liberty tt/ss/ff + mô hình Verilog cell
  constraints/  i2c_master.sdc                   # bước 7
  syn/          synth_sky130.ys, out/i2c_master_sky130.v, reports/   # bước 8
  dft/          scan_insert.py, atpg.py, tb_scan.sv, reports/         # bước 9
  lec/          i2c_rtl_vs_gate.eqy, rtl_vs_scan.eqy, logs/           # bước 10
  gls/          run_gls.sh, logs/                                     # bước 10
  sta/          sta_corners.tcl, reports/{tt,ss,ff}/                  # bước 11
```

---

## 3. Kế hoạch chi tiết theo ngày (~1 tuần)

### Ngày 1 — Môi trường, lint, chạy lại baseline
- Cài OSS CAD Suite vào đường dẫn không dấu, không cách (vd `C:\tools\oss-cad-suite`); làm việc trên bản sao ở `C:\i2c_work` (Vivado/Yosys hay lỗi với đường dẫn có dấu, như build.tcl đã cảnh báo).
- Tải liberty `sky130_fd_sc_hd__tt_025C_1v80.lib`, `__ss_100C_1v60.lib`, `__ff_n40C_1v95.lib` + mô hình Verilog cell.
- **Bước 6a – Lint**: `verilator --lint-only -Wall` trên `i2c_master.v` (+ `i2c_master_sva.sv` với `-DI2C_ASSERT`), `yosys check -assert`, kiểm tra không có latch. Sửa các cảnh báo, cảnh báo nào cố ý thì waiver có giải thích. Mục tiêu: **0 warning chưa giải thích**.
- Chạy lại: regression 3 seed, các probe (param/stretch/reset), formal, Yosys estimate → so với log cũ (số phép kiểm phải giống hệt; số LUT Yosys có thể lệch nhẹ).

### Ngày 2 — Golden model (bước 3) + coverage (bước 6b)
- `i2c_ref_model.sv`: nhận tham số giao dịch (rw, addr, use_reg, reg, nbytes, dữ liệu, phản hồi ACK/NACK của slave) → sinh **chuỗi sự kiện bus mong đợi** `S, byte, A/NA, [Sr, byte, A], …, P` và giá trị `ack_err`, số xung `wdata_taken`/`rdata_valid`.
- `i2c_bus_scoreboard.sv`: monitor giải mã dây SCL/SDA thành chuỗi sự kiện, so từng phần tử với model, đếm mismatch. Gắn vào T1–T21 → thêm dòng `REF_MODEL: N giao dịch, 0 sai khác`.
- Chứng minh scoreboard có ích: chạy lại các mutant có sẵn (`mut_late_data`, `mut_final_nack`…) → scoreboard phải bắt được.
- **Functional coverage** (`i2c_func_cov.sv`, viết bằng bộ đếm thường để Icarus chạy được): mọi trạng thái + mọi chuyển trạng thái hợp lệ của FSM; `rw × use_reg`; lớp `nbytes` {0,1,2,3–15,16–254,255}; NACK ở byte địa chỉ / byte thanh ghi / byte dữ liệu giữa / byte cuối / địa chỉ sau Sr; stretch ở từng trạng thái; start khi busy; reset ở từng trạng thái. Mục tiêu **100 % bin**, thiếu bin nào thì thêm test.
- **Code coverage**: Verilator `--coverage --timing` (line, branch, toggle) chạy TB lõi. Mục tiêu line ≥ 95 %, branch ≥ 90 %; phần không phủ (vd nhánh `default: state <= S_IDLE`) liệt kê kèm lý do. Nếu Verilator không dịch được TB do cấu trúc timing → dùng TB rút gọn riêng cho coverage, ghi rõ.

### Ngày 3 — Đặc tả PPA (bước 1), SDC (bước 7), tổng hợp .lib (bước 8)
- `00_doc/spec.md`: chức năng, giao diện, giao thức, thông số thời gian UM10204, và **bảng PPA bằng số**, ví dụ:
  | Chỉ tiêu | Mục tiêu | Đo được |
  |---|---|---|
  | Fmax (ss, 100 °C, 1,60 V) | ≥ 100 MHz | (STA ngày 6) |
  | Diện tích cell sky130_hd | ≤ 3 000 µm² (đặt sau khi có số thật, giữ biên ~20 %) | (ngày 3) |
  | Công suất @100 MHz, tt | ≤ x mW | (OpenSTA ngày 6) |
  | FPGA Artix-7 | ≤ 150 LUT, ≤ 100 FF, 100 MHz | 89 / 76, WNS +5,367 ns |
- `i2c_master.sdc`: `create_clock clk 10 ns`; `set_clock_uncertainty` setup 0,25 / hold 0,10 ns; `set_clock_transition`; `set_input_delay`/`set_output_delay` (vd 30 % chu kỳ) cho cổng phía hệ thống; `scl_i/sda_i` không đồng bộ → `set_false_path` tới FF đồng bộ đầu tiên (có giải thích); `set_driving_cell sky130_fd_sc_hd__buf_2`; `set_load`; `set_max_transition`, `set_max_fanout`; điều kiện vận hành theo từng liberty.
- XDC FPGA: giữ false path (đúng bản chất async) nhưng thêm `set_clock_uncertainty` và chú thích lý do; kiểm `report_methodology` không phát sinh cảnh báo mới.
- `synth_sky130.ys`: `synth -top i2c_master -flatten` → `dfflibmap -liberty` → `abc -liberty -D 10000 -constr` (dùng driver/load từ SDC) → `opt_clean` → `stat -liberty` cho 3 corner → ghi netlist. Báo cáo: số cell theo loại, diện tích µm², số FF.

### Ngày 4 — Kiểm chứng netlist (bước 10)
- **GLS**: chạy `tb_i2c_master` (3 seed, đủ T1–T21, bật golden model) trên netlist sky130 với mô hình cell chức năng (Icarus). Phải ra cùng số phép kiểm như RTL.
- **LEC**: `eqy` (hoặc `equiv_make/equiv_induct` của Yosys) RTL ↔ netlist sky130 → `Equivalence successfully proven`.
- **FPGA timesim**: trên máy có Vivado, chạy XSim với `basys3_top_timesim.v` + `.sdf` (đã có sẵn) bằng `tb_board_xsim` → xóa được giới hạn "chưa chạy mô phỏng timing sau route" trong mục 7.2.

### Ngày 5 — DFT (bước 9)
- `scan_insert.py` trên netlist Yosys (JSON): thay mọi `sky130_fd_sc_hd__dfrtp/dfstp` bằng bản scan `sdfrtp/sdfstp`, nối 1 chain theo thứ tự cố định, thêm cổng `scan_en`, `scan_in`, `scan_out`, `test_mode`; reset trong test: `rst_n_eff = rst_n | test_mode` để reset điều khiển được khi shift.
- LEC netlist có scan ↔ netlist gốc với ràng buộc `scan_en = 0, test_mode = 0`.
- `tb_scan.sv`: kiểm chain (shift mẫu 0101…/0011… vào, đọc ra đúng sau N chu kỳ), rồi một chu trình shift–capture–shift.
- `atpg.py`: full-scan → bài toán tổ hợp; liệt kê lỗi stuck-at 0/1 trên mọi chân cell (gộp lỗi tương đương), sinh mẫu ngẫu nhiên + fault dropping, sau đó thử mẫu xác định cho lỗi còn lại. Xuất vector, **fault coverage %**, danh sách lỗi không phát hiện được kèm lý do (vd lỗi trên logic đồng bộ 2 FF).
- Chạy lại một phần vector ATPG trên netlist scan bằng Icarus để xác nhận đáp ứng khớp với dự đoán của Python.

### Ngày 6 — STA trước layout (bước 11)
- Bật WSL2 (cần quyền admin + khởi động lại) → Ubuntu → cài OpenSTA (gói/biên dịch).
- `sta_corners.tcl`: với mỗi corner tt/ss/ff: `read_liberty`, `read_verilog` netlist (cả bản có scan), `read_sdc`, `report_checks -path_delay min_max`, `report_tns/wns`, `report_check_types -max_slew -max_capacitance -max_fanout`, `report_power`.
- Bảng kết quả: WNS/TNS setup và hold theo 3 corner, Fmax ở corner ss. Nếu hold âm ở ff → ghi nhận là bình thường trước CTS hoặc sửa bằng `set_clock_uncertainty`/buffer; nếu setup âm ở ss → điều chỉnh `abc -D` và tổng hợp lại.
- Ghi rõ: STA trước layout dùng wire-load/ước lượng, chưa có parasitic thực.

### Ngày 7 — Cập nhật báo cáo + đóng gói
- LaTeX: thêm chương **"Hoàn thiện luồng front-end ASIC"** (lint/coverage, golden model, SDC, tổng hợp sky130, GLS + LEC, DFT, STA 3 corner); cập nhật bảng 1.2, 5.x, 7.1, 7.2 (xóa giới hạn đã giải quyết), thêm Phụ lục SDC và bảng coverage. Mình sẽ viết sẵn các đoạn `.tex`.
- Cập nhật `summary.json` với SHA256 mới của RTL sau khi sửa lint; chạy lại Vivado (build.tcl) trên máy có Vivado để số LUT/FF/WNS khớp RTL mới.
- Cập nhật `run_sim.bat` hoặc thêm `Makefile` chạy toàn bộ: `lint → sim → cov → syn → lec → gls → dft → sta`.
- Bảng review cuối cùng: cả 11 bước ✅.

---

## 4. Phân công gợi ý

| Người | Việc |
|---|---|
| Ngô Việt Hoàng (lõi A) | Lint + sửa RTL, golden model, coverage, chạy lại Vivado + timesim, báo cáo |
| Trần Đình Khâm | SDC, tổng hợp sky130, LEC/GLS, DFT, STA (đã quen Yosys/netlist từ lõi B) |

## 5. Rủi ro và cách xử lý

| Rủi ro | Xử lý |
|---|---|
| Verilator không dịch được TB có `#delay`/task timing | Dùng `--timing` (Verilator ≥ 5); nếu vẫn lỗi, viết TB coverage rút gọn |
| Không bật được WSL2 (máy trường, không admin) | Dự phòng: `abc ... ; stime -p` của Yosys theo từng liberty (chỉ setup), ghi rõ giới hạn |
| Netlist dùng cell sky130 có `$_DFF_` không map được | Kiểm `stat` sau `dfflibmap`; dùng `-liberty` cho cả FF có reset |
| Sửa lint vô tình đổi hành vi | LEC RTL cũ ↔ RTL mới (Yosys equiv) trước khi chạy lại mọi thứ |
| Fault coverage thấp do logic đồng bộ 2 FF / FSM khó điều khiển | Phân tích, ghi rõ; full-scan thường đạt > 95 % với thiết kế cỡ này |
