# Thiết kế và kiểm chứng lõi IP I2C Master trên FPGA sử dụng Verilog/SystemVerilog

**Môn:** Thiết kế vi mạch số và lõi IP
**Nhóm 11:** Ngô Việt Hoàng (23200086), Trần Đình Khâm (23200044)

## Đọc gói nộp này

| Mục | Ở đâu |
|---|---|
| Báo cáo (bản in) | `Nhom11_BaoCao_I2C_Master_IP.pdf`; nguồn Markdown [doc/bao_cao_do_an.md](doc/bao_cao_do_an.md) |
| **Lõi A**: lõi chính, Verilog, giao diện lệnh trực tiếp, có luồng FPGA đến bitstream (Ngô Việt Hoàng) | thư mục gốc: `rtl/ tb/ sim/ formal/ fpga/ doc/ evidence/`; báo cáo chương 3–5; luồng ASIC front-end Sky130 (`asic/`) ở chương 6 |
| **Lõi B**: lõi mở rộng, SystemVerilog, giao tiếp APB3, Fast-mode, phát hiện mất phân xử (Trần Đình Khâm) | [loi_B/](loi_B/README.md) (snapshot repo của tác giả, commit ở [loi_B/COMMIT.txt](loi_B/COMMIT.txt)); báo cáo chương 7 |
| Minh chứng lõi A (log, VCD, report Vivado, bitstream): tệp nào chứng minh gì, log nào cố ý FAIL | [evidence/README.md](evidence/README.md) |
| Minh chứng nhóm chạy lại lõi B (mô phỏng, netlist, Vivado, thí nghiệm giới hạn) | [loi_B/kiem_tra/](loi_B/kiem_tra/README.md) |

Phần còn lại của README này mô tả lõi A. Lõi B có README riêng trong `loi_B/`.

## Lõi A

Lõi A thiết kế lõi IP I2C Master ở mức RTL bằng Verilog/SystemVerilog và triển khai trên FPGA. IP hỗ trợ các chức năng giao tiếp cơ bản: START/STOP, Read/Write, địa chỉ 7-bit và xử lý ACK/NACK. Thiết kế được mô phỏng, kiểm chứng bằng testbench và tổng hợp để đánh giá hoạt động, tài nguyên phần cứng và khả năng triển khai trên FPGA.

## Tính năng

- Single master, địa chỉ 7 bit, Standard-mode 100 kHz từ clock hệ thống 100 MHz (tham số `SYS_CLK_HZ`, `I2C_HZ`).
- START, STOP, repeated START; ghi/đọc 1–255 byte mỗi giao dịch.
- Chế độ thanh ghi (`use_reg`): gửi địa chỉ thanh ghi trước dữ liệu, đọc thanh ghi bằng repeated START (kiểu EEPROM, cảm biến).
- Xử lý ACK/NACK: slave NACK thì bật `ack_err` và phát STOP; khi đọc, master NACK byte cuối.
- Clock stretching: slave giữ SCL thấp thì master chờ.
- Chân open-drain (`scl_oe`/`sda_oe`), đồng bộ 2 flip-flop cho SCL/SDA đọc về.

Mỗi bit SCL chia 4 quarter (QDIV = 100 MHz / 100 kHz / 4 = 250 chu kỳ): thả SCL ở cuối Q0, lấy mẫu SDA ở cuối Q1, kéo SCL ở cuối Q2, đổi SDA ở cuối Q3. FSM có 10 trạng thái: IDLE, START, ADDR, ADDR_ACK, WRITE, WRITE_ACK, READ, READ_ACK, STOP, RESTART. Chi tiết trong [đặc tả](doc/spec.md).

## Kết quả chính

