# Thiết kế và kiểm chứng lõi IP I2C Master trên FPGA sử dụng Verilog/SystemVerilog

**Môn:** Thiết kế vi mạch số và lõi IP · **GVHD:** Bùi An Đông · **HK1, năm học 2025–2026**
**Nhóm 11:** Ngô Việt Hoàng (23200086), Trần Đình Khâm (23200044)

## Đọc gói nộp này

| Mục | Ở đâu |
|---|---|
| Báo cáo (bản in) | `Nhom11_BaoCao_I2C_Master_IP.pdf`; nguồn Markdown [doc/bao_cao_do_an.md](doc/bao_cao_do_an.md) |
| **Lõi A**: lõi chính, Verilog, giao diện lệnh trực tiếp, có luồng FPGA đến bitstream (Ngô Việt Hoàng) | thư mục gốc: `rtl/ tb/ sim/ formal/ fpga/ doc/ evidence/`; báo cáo chương 3–6 |
| **Lõi B**: lõi mở rộng, SystemVerilog, giao tiếp APB3, Fast-mode, phát hiện mất phân xử (Trần Đình Khâm) | [loi_B/](loi_B/README.md) (snapshot repo của tác giả, commit ở [loi_B/COMMIT.txt](loi_B/COMMIT.txt)); báo cáo chương 7 |
| Minh chứng nhóm chạy lại lõi B (mô phỏng, netlist, Vivado, thí nghiệm giới hạn) | [loi_B_kiem_tra/](loi_B_kiem_tra/README.md) |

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
| Formal (Yosys k-induction) | 15 assertion A1–A15 chứng minh ở QDIV 1 và 2 | [q1](evidence/X016-final-20261205-150222-formal-q1.log), [q2](evidence/X016-final-20261205-150222-formal-q2.log) |
| Negative control | 16 control cài lỗi, tất cả bị bắt đúng mục tiêu | [summary](evidence/X016-final-20261205-150222-summary.json) |
| RTL cài lỗi (mutation) | 3 mutant một dòng đều bị bắt; lỗi "bỏ NACK byte ghi cuối" lọt testbench cũ, bị T21 bắt | [summary](evidence/C003-mutants-20261205-150321-summary.json) |
| Vivado 2023.2, xc7a35tcpg236-1 | Lõi (OOC) **89 LUT / 76 FF**; top sau route **93 LUT / 85 FF** (0,45 % LUT); WNS **+5,262 ns**, WHS **+0,174 ns**, DRC 0 | [timing](evidence/X009-post_route_timing.rpt), [utilization](evidence/X009-post_route_utilization.rpt), [summary](evidence/X009-summary.json) |
| Bitstream | `evidence/X009-basys3_top.bit`, SHA256 `161f2271…0ffdc` | |

**Giới hạn:** chưa nạp và đo trên board thật; mô phỏng sau route có trễ (SDF) chưa hoàn tất; không có timeout cho clock stretching, không có bus recovery, không hỗ trợ multi-master/arbitration và địa chỉ 10 bit (APB3, Fast-mode và phát hiện mất phân xử có ở lõi B). Timing bus đo trên mô hình số với pull-up lý tưởng. Danh sách đầy đủ ở [đặc tả §7.3](doc/spec.md).

## Cấu trúc thư mục

