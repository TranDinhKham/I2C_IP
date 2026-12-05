# Lõi IP I2C Master (APB3) — thiết kế và kiểm chứng front-end

Đề tài: *Thiết kế và kiểm chứng lõi IP I2C Master trên FPGA sử dụng Verilog/SystemVerilog*.
Phạm vi: đặc tả → kiến trúc → RTL → kế hoạch kiểm chứng → testbench → mô phỏng RTL và netlist → lint → tổng hợp logic.
Không làm: gán chân, bitstream, chạy trên board. Tổng hợp + place & route out-of-context bằng Vivado do nhóm chạy bổ sung ngày 05/12/2026 (xem bảng trạng thái bên dưới và `kiem_tra/vivado/`).

Tính năng chính: master I2C địa chỉ 7 bit, Standard-mode 100 kHz / Fast-mode 400 kHz (prescaler 16 bit), START / STOP /
repeated START, ghi/đọc nhiều byte, ACK/NACK, clock stretching, phát hiện mất phân xử (A1–A6), ngắt, đồng bộ 2FF + lọc glitch,
giao tiếp AMBA APB3 8 bit, một miền clock (PCLK), reset bất đồng bộ tích cực thấp.

## Cấu trúc thư mục

```
loi_B/
├── README.md
├── COMMIT.txt                   nguồn snapshot (commit f3a7fbc) và phần nhóm chỉnh khi đóng gói
├── kiem_tra/                    minh chứng nhóm chạy lại lõi B (không thuộc commit gốc)
├── doc/
│   ├── 01_spec.md               đặc tả (register map, lệnh, định thời, phân xử, thay đổi)
│   ├── 02_architecture.md       sơ đồ khối, FSM, độ trễ, WaveDrom
│   ├── 03_verification_plan.md  test case, assertion, coverage, ánh xạ tính năng
│   ├── 04_bug_log.md            nhật ký lỗi
│   └── 05_results.md            kết quả: PASS/FAIL, coverage, định thời vs UM10204, tài nguyên
├── rtl/
│   ├── i2c_pkg.sv               kiểu lệnh cấp bit
│   ├── i2c_sync_filter.sv       đồng bộ 2FF + lọc glitch (+ cờ settled)
│   ├── i2c_bit_ctrl.sv          FSM cấp bit, START/STOP, stretching, phân xử, BUSY
│   ├── i2c_byte_ctrl.sv         FSM cấp byte
│   ├── i2c_regs_apb.sv          APB3, thanh ghi, ngắt
│   ├── i2c_master_top.sv        top-level
│   └── i2c_master_pad_wrapper.sv  wrapper tri-state (minh họa)
├── tb/
│   ├── tb_top.sv, tb_pkg.sv     testbench hệ thống (+TEST=, +SEED=, +VCD)
│   ├── apb_bfm.sv               BFM APB3
│   ├── i2c_slave_model.sv       slave EEPROM 256 B (NACK, stretching, lọc spike)
│   ├── i2c_bus_monitor.sv       giải mã + đo định thời + so với UM10204
│   ├── i2c_driver_tasks.sv      task cấp cao (i2c_write / i2c_read / ...)
│   ├── i2c_scoreboard.sv        mô hình tham chiếu, TEST PASSED / FAILED
│   ├── i2c_assertions.sv        SVA (bind, RTL) + checker mức chân
│   ├── i2c_coverage.sv          covergroup
│   ├── tests/t01..t19_*.sv      19 test case
│   └── unit/                    unit test từng module + unit/review (8 kịch bản tái hiện lỗi)
├── sim/
│   ├── Makefile                 lint, unit, sim, regress, cov, syn, gate, clean
│   ├── run_lint.sh, run_unit.sh, run_verilator.sh, run_icarus.sh, run_review_regress.sh
│   ├── cov_report.py            báo cáo coverage từ coverage.dat của Verilator
│   ├── run_xsim.sh, run_questa.do   script cho XSim / Questa (chưa chạy)
│   └── out/                     log, waveform, coverage (sinh ra khi chạy)
└── syn/
    ├── synth.ys, run_syn.sh     tổng hợp Yosys synth_xilinx (xc7)
    ├── logic_levels.py          đếm mức logic trên netlist
    ├── run_syn.tcl, i2c_master.xdc  script Vivado + constraint 100 MHz
    ├── reports/                 utilization, latch check, logic levels
    └── out/                     netlist cho mô phỏng post-synthesis
```

## Công cụ