| Hạng mục | Kết quả | Minh chứng |
|---|---|---|
| RTL | `rtl/i2c_master.v`, SHA256 `f7b87e1f2a0895a5e3f800bac042dbb6dd7804eefcb7e49b5656235f5a25ce74` | |
| Hồi quy IP, T1–T21 | Seed 1/42/2026: **2067/2060/2054 phép kiểm** PASS, mỗi seed 148 giao dịch, SVA 0 | [seed 1](evidence/X016-final-20261205-150222-ip-seed-1.log), [seed 42](evidence/X016-final-20261205-150222-ip-seed-42.log), [seed 2026](evidence/X016-final-20261205-150222-ip-seed-2026.log) |
| Timing bus (UM10204 Standard-mode) | 11 thông số đạt: tLOW 5,00 µs, tHIGH 5,01 µs, chu kỳ SCL 10,01 µs, tSU;DAT 2,5 µs, tVD;DAT 2,5 µs… | [log seed 1](evidence/X016-final-20261205-150222-ip-seed-1.log), dòng `M1_TIMING`; đo độc lập từ VCD: [vcd-timing](evidence/C003-vcd-timing-20261205-150222.txt) |
| Board Icarus (B1–B4) | 10 phép kiểm PASS | [log](evidence/X016-final-20261205-150222-board.log) |
| Board Vivado XSim (debounce 10 ms) | 17 phép kiểm, 3 giao dịch PASS, SVA 0 | [summary](evidence/X016-xsim-20261205_150223-summary.json) |
| Board chế độ thanh ghi, Icarus (R1–R6, top thứ hai `basys3_top_reg`) | 36 phép kiểm PASS, SVA 0: ghi 8 byte, đọc 8 byte có đúng 1 repeated START, NACK, phục hồi sau lỗi | [log](evidence/C011-board-reg-20261205.log); chạy bằng `sim\run_sim.bat reg`, cũng có trong `verify_x016.py` |
| Formal (Yosys k-induction) | 15 assertion A1–A15 chứng minh ở QDIV 1 và 2 | [q1](evidence/X016-final-20261205-150222-formal-q1.log), [q2](evidence/X016-final-20261205-150222-formal-q2.log) |
| Negative control | 16 control cài lỗi, tất cả bị bắt đúng mục tiêu | [summary](evidence/X016-final-20261205-150222-summary.json) |
| RTL cài lỗi (mutation) | 3 mutant một dòng đều bị bắt; lỗi "bỏ NACK byte ghi cuối" lọt testbench cũ, bị T21 bắt | [summary](evidence/C003-mutants-20261205-150321-summary.json) |
| Vivado 2023.2, xc7a35tcpg236-1 | Lõi (OOC) **89 LUT / 76 FF**; top một byte `basys3_top` sau route **93 LUT / 85 FF** (0,45 % LUT); WNS **+5,262 ns**, WHS **+0,174 ns**, DRC 0 | [timing](evidence/X009-post_route_timing.rpt), [utilization](evidence/X009-post_route_utilization.rpt), [summary](evidence/X009-summary.json) |
| Bitstream (top một byte) | `evidence/X009-basys3_top.bit`, SHA256 `161f2271…0ffdc` | |
| Top chế độ thanh ghi, ước lượng Yosys | 269 LUT / 231 FF (thêm 2 bộ chống dội, bộ đệm 8 byte); **chưa build Vivado** | [yosys_top_reg_stat.rpt](fpga/yosys_top_reg_stat.rpt) |

**Giới hạn:** chưa nạp và đo trên board thật; top chế độ thanh ghi mới có mô phỏng và ước lượng Yosys, chưa có bitstream; mô phỏng sau route có trễ (SDF) chưa hoàn tất; không có timeout cho clock stretching, không có bus recovery, không hỗ trợ multi-master/arbitration và địa chỉ 10 bit (APB3, Fast-mode và phát hiện mất phân xử có ở lõi B). Timing bus đo trên mô hình số với pull-up lý tưởng. Danh sách đầy đủ ở [đặc tả §7.3](doc/spec.md).

## Demo chế độ thanh ghi (top thứ hai)

Top một byte `basys3_top` gắn cứng `use_reg = 0`, `nbytes = 1`. Với EEPROM thật, lệnh "ghi" một byte ở chế độ đó chỉ đặt con trỏ địa chỉ chứ không lưu dữ liệu, nên không demo được cảnh ghi rồi đọc lại. Top thứ hai `fpga/basys3_top_reg.v` dùng chế độ thanh ghi và nhiều byte, đúng các tính năng chính của lõi. Top một byte giữ nguyên làm mốc hồi quy và là top của bitstream X009.

