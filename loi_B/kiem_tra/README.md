# Kiểm tra chéo lõi B (APB3, Trần Đình Khâm)

Thư mục này chứa minh chứng nhóm **chạy lại** lõi B trên máy Ngô Việt Hoàng ngày 05/12/2026. Mã nguồn lõi B nằm ở thư mục cha [`loi_B/`](../README.md), commit ghi trong [`loi_B/COMMIT.txt`](../COMMIT.txt). Mỗi con số trong chương 6 của báo cáo đều dẫn về một tệp ở đây, trừ các số được ghi rõ là "theo tài liệu tác giả".

## 1. Nguồn và công cụ

- Nguồn: `git archive` commit `f3a7fbc`. SHA-256 của 7 tệp RTL, `syn/run_syn.tcl` và `syn/i2c_master.xdc` nằm ở [SHA256_nguon_loi_B.txt](SHA256_nguon_loi_B.txt). Các tệp này phải trùng với `loi_B/rtl/*.sv` của gói.
- Công cụ: Icarus Verilog 12.0, Yosys 0.71 (YoWASP), Vivado 2023.2. Phiên bản đầy đủ ở [phien_ban_cong_cu.txt](phien_ban_cong_cu.txt).
- **Bản vá cho Icarus 12** ([ic12_workaround.diff](ic12_workaround.diff)): Tác giả chạy lõi B bằng Icarus 14.0; Icarus 12 lỗi khi gặp enum khai báo trong package. Máy chạy lại chỉ có Icarus 12, nên mô phỏng chạy trên một bản sao đã sửa cú pháp:
  - đưa `typedef` của `i2c_pkg` ra phạm vi `$unit`;
  - bỏ tiền tố `i2c_pkg::`;
  - chỉnh vài cấu trúc testbench mà Icarus 12 không hỗ trợ.

  Phần RTL chỉ đổi cách gọi tên kiểu, **không đổi logic**. Yosys và Vivado chạy trên **nguồn gốc chưa sửa**.
- **Đường dẫn trong log:** lần chạy lại làm trong thư mục `D:/I2C_kiem_loi_B/` (gồm `src_goc/` là nguồn gốc, `ic12/` là bản đã vá). `OSS=/d/I2C_kiem_loi_B/tools/oss_shim` là thư mục chứa lệnh bọc gọi Icarus 12 và YoWASP Yosys thay cho OSS CAD Suite mà script của tác giả cần. Log giữ nguyên các đường dẫn này.

## 2. Mô phỏng (Icarus 12)

Tiêu chí PASS khác nhau theo loại bench. Mã thoát 0, hay việc không thấy chữ ERROR, đều không được dùng làm căn cứ duy nhất.

- **Unit test, hồi quy T01–T19 (RTL và netlist), T15 thêm seed:** log có dòng `TEST PASSED`, chạy tới `$finish`, bộ đếm lỗi scoreboard bằng 0 và không có `TEST FAILED|ERROR|TIMEOUT`.
- **8 bench tái hiện lỗi B08–B11 (`log_review/`):** các bench này của tác giả **không in** `TEST PASSED`. Mỗi bench quét nhiều offset thời gian, in trạng thái ở từng offset, rồi in dòng tổng kết số vi phạm. Một bench được tính đạt khi:
  - chạy tới `$finish`;
  - dòng tổng kết báo **0 vi phạm**, ví dụ `violating offsets: 0` hoặc `offsets with orphan/P2 violation: 0`. Với `tb_orphan`, mọi dòng `RESULT` đều có `orphan_cycles=0 P1_viol=0 P2_viol=0`;
  - trạng thái in ra ở mọi offset đúng kỳ vọng ghi trong [mo_phong/review.txt](mo_phong/review.txt). Ví dụ: `tb_missed_start` 41/41 offset báo AL ngay và không kéo SDA; `tb_busy_enfall` 16/16 offset có BUSY = 0 và lệnh phát lại được nhận.

| Hạng mục | Kết quả chạy lại | Tệp |
|---|---|---|
| 5 unit test (sync_filter, bit_ctrl, byte_ctrl, regs_apb, top) | 5/5 PASS; 43 / 148 / 40 / 199 / 25 phép kiểm | [mo_phong/unit.txt](mo_phong/unit.txt), [log](mo_phong/log_unit/) |
| 8 bench tái hiện lỗi B08–B11 | 8/8 đạt theo tiêu chí quét offset ở trên (0 vi phạm, trạng thái từng offset đúng kỳ vọng) | [mo_phong/review.txt](mo_phong/review.txt), [log](mo_phong/log_review/) |
| Hồi quy T01–T19 trên RTL | 19/19 PASS; số phép kiểm và số byte khớp 19/19 với `05_results.md` của tác giả | [mo_phong/tom_tat_rtl.txt](mo_phong/tom_tat_rtl.txt), [log](mo_phong/log_rtl/) |
| Hồi quy T01–T19 trên netlist Yosys | 19/19 PASS (T16: 147 phép kiểm, đúng ghi chú của tác giả) | [mo_phong/tom_tat_netlist.txt](mo_phong/tom_tat_netlist.txt), [log](mo_phong/log_netlist/) |
| T15 thêm seed 7 (N = 500) và seed 12345 | xem mục 2.1 | [t15_seed7_N500.log](mo_phong/t15_seed7_N500.log), [t15_seed12345.log](mo_phong/t15_seed12345.log) |
| Định thời bus đo từ mô phỏng | Sm và Fm đạt ngưỡng UM10204; biên tHIGH ở Sm chỉ khoảng 0,1 µs | [mo_phong/dinh_thoi_rtl.md](mo_phong/dinh_thoi_rtl.md) |
| Mutant: rút ngắn tHD;STA | T03 báo **FAIL**, tức testbench bắt được lỗi này | [mo_phong/mutant_tHDSTA_t03.log](mo_phong/mutant_tHDSTA_t03.log) |
| Tổng hợp Yosys (`syn/synth.ys` gốc) | 133 FF, 313 LUT, 0 latch | [mo_phong/yosys.txt](mo_phong/yosys.txt) |

