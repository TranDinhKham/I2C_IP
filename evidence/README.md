# Minh chứng (evidence/)

Thư mục này chứa log, VCD, report Vivado và bitstream của các lượt chạy được dùng trong báo cáo. Tên tệp bắt đầu bằng mã lượt công việc của nhóm:

| Tiền tố | Lượt chạy | Ngày |
|---|---|---|
| `X016-final-20261205-150222-*` | Hồi quy cuối của lõi A bằng `sim/verify_x016.py`: 3 seed, board, probe, negative control, formal | 05/12/2026 |
| `X016-xsim-20261205_150223-*` | Mô phỏng top Basys 3 bằng Vivado XSim (`sim/run_board_xsim.py`) | 05/12/2026 |
| `C003-*` | Cài lỗi vào RTL (mutation) và đo timing độc lập từ VCD | 05/12/2026 |
| `C011-*` | Testbench top chế độ thanh ghi `basys3_top_reg` (R1–R6) | 05/12/2026 |
| `X009-*` | Build Vivado 2023.2: tổng hợp, place & route, timing, bitstream | 04/12/2026 |

Mỗi lượt có một tệp `*-summary.json` liệt kê mọi lệnh đã chạy, mã thoát, kết quả và SHA-256 của mã nguồn lúc chạy. `*-runs.json` là bản tách riêng mục `runs` của summary, nội dung giống hệt.

**Lưu ý khi đọc log:** nhiều log **cố ý FAIL**. Đó là các negative control và RTL cài lỗi: phải FAIL thì mới chứng minh testbench bắt được lỗi. Vì vậy grep thấy `FAIL`, `FATAL` hay `ERROR` trong các tệp ở cột "Phải FAIL" bên dưới là đúng mong đợi.

## X016-final: hồi quy cuối lõi A

| Tệp (bỏ tiền tố `X016-final-20261205-150222-`) | Nội dung | Kết quả mong đợi |
|---|---|---|
| `ip-seed-1.log`, `ip-seed-42.log`, `ip-seed-2026.log` | Testbench lõi T1–T21, 3 seed | PASS: 2067 / 2060 / 2054 phép kiểm, mỗi seed 148 giao dịch, SVA 0 |
| `ip-seed-1.vcd` | Dạng sóng seed 1, dùng cho hình 4.3–4.7 của báo cáo và cho `C003-vcd-timing` | — |
| `ip-seed-42.vcd`, `ip-seed-2026.vcd` | Dạng sóng hai seed còn lại | — |
| `board.log`, `board.vcd` | Testbench top Basys 3 (B1–B4) trên Icarus | PASS: 10 phép kiểm |
| `param.log`, `stretch.log` (+ `.vcd`), `reset.log` (+ `.vcd`) | Probe tham số QDIV, clock stretching dài, reset giữa giao dịch | PASS (`PARAM_FUNCTIONAL_PROBE_PASSED`, `STRETCH_PROBE_PASSED` 240 phép kiểm, `RESET_PROBE_PASSED`) |
| `timing-good.log` | Monitor timing M1 chạy trên dạng sóng đúng | PASS (`TIMING_GOOD_CONTROL_PASSED`) |
| `negative-timing-period/setup/hold/vd_dat/vd_ack.log` | Cố ý làm sai từng thông số thời gian để kiểm monitor M1 | **Phải FAIL** đúng thông số bị làm sai |
| `negative-payload.log`, `negative-x.log`, `negative-z.log`, `negative-read-ack.log`, `negative-final-nack.log` | Cài lỗi dữ liệu, X/Z, ACK đọc, NACK byte ghi cuối vào mô hình | **Phải FAIL** |
| `invalid-*.log` | Tham số sai (tần số 0 hoặc âm, QDIV = 0, tràn mẫu số) | **Phải FAIL** với `I2C_CONFIG_REJECTED` |
| `formal-q1.log`, `formal-q2.log` | Yosys k-induction, 15 assertion A1–A15 ở QDIV 1 và 2 | Chứng minh được (`SUCCESS`) |
| `icarus-version.log`, `yosys-version.log` | Phiên bản công cụ | — |
| `*-compile.log` | Log biên dịch từng bench; rỗng nghĩa là biên dịch không có cảnh báo. Với `invalid-*` thì log biên dịch trùng log chạy | — |
| `summary.json` | Tổng hợp, có dòng `"result": "X016_REGRESSION_PASSED"` | — |

## X016-xsim: board trên Vivado XSim

| Tệp (bỏ tiền tố `X016-xsim-20261205_150223-`) | Nội dung |
|---|---|
| `rtl-xvlog.log`, `rtl-xelab.log`, `rtl-xsim.log` | Biên dịch, elaborate, chạy; debounce 10 ms thật như bitstream. PASS: 17 phép kiểm, 3 giao dịch, SVA 0 |
| `rtl-board.vcd`, `rtl-board.wdb` | Dạng sóng; `.wdb` mở bằng Vivado |
| `summary.json` | Tổng hợp lượt chạy |