| Tín hiệu board | Vai trò |
|---|---|
| SW[15] | 0 = ghi, 1 = đọc (cho BTNC) |
| SW[14:8] | Địa chỉ slave 7 bit |
| SW[7:0] | Byte cần ghi; địa chỉ thanh ghi khi nhấn BTNL |
| SW[2:0] | Chọn byte hiển thị trong bộ đệm 8 byte đọc về |
| BTNL | Chốt địa chỉ thanh ghi = SW[7:0] |
| BTNC | SW15 = 0: ghi 1 byte SW[7:0] vào thanh ghi đã chốt. SW15 = 1: đọc 8 byte liên tiếp (có repeated START) |
| BTNR | Ghi 8 byte mẫu SW[7:0], SW[7:0]+1, …, +7 bắt đầu từ thanh ghi đã chốt |
| BTNU | Reset |
| LED[7:0] | Byte thứ SW[2:0] của bộ đệm |
| LED12 / LED13 / LED14 / LED15 | Bộ đệm hợp lệ / busy / đã xong / lỗi NACK |

Ví dụ với EEPROM 24C02 (chân A2..A0 nối đất → địa chỉ 0x50), SCL/SDA nối Pmod JA1/JA2 và điện trở kéo lên 4,7 kΩ:
1. SW[7:0] = `0x10`, nhấn **BTNL**: chốt thanh ghi 0x10.
2. SW = `0x50A0` (ghi, địa chỉ 0x50, byte A0), nhấn **BTNR**: ghi A0..A7 vào 0x10..0x17.
3. Gạt SW15 = 1, nhấn **BTNC**: đọc 8 byte, LED12 sáng. Gạt SW[2:0] từ 0 đến 7 để xem A0..A7.
4. Gạt SW15 = 0, SW[7:0] = `0x3C`, nhấn **BTNC**: ghi 1 byte 3C vào 0x10.

Lưu ý với EEPROM thật: 24C02 ghi theo trang 8 byte, nên thanh ghi bắt đầu của BTNR nên chia hết cho 8 (byte vượt trang sẽ quay về đầu trang). Sau mỗi lần ghi, EEPROM cần khoảng 5 ms để ghi xong; nhấn nút bằng tay luôn chậm hơn thế.

Build: `vivado -mode batch -source fpga/build.tcl -tclargs reg` (đọc thêm `fpga/basys3_reg.xdc` cho BTNL/BTNR), kết quả trong `fpga/build_reg/`.

## Cấu trúc thư mục

```
rtl/      i2c_master.v            lõi IP (tổng hợp được)
          i2c_master_sva.sv       15 assertion SVA, gắn vào IP khi định nghĩa I2C_ASSERT
formal/   i2c_formal.ys           chứng minh hình thức 15 assertion bằng Yosys
fpga/     basys3_top.v            top demo Basys 3 một byte (SW, nút, LED, Pmod), top của bitstream X009
          basys3_top_reg.v        top demo thứ hai: chế độ thanh ghi, ghi/đọc 8 byte
          debounce.v, basys3.xdc  chống dội phím; gán chân và ràng buộc
          basys3_reg.xdc          ràng buộc bổ sung cho top chế độ thanh ghi (BTNL, BTNR)
          build.tcl               Vivado non-project: tổng hợp → route → bitstream (thêm "-tclargs reg" cho top thứ hai)
          yosys_estimate.ys       ước lượng tài nguyên bằng Yosys (lõi, hai top)
tb/       tb_i2c_master.sv        testbench T1–T21 + monitor timing bus
          i2c_slave_model.sv      mô hình slave (1 thanh ghi hoặc EEPROM 24C02)
          tb_i2c_param.sv, tb_i2c_stretch.sv, tb_i2c_reset.sv, tb_i2c_timing_control.sv
          tb_basys3_top.sv        board Icarus; tb_board_xsim.sv board Vivado XSim
          tb_basys3_top_reg.sv    board Icarus cho top chế độ thanh ghi (R1–R6)
sim/      verify_x016.py          hồi quy đầy đủ (IP, board, probe, control, formal)
          run_board_xsim.py       board XSim; open_board_xsim.bat mở GUI
          run_mutants.py          3 RTL cài lỗi; mutants/ chứa testbench trước T21
          vcd_timing.py           đo timing độc lập từ VCD
          run_sim.bat, plot_vcd.py, plot_board_vcd.py
doc/      spec.md                 đặc tả, FSM, thông số thời gian, yêu cầu
          bao_cao_do_an.md        báo cáo đồ án (cả hai lõi)
          xuat_latex.py           sinh doc/latex/bao_cao.tex từ báo cáo markdown và biên dịch XeLaTeX ra PDF nộp
          latex/                  mã LaTeX của báo cáo (sinh tự động, biên dịch được trong thư mục này)
          ve_so_do.py             vẽ hai sơ đồ kiến trúc, FSM vào doc/fig/
          ve_hinh_bao_cao.py      vẽ các hình minh hoạ vào doc/hinh/
          fig/, hinh/             hình của báo cáo (hinh/ gồm cả ảnh chụp GTKWave, Vivado)
          sva.md, hinh_dang_song_va_anh_xa_test.md, ra_soat_timing_xdc.md, resource_estimate.md, mo_phong_board_vivado_xsim.md
          noi_bo/                 ghi chép nội bộ khi làm đồ án (kế hoạch, hướng dẫn, tự phản biện)
evidence/ log, VCD, report Vivado, bitstream của các lượt chạy hiện tại; README.md là chỉ mục; fig/ hình dạng sóng
loi_B/    lõi B theo commit f3a7fbc của tác giả (rtl/ tb/ sim/ syn/ doc/; tài liệu có chỉnh nhẹ, xem COMMIT.txt)
          kiem_tra/               minh chứng nhóm chạy lại lõi B
```