| Công cụ | Phiên bản đã dùng | Dùng cho |
|---|---|---|
| OSS CAD Suite (YosysHQ, bản Windows 2026-12-02) | Verilator 5.055, Icarus Verilog 14.0, Yosys 0.71 | lint, mô phỏng, tổng hợp |
| MSYS2 (ucrt64) | g++ 14.1, GNU make 4.4 | biên dịch mô phỏng Verilator, chạy Makefile |
| Python | 3.11 | báo cáo coverage, mức logic |
| Vivado | 2023.2 | tổng hợp + place & route OOC, do nhóm chạy bổ sung (`kiem_tra/vivado/`) |
| XSim, Questa | — | chưa chạy |

Cài đặt (Windows, chạy trong Git Bash hoặc MSYS2):
1. Giải nén OSS CAD Suite vào `../tools/oss-cad-suite`, hoặc đặt biến `OSS=<đường dẫn>`.
2. Cài MSYS2 tại `C:\msys64` với gói `mingw-w64-ucrt-x86_64-gcc` và `make` (hoặc đặt `MSYS=<đường dẫn>`).
3. Các script tự thêm đường dẫn cần thiết vào `PATH`.

## Cách chạy

Từ thư mục `loi_B/`:

```bash
sim/run_lint.sh                       # lint Verilator -Wall toàn bộ rtl/ (log: sim/out/lint.log)
sim/run_unit.sh                       # unit test 5 module (Icarus)
sim/run_review_regress.sh             # 8 kịch bản hồi quy lỗi B08–B11
sim/run_verilator.sh                  # T01..T19 trên Verilator + SVA + coverage
sim/run_verilator.sh t12_arbitration_lost          # một test
PLUSARGS="+SEED=7 +N=500" sim/run_verilator.sh t15_random_regression
PLUSARGS="+VCD" sim/run_icarus.sh t03_write_1byte  # waveform: sim/out/icarus/t03_write_1byte.vcd
sim/run_icarus.sh                     # T01..T19 trên Icarus
python sim/cov_report.py sim/out/verilator/coverage_merged.dat sim/out/coverage_report.txt
syn/run_syn.sh                        # Yosys -> syn/reports/, syn/out/i2c_master_top_netlist.v
sim/run_icarus.sh -g                  # T01..T19 trên netlist sau tổng hợp
```

Hoặc dùng Makefile (cần `make` trong `PATH`, ví dụ `export PATH=/c/msys64/usr/bin:$PATH`):

```bash
make -C sim lint
make -C sim unit
make -C sim sim TEST=t07_repeated_start SIM=icarus PLUSARGS="+VCD"
make -C sim regress          # Verilator rồi Icarus
make -C sim cov
make -C sim syn
make -C sim gate             # tổng hợp + hồi quy netlist
make -C sim clean
```

Mỗi test in `TEST PASSED` hoặc `TEST FAILED` (kèm số lỗi của scoreboard, monitor, assertion, APB) và bảng định thời đo được.
Xem waveform bằng `gtkwave` có trong OSS CAD Suite.

## Phần nào đã chạy thật trên công cụ nào

| Hạng mục | Công cụ | Trạng thái |
|---|---|---|
| Lint `-Wall` | Verilator 5.055 | Đã chạy — 0 cảnh báo |
| Unit test (5 module) + 8 kịch bản hồi quy lỗi | Icarus 14.0 | Đã chạy — PASS |
| T01–T19, SVA (bind), covergroup, code coverage | Verilator 5.055 | Đã chạy |
| T01–T19 (không SVA/covergroup — Icarus không hỗ trợ; dùng checker thủ tục) | Icarus 14.0 | Đã chạy |
| Tổng hợp xc7 (LUT/FF, kiểm latch, mức logic) | Yosys 0.71 `synth_xilinx` | Đã chạy |
| T01–T19 trên netlist sau tổng hợp (zero-delay) | Icarus 14.0 + `cells_sim.v` của Yosys | Đã chạy |
| Tổng hợp + place & route OOC, STA Artix-7 (`syn/run_syn.tcl`) | Vivado 2023.2 | Đã chạy bổ sung 05/12/2026: 261 LUT / 135 FF, WNS +3,430 ns ở 100 MHz (≈ 152 MHz), xem `doc/05_results.md` mục 8.1 |
| `sim/run_xsim.sh`, `sim/run_questa.do` | XSim, Questa | **CHƯA CHẠY** |

Kết quả chi tiết: [doc/05_results.md](doc/05_results.md).