`xsim-latest.json` chỉ tới summary của lượt XSim mới nhất; `sim/open_board_xsim.py` đọc tệp này để mở lại GUI.

## C003: cài lỗi RTL và đo timing từ VCD

| Tệp (bỏ tiền tố `C003-mutants-20261205-150321-`) | Nội dung | Kết quả mong đợi |
|---|---|---|
| `good-seed-99.log` | RTL gốc, seed 99 | PASS: 2060 phép kiểm |
| `mut-late-data.log` | RTL cài lỗi: kéo SCL xuống sớm một pha, SDA đổi 5 µs sau cạnh xuống SCL (vi phạm tVD;DAT) | **Phải FAIL** |
| `mut-fast-clk.log` | RTL cài lỗi: chia cho 5 thay vì 4, chu kỳ SCL 8 µs (nhanh hơn 100 kHz) | **Phải FAIL** |
| `mut-final-nack-tb-truoc-X016.log` | RTL bỏ qua NACK ở byte ghi cuối, chạy với testbench **cũ** (chưa có T21, tệp `sim/mutants/tb_i2c_master_truoc_X016.sv`) | PASS (2054 phép kiểm), tức là lỗi **lọt** testbench cũ |
| `mut-final-nack-tb-X016.log` | Cùng RTL lỗi đó, chạy với testbench hiện tại | **Phải FAIL**, T21 bắt được |
| `summary.json` | Tổng hợp | — |

`C003-vcd-timing-20261205-150222.txt` là kết quả `sim/vcd_timing.py` đo lại thời gian bus trực tiếp từ `X016-final-…-ip-seed-1.vcd`, độc lập với monitor trong testbench.

## X009: build Vivado

| Tệp (bỏ tiền tố `X009-`) | Nội dung |
|---|---|
| `post_route_utilization.rpt`, `post_route_util_hier.rpt` | Tài nguyên top `basys3_top` sau route: 93 LUT / 85 FF |
| `post_route_timing.rpt` | Timing sau route ở 100 MHz: WNS +5,262 ns, WHS +0,174 ns |
| `post_route_drc.rpt`, `post_route_methodology.rpt`, `post_route_clock_interaction.rpt`, `post_route_io.rpt`, `post_route_power.rpt` | DRC 0, methodology, clock, I/O, công suất |
| `post_synth_utilization.rpt`, `post_synth_timing.rpt` | Sau tổng hợp |
| `ip_utilization.rpt`, `ip_timing.rpt`, `ip_fmax.txt` | Riêng lõi (out-of-context): 89 LUT / 76 FF, WNS +5,367 ns, Fmax ước lượng 215,8 MHz sau tổng hợp |
| `basys3_top.bit` | Bitstream cho Basys 3 |
| `basys3_top_routed.dcp`, `basys3_top_timesim.v`, `basys3_top_timesim.sdf` | Checkpoint sau route và netlist + SDF cho mô phỏng có trễ |
| `summary.json` | Tổng hợp lượt build, có SHA-256 nguồn |

## C011: top chế độ thanh ghi

`C011-board-reg-20261205.log`: testbench `tb/tb_basys3_top_reg.sv` chạy trên Icarus Verilog 12.0 với nguồn của commit `13a7936`, cùng lệnh biên dịch như `sim/run_sim.bat reg` (`iverilog -g2012 -Wall -DI2C_ASSERT`, biên dịch không có cảnh báo). Kết quả `BOARD REG TEST PASSED (36 kiem tra)`, SVA 0 vi phạm, không có dòng ERROR/FAILED/TIMEOUT. Testbench chỉ in tên từng ca R1–R6 và dòng tổng kết; từng phép kiểm nằm trong mã testbench.

## fig/

`T003-T9.png`, `T003-T12.png`, `X004-board-B1-B4.png`: hình dạng sóng vẽ từ VCD của các lượt trước, dùng trong `doc/hinh_dang_song_va_anh_xa_test.md`.

## Đối chiếu nguồn với minh chứng

Các summary ghi SHA-256 mã nguồn lúc chạy. RTL (`rtl/i2c_master.v`, `rtl/i2c_master_sva.sv`), mô hình slave, top một byte và script formal hiện vẫn trùng từng byte. Sau lượt X016, ngày 05/12/2026 có một số tệp được sửa (commit `ea3e717` của Trần Đình Khâm): `tb/tb_i2c_master.sv` và `tb/tb_basys3_top.sv` chỉ dời khai báo cho Icarus 13+ và thêm đường dẫn VCD, theo ghi chú commit không đổi logic; `sim/verify_x016.py`, `sim/run_board_xsim.py`, `fpga/build.tcl` thêm tuỳ chọn đường dẫn và top thứ hai. Vì vậy hash của 5 tệp này không còn khớp summary. Kết quả chạy lại sau khi sửa ghi trong README gốc, mục "Ghi chú về minh chứng"; lượt chạy lại đó chưa có log trong thư mục này.