## Chạy lại

Cần Icarus Verilog 12 trở lên (đã chạy với 12 và 14), Yosys (bản `yowasp-yosys` qua pip, hoặc `yosys` của OSS CAD Suite), Python 3; board XSim cần Vivado 2023.2.

Mô phỏng nhanh từng testbench (Windows, trong thư mục `sim/`): `run_sim.bat` (IP T1–T21), `run_sim.bat board` (top một byte), `run_sim.bat reg` (top chế độ thanh ghi); thêm `wave` sau tên chế độ để mở GTKWave, ví dụ `run_sim.bat ip wave`. Script ghi `.vvp` và VCD vào `sim/sim_out/`. Khi tự gọi `vvp` không qua script, testbench ghi VCD vào thư mục đang chạy, đổi chỗ bằng `+VCD=<đường dẫn>`.

Biến môi trường (không bắt buộc):

| Biến | Dùng cho | Nếu không đặt |
|---|---|---|
| `IVERILOG_BIN` | thư mục chứa `iverilog`, `vvp` | `C:/iverilog/bin`, nếu không có thì tìm trong `PATH` |
| `YOSYS` | đường dẫn `yowasp-yosys` hoặc `yosys` | bản pip trong `%APPDATA%`, nếu không có thì tìm trong `PATH` |
| `VIVADO_BIN` | thư mục `bin` của Vivado | `C:/Xilinx/Vivado/2023.2/bin` |
| `I2C_WORK_ROOT` | nơi tạo thư mục chạy tạm của các script | `D:/` nếu có ổ D, nếu không thì thư mục tạm của hệ thống |
| `I2C_FONT` | font TrueType cho `plot_vcd.py`, `plot_board_vcd.py` | Arial, DejaVu Sans, rồi font mặc định của Pillow |

Vivado nên chạy ở đường dẫn ASCII, không dấu. `run_board_xsim.py` và `open_board_xsim.py` gọi Vivado qua `cmd.exe` nên chỉ chạy trên Windows; các script còn lại chạy được trên Linux/macOS.

```powershell
py -I sim/verify_x016.py
```

Chép nguồn sang thư mục `<I2C_WORK_ROOT>/i2c_check_X016_<thời điểm>`, chạy toàn bộ hồi quy (gồm cả board chế độ thanh ghi) và ghi `evidence/X016-final-<thời điểm>-*`. Đạt khi summary có `X016_REGRESSION_PASSED`.

```powershell
py -I sim/run_board_xsim.py
```

Board XSim; ghi `evidence/X016-xsim-<thời điểm>-*` và cập nhật `evidence/xsim-latest.json`. Sau đó `sim\open_board_xsim.bat` mở XSim tương tác, dừng sau kịch bản B1 ở 12 ms ([hướng dẫn](doc/mo_phong_board_vivado_xsim.md)).

```powershell
py -I sim/run_mutants.py
```

Chạy 3 RTL cài lỗi và testbench cũ, ghi `evidence/C003-mutants-<thời điểm>-*`.