```
rtl/      i2c_master.v            lõi IP (tổng hợp được)
          i2c_master_sva.sv       15 assertion SVA, gắn vào IP khi định nghĩa I2C_ASSERT
formal/   i2c_formal.ys           chứng minh hình thức 15 assertion bằng Yosys
fpga/     basys3_top.v            top demo Basys 3 (SW, nút, LED, Pmod)
          debounce.v, basys3.xdc  chống dội phím; gán chân và ràng buộc
          build.tcl               Vivado non-project: tổng hợp → route → bitstream
          yosys_estimate.ys       ước lượng tài nguyên bằng Yosys
tb/       tb_i2c_master.sv        testbench T1–T21 + monitor timing bus
          i2c_slave_model.sv      mô hình slave (1 thanh ghi hoặc EEPROM 24C02)
          tb_i2c_param.sv, tb_i2c_stretch.sv, tb_i2c_reset.sv, tb_i2c_timing_control.sv
          tb_basys3_top.sv        board Icarus; tb_board_xsim.sv board Vivado XSim
sim/      verify_x016.py          hồi quy đầy đủ (IP, board, probe, control, formal)
          run_board_xsim.py       board XSim; open_board_xsim.bat mở GUI
          run_mutants.py          3 RTL cài lỗi; mutants/ chứa testbench trước T21
          vcd_timing.py           đo timing độc lập từ VCD
          run_sim.bat, plot_vcd.py, plot_board_vcd.py
doc/      spec.md                 đặc tả, FSM, thông số thời gian, yêu cầu
          bao_cao_do_an.md        báo cáo đồ án (cả hai lõi)
          xuat_latex.py           sinh doc/latex/bao_cao.tex từ báo cáo markdown và biên dịch XeLaTeX ra PDF nộp
          latex/                  mã LaTeX của báo cáo (sinh tự động, biên dịch được trong thư mục này)
          xuat_pdf.py, ve_so_do.py  cách xuất PDF cũ qua Chrome/Edge headless, vẽ hai sơ đồ
          ve_hinh_bao_cao.py      vẽ các hình minh hoạ vào doc/hinh/
          fig/, hinh/             hình của báo cáo (hinh/ gồm cả ảnh chụp GTKWave, Vivado)
          sva.md, hinh_dang_song_va_anh_xa_test.md, ra_soat_timing_xdc.md, ...
evidence/ log, VCD, report Vivado, bitstream của các lượt chạy hiện tại; fig/ hình dạng sóng
loi_B/    lõi B nguyên trạng theo commit của tác giả (rtl/ tb/ sim/ syn/ doc/)
loi_B_kiem_tra/  minh chứng nhóm chạy lại lõi B
```

## Chạy lại

Cần Icarus Verilog 12, Yosys (bản `yowasp-yosys` qua pip), Python 3; board XSim cần Vivado 2023.2. Nếu công cụ không nằm ở đường dẫn mặc định, đặt biến môi trường `IVERILOG_BIN` (mặc định `C:/iverilog/bin`), `YOSYS`, `VIVADO_BIN` (mặc định `C:/Xilinx/Vivado/2023.2/bin`). Vivado nên chạy ở đường dẫn ASCII, không dấu.

```powershell
py -I sim/verify_x016.py
```

Chép nguồn sang thư mục `D:/i2c_check_X016_<thời điểm>`, chạy toàn bộ hồi quy và ghi `evidence/X016-final-<thời điểm>-*`. Đạt khi summary có `X016_REGRESSION_PASSED`.

```powershell
py -I sim/run_board_xsim.py
```

Board XSim; ghi `evidence/X016-xsim-<thời điểm>-*` và cập nhật `evidence/xsim-latest.json`. Sau đó `sim\open_board_xsim.bat` mở XSim tương tác, dừng sau kịch bản B1 ở 12 ms ([hướng dẫn](doc/mo_phong_board_vivado_xsim.md)).

```powershell
py -I sim/run_mutants.py
```

Chạy 3 RTL cài lỗi và testbench cũ, ghi `evidence/C003-mutants-<thời điểm>-*`.

Build Vivado (trên bản sao ở đường dẫn ASCII): `vivado -mode batch -source fpga/build.tcl`, kết quả trong `fpga/build/`.

**Quy tắc đạt:** testbench kết thúc bằng `$finish`, nên mã thoát 0 chưa đủ. Một lượt đạt khi có dòng `ALL TESTS PASSED` / `BOARD TEST PASSED`, mã thoát 0, không có dòng ERROR/FAILED/TIMEOUT và SVA 0 vi phạm. Log của negative control có FAILED là kết quả chủ ý.

## Ghi chú về minh chứng

- Log hồi quy, XSim và mutation trong `evidence/` được tạo lại từ chính thư mục repo này ngày 05/12/2026 trên cùng RTL.
- Report, bitstream, netlist của Vivado là kết quả build X009 (04/12/2026), giữ nguyên nội dung. Trong `X009-summary.json`, đường dẫn cài đặt Vivado cục bộ được thay bằng `<VIVADO_DIR>`.
- Các mã T###, X###, C### là mã lượt công việc trong quá trình làm đồ án. Tài liệu có nhắc tới các mốc lịch sử (T001, T005, T004…) thuộc nguồn trước bản sửa X007; minh chứng của các mốc đó không nằm trong repo này.