### 2.1 T15 với seed khác

Hai seed chạy trên cùng ảnh mô phỏng RTL của T15 (`vvp -n sim/out/icarus/tb_top.vvp +TEST=t15_random_regression +SEED=… [+N=…]`). Mặc định của tác giả là seed 1, N = 200 (12147 phép kiểm, 2710 byte).

| Seed | Giao dịch | Phép kiểm scoreboard | Byte so sánh | Lỗi timing / giao thức | Phân bố |
|---|---|---|---|---|---|
| 7 (N = 500) | 500 (171 Sr) | **31243**, 0 lỗi | 6858 | 0 / 0 | ghi 230 (21 NACK), đọc ngẫu nhiên 171, đọc hiện hành 46, slave vắng 53, có stretch 101 |
| 12345 (N = 200) | 200 (74 Sr) | **12454**, 0 lỗi | 2766 | 0 / 0 | ghi 92 (10 NACK), đọc ngẫu nhiên 74, đọc hiện hành 12, slave vắng 22, có stretch 42 |

Cả hai log có dòng `TEST PASSED`.

## 3. Vivado 2023.2 (OOC, xc7a35tcpg236-1, PCLK 100 MHz)

Script [vivado/run_vivado_ooc_route.tcl](vivado/run_vivado_ooc_route.tcl) gọi nguyên `syn/run_syn.tcl` của tác giả, rồi chạy thêm opt, place, phys_opt và route ở chế độ out-of-context. Tóm tắt nằm ở [vivado/tom_tat_vivado.txt](vivado/tom_tat_vivado.txt), log đầy đủ ở [vivado/vivado_build.log](vivado/vivado_build.log), report ở [vivado/reports/](vivado/reports/).

| Chỉ số | Sau tổng hợp | Sau route |
|---|---|---|
| Slice LUT | 264 | 261 |
| Flip-flop | 135 | 135 |
| WNS / WHS | +3,981 ns / – | **+3,430 ns / +0,144 ns** |
| Fmax ước lượng `1000/(10 − WNS)` | – | khoảng 152 MHz |
| Công suất (vector-less) | 0,070 W | 0,070 W |

- DRC có 1 cảnh báo CFGBVS-1. Cảnh báo này không áp dụng cho build OOC.
- Methodology có 28 cảnh báo TIMING-18, do OOC chưa có input/output delay cho cổng APB và I2C.
- Log có 0 ERROR và 0 CRITICAL WARNING.
- Đây **không** phải build bitstream: lõi B chưa có top gắn chân board.

## 4. Thí nghiệm giới hạn R01–R03, R05 (`thi_nghiem/`)

Các testbench nhỏ này do nhóm viết khi kiểm tra chéo. Chúng chạy trên RTL bản Icarus 12 (`ic12`), không phải một phần của bộ test của tác giả.

| Tệp | Kịch bản | Kết quả trong log |
|---|---|---|
| [tb_foreign.sv](thi_nghiem/tb_foreign.sv) / [log](thi_nghiem/tb_foreign.log) | Master khác chiếm bus. Phần mềm tắt rồi bật EN, sau đó ra lệnh START | BUSY về 0 sau khi tắt EN. Lệnh được nhận, lõi kéo SDA khi SCL đang thấp và tự đặt owner = 1 (**R01**) |
| [tb_small.sv](thi_nghiem/tb_small.sv) / [log](thi_nghiem/tb_small.log) | Quét PRER = 0…10 | PRER ≤ 2: START báo AL; PRER = 1–2: BUSY kẹt ở 1 sau STOP (**R02**). PRER ≥ 3 bình thường |
| [tb_abort.sv](thi_nghiem/tb_abort.sv) / [log](thi_nghiem/tb_abort.log) | Ghi EN = 0 ngay sau cạnh xuống của SCL | Xung SCL thấp ngắn nhất trên bus là 30 ns (**R03**) |
| [tb_exp.sv](thi_nghiem/tb_exp.sv) / [log](thi_nghiem/tb_exp.log) | Đo định thời ở PRER = 199 và 49 (đơn vị in ra là ps) | PRER = 199: tHIGH = 4,10 µs so với ngưỡng 4,0 µs (**R05**) |

## 5. Phần chưa tái lập

Máy chạy lại không có Verilator, nên các mục sau chỉ được ghi là **theo tài liệu tác giả**:
- lint;
- SVA chạy bằng Verilator;
- functional coverage 110/110 bin;
- line coverage 94,3 %.

Commit `f3a7fbc` chưa đưa log của các mục này vào repo.

## 6. Cách chạy lại

```text
1. git archive f3a7fbc -> src_goc/ ; kiểm SHA-256 với SHA256_nguon_loi_B.txt
2. Sao src_goc/ thành ic12/, áp ic12_workaround.diff (chỉ cần nếu dùng Icarus 12)
3. Trong ic12/: bash sim/run_unit.sh ; bash sim/run_review_regress.sh ; bash sim/run_icarus.sh
4. Netlist: bash syn/run_syn.sh ; bash sim/run_icarus.sh -g
5. T15 seed khác: vvp -n sim/out/icarus/tb_top.vvp +TEST=t15_random_regression +SEED=7 +N=500
6. Vivado: vivado -mode batch -source run_vivado_ooc_route.tcl  (đặt trong một bản sao, cạnh rtl/ và syn/; report ghi vào syn/reports/ của bản sao, rồi chép vào vivado/reports/ ở đây)
```