Build Vivado (trên bản sao ở đường dẫn ASCII): `vivado -mode batch -source fpga/build.tcl`, kết quả trong `fpga/build/`. Top chế độ thanh ghi: thêm `-tclargs reg`, kết quả trong `fpga/build_reg/`.

**Quy tắc đạt:** testbench kết thúc bằng `$finish`, nên mã thoát 0 chưa đủ. Một lượt đạt khi có dòng `ALL TESTS PASSED` / `BOARD TEST PASSED` / `BOARD REG TEST PASSED`, mã thoát 0, không có dòng ERROR/FAILED/TIMEOUT và SVA 0 vi phạm. Log của negative control có FAILED là kết quả chủ ý.

## Ghi chú về minh chứng

- Log hồi quy, XSim và mutation trong `evidence/` được tạo lại từ chính thư mục repo này ngày 05/12/2026 trên cùng RTL.
- **Sửa testbench sau lượt X016 (05/12/2026):** trong `tb/tb_i2c_master.sv` và `sim/mutants/tb_i2c_master_truoc_X016.sv`, khối T17–T20 dùng `wbuf`, `rbuf`, `n_taken`, `n_valid` trước khi khai báo; Icarus 12 bỏ qua nhưng Icarus 13 trở lên báo lỗi biên dịch. Khối này được chuyển xuống sau phần khai báo, đổi tên biến `x007_*`/`x016_*` thành tên có nghĩa và định dạng lại, **không đổi logic kiểm tra**. RTL không đổi. Chạy lại toàn bộ `verify_x016.py` trên Icarus 14.0 và Yosys 0.71 (OSS CAD Suite): `X016_REGRESSION_PASSED`; seed 1/42/2026 vẫn đúng **2067/2060/2054 phép kiểm**, SVA 0; board một byte 10/10, board chế độ thanh ghi 36/36; 16 negative control bị bắt đúng mục tiêu; formal q1/q2 chứng minh được. `run_mutants.py`: `MUTANTS_AS_EXPECTED`. Log trong `evidence/` vẫn là của lượt X016 trước khi sửa (không thêm log mới để giữ repo gọn); board XSim không chạy lại vì máy này không có Vivado.
- Report, bitstream, netlist của Vivado là kết quả build X009 (04/12/2026), giữ nguyên nội dung. Trong `X009-summary.json`, đường dẫn cài đặt Vivado cục bộ được thay bằng `<VIVADO_DIR>`.
- Các mã T###, X###, C### là mã lượt công việc trong quá trình làm đồ án (xem bảng dưới). Tài liệu có nhắc tới các mốc lịch sử (T001, T005, T004…) thuộc nguồn trước bản sửa X007; minh chứng của các mốc đó không nằm trong repo này.

## Bảng mã lượt công việc

Tên file trong `evidence/` và nhiều chỗ trong tài liệu có tiền tố là mã lượt. Chỉ cần nhớ ba mã đầu; các mã còn lại là mốc lịch sử.

| Mã | Nghĩa | Ở đâu |
|---|---|---|
| **X016** | Lượt hồi quy cuối, 05/12/2026: 3 seed T1–T21, board, probe, negative control, formal; và lượt board Vivado XSim | `evidence/X016-final-*`, `evidence/X016-xsim-*`, `sim/verify_x016.py` |
| **X009** | Build Vivado 2023.2, 04/12/2026: report tài nguyên/timing, bitstream, netlist, SDF của top một byte | `evidence/X009-*` |
| **C003** | Lượt RTL cài lỗi (mutation) và đo timing độc lập từ VCD, 05/12/2026 | `evidence/C003-*`, `sim/run_mutants.py` |
| X007 | Đợt sửa hợp đồng tham số/reset và thêm T17–T20 (ma trận độ dài, NACK, SCL bị giữ) | `doc/spec.md` §1.1, `doc/sva.md` §7 |
| X010 | Lượt board Vivado XSim đầu tiên, 04/12/2026 | `doc/mo_phong_board_vivado_xsim.md` |
| T003, X004 | Hình sóng T9/T12 và B1–B4 vẽ từ VCD lịch sử | `evidence/fig/` |
| T001, T004, T005, T009, X003, X006 | Mốc lịch sử trên nguồn trước X007; minh chứng không nằm trong repo | nhắc trong `doc/` |
