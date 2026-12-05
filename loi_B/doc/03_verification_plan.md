# 03 — Kế hoạch kiểm chứng (Verification Plan)

Tài liệu này mô tả cách kiểm chứng lõi `i2c_master_top` theo đặc tả `01_spec.md` v1.1 và kiến trúc `02_architecture.md`:
môi trường testbench, danh sách test case, assertion, coverage, ánh xạ tính năng → kiểm chứng, và tiêu chí hoàn thành.

---

## 1. Mục tiêu và tiêu chí hoàn thành
Theo mục 5.3 của đề bài:
1. 100% test case PASS, không có assertion nào bị vi phạm.
2. Functional coverage 100% (hoặc giải thích rõ các bin không đạt / bị loại trừ).
3. Code coverage (line/branch/toggle; FSM qua covergroup) ≥ 90% trên `rtl/` (đo bằng Verilator).
4. Các thông số định thời đo được nằm trong giới hạn UM10204 cho 100 kHz và 400 kHz (bảng so sánh trong `05_results.md`).
5. Chạy lại cùng testbench trên netlist sau tổng hợp vẫn PASS.

---

## 2. Công cụ và phân công

| Việc | Công cụ | Ghi chú |
|---|---|---|
| Lint RTL | Verilator 5.055 `--lint-only -Wall` | Toàn bộ `rtl/`, top `i2c_master_top` và `i2c_master_pad_wrapper` |
| Mô phỏng RTL chính | Verilator 5.055 `--binary --timing --assert --coverage` | Chạy SVA (concurrent), covergroup, code coverage |
| Mô phỏng RTL thứ hai | Icarus Verilog 14.0 `-g2012` | Cùng testbench; SVA/covergroup tắt bằng `` `ifdef `` (Icarus không hỗ trợ), thay bằng checker thủ tục |
| Unit test | Icarus 14.0 | `tb/unit/*` |
| Tổng hợp | Yosys 0.71 `synth_xilinx -family xc7` | Thay cho Vivado (không có trên máy) |
| Mô phỏng netlist | Icarus 14.0 + thư viện mô phỏng Xilinx của Yosys (`cells_sim.v`) | Zero-delay, cấu hình tham số mặc định |
| XSim / Questa | **CHƯA CHẠY** — không có công cụ trên máy | Vẫn cung cấp `sim/run_xsim.sh`, `sim/run_questa.do` (chưa thử) |

Lý do chọn Verilator làm simulator chính: Icarus không hỗ trợ concurrent assertion và covergroup (đã thử, mục 2 của `05_results.md`);
Verilator 5.055 hỗ trợ cả hai và đã chạy được trên máy này với g++ 14 của MSYS2.

---

## 3. Kiến trúc testbench

```mermaid
flowchart TB
    subgraph TB["tb_top"]
        TEST["tests/*.sv<br/>T01..T19 (chọn bằng +TEST=)"]
        DRV["i2c_driver_tasks.sv<br/>i2c_init, i2c_write, i2c_read, ..."]
        BFM["apb_bfm<br/>apb_write / apb_read"]
        SB["i2c_scoreboard<br/>so sánh, đếm PASS/FAIL<br/>TEST PASSED / FAILED"]
        SLV["i2c_slave_model<br/>EEPROM 256 B, NACK, stretching"]
        AUX["aux master<br/>(T12, T18, T19: kéo SDA, START/STOP lạ, glitch)"]
        MON["i2c_bus_monitor<br/>giải mã giao dịch, đo định thời,<br/>so với UM10204"]
        COV["i2c_coverage<br/>covergroup (Verilator)"]
        AST["i2c_assertions<br/>bind vào DUT"]
        TEST --> DRV --> BFM
        TEST --> SB
        DRV --> SB
        MON --> SB
        MON --> COV
    end
    BFM <-->|APB| DUT["i2c_master_top (RTL)<br/>hoặc netlist Yosys (GATE_SIM)"]
    DUT -- "scl_oe, sda_oe" --> BUS(("SCL / SDA<br/>pull-up"))
    SLV <--> BUS
    AUX <--> BUS
    BUS -- "scl_i, sda_i" --> DUT
    MON -.quan sát.-> BUS
    AST -.bind.-> DUT
```

| File | Nội dung |
|---|---|
| `tb/apb_bfm.sv` | BFM APB3: `apb_write(addr, data)`, `apb_read(addr, data)`; kiểm PSLVERR = 0 |
| `tb/i2c_slave_model.sv` | Slave EEPROM 256 byte, địa chỉ cấu hình được; núm: `enable`, `nack_addr`, `nack_after` (NACK byte thứ N), `stretch_ns` + `stretch_mode` (byte/bit), `t_hd_ns`; `reset_model()` |
| `tb/i2c_bus_monitor.sv` | Theo dõi SCL/SDA: giải mã START/Sr/địa chỉ/dữ liệu/ACK/STOP, in log; đo f_SCL, tLOW, tHIGH, tSU;STA, tHD;STA, tSU;STO, tBUF, tHD;DAT, tSU;DAT; so với giới hạn UM10204 của tốc độ hiện hành; kiểm khung (≥ 1 byte giữa S/Sr và P/Sr do DUT tạo, START/STOP chỉ ở biên byte) |
| `tb/i2c_driver_tasks.sv` | Task cấp cao (include trong `tb_top`): `i2c_init(prer, ien)`, `i2c_cmd`, `i2c_wait`, `i2c_write(addr7, reg, data[], len)`, `i2c_read(addr7, reg, data[], len)` (repeated START), `i2c_read_cur` |
| `tb/i2c_scoreboard.sv` | Mô hình tham chiếu bộ nhớ EEPROM; `sb_check`, `sb_expect`; đếm PASS/FAIL; in "TEST PASSED"/"TEST FAILED" cuối mô phỏng |
| `tb/i2c_assertions.sv` | SVA gắn vào DUT bằng `bind` (RTL) + checker thủ tục chạy được trên Icarus |
| `tb/i2c_coverage.sv` | Covergroup (bọc `` `ifdef COVERAGE ``, bật cho Verilator) |
| `tb/tb_top.sv` | Clock 100 MHz, reset, DUT, bus pull-up (`tri1` cho Icarus; wired-AND cho Verilator), slave, aux master, monitor, scoreboard, chọn test bằng `+TEST=`, seed `+SEED=`, `+VCD` |
| `tb/tests/tNN_*.sv` | Thân các test (task), include vào `tb_top` |
| `tb/unit/*` | Unit test từng module (Giai đoạn 3) |

---

## 4. Danh sách test case

Tốc độ mặc định: PCLK 100 MHz, Sm PRER = 199 (≈ 98,8 kHz) và Fm PRER = 49 (≈ 381,7 kHz). Mọi test kết thúc bằng
"TEST PASSED" hoặc "TEST FAILED" do scoreboard in, sau khi kiểm thêm: không có lỗi assertion, không có lỗi định thời/khung
từ bus monitor, không có lỗi APB.

| ID | Tên | Mục tiêu | Kịch bản | Tiêu chí PASS |
|---|---|---|---|---|
| T01 | reset_check | Giá trị reset (mục 6.1, 4.1) | Kiểm chân trong lúc reset; sau reset đọc mọi thanh ghi và địa chỉ không ánh xạ | PRER=0x00C7, CTRL/RXR/STATUS=0, không ánh xạ = 0; `scl_oe=sda_oe=irq=0`; bus rảnh; PREADY=1, PSLVERR=0 |
| T02 | reg_rw | Thanh ghi RW (mục 5, 6) | Ghi/đọc PRER_LO/HI, CTRL với walking-1 và giá trị ngẫu nhiên; bit dự trữ; TXR chỉ ghi; khóa PRER khi EN=1; `PADDR[1:0]`; ghi vào địa chỉ không ánh xạ | Đọc lại đúng; bit dự trữ = 0; PRER không đổi khi EN=1; không có hoạt động bus |
| T03 | write_1byte | Ghi 1 byte (F04, F05, F07) | `i2c_write(0x50, reg, [d], 1)` ở 100 kHz | RxACK=0 mọi byte; mem slave đúng; monitor thấy S, 0xA0, reg, d, P; BUSY=0 khi xong |
| T04 | write_multi | Ghi nhiều byte (F07) | Ghi độ dài 2, 8, 16, 32 ở cả hai tốc độ | Bộ nhớ slave = mô hình tham chiếu; số byte trên bus đúng |
| T05 | read_1byte | Đọc 1 byte (F08) | Đọc current-address (S, 0xA1, RD+NACK+STO) và đọc theo thanh ghi 1 byte | RXR đúng; bit 9 = NACK; P sau byte |
| T06 | read_multi | Đọc nhiều byte, NACK byte cuối (F08) | `i2c_read` 16 byte | Dữ liệu đúng; ACK cho N−1 byte đầu, NACK byte cuối (monitor) |
| T07 | repeated_start | Repeated START (F06) | Ghi con trỏ rồi Sr đọc; chuỗi Sr liên tiếp | Monitor thấy Sr, không có P giữa; tSU;STA, tHD;STA, tLOW trước Sr đạt UM10204 |
| T08 | addr_nack | Phát hiện NACK địa chỉ (F09) | Địa chỉ không tồn tại; slave `nack_addr=1` | RxACK=1 sau STA\|WR; STO giải phóng bus; BUSY=0 |
| T09 | data_nack | NACK giữa chừng (F09) | `nack_after=3`, ghi 5 byte | RxACK=0,0 rồi 1 ở byte dữ liệu thứ 3; phần mềm STO; mem chỉ có 2 byte |
| T10 | clock_stretch | Clock stretching (F10) | `stretch_mode` byte (50 µs) và bit (3 µs), ghi + đọc, 2 tốc độ | Dữ liệu đúng; monitor ghi nhận pha thấp bị kéo dài; tHIGH sau stretching vẫn ≥ min |
| T11 | speed_100k_400k | Prescaler và định thời (F03, mục 8) | PRER=199 rồi 49 (đổi khi EN=0), ghi + đọc + Sr | Chu kỳ SCL trong lệnh = 5(PRER+1)+L+c ±1 chu kỳ; f ≤ f_nom; mọi thông số bảng 8.5 thỏa UM10204 |
| T12 | arbitration_lost | Mất phân xử (F11) | (a) A1: master phụ kéo SDA ở bit 7 (=1) của 0xA0; (b) A4: master phụ tạo START rồi DUT STA\|WR; (c) A1 ở bit NACK của lệnh RD; (d) A6: START lạ khi DUT đang chuẩn bị START | STATUS = 0x61 (a), AL=1, IF=1, TIP=0; DUT không còn tạo cạnh SCL; sau STOP của master phụ BUSY=0; thử lại thành công, AL bị xóa |
| T13 | reset_mid_transfer | Reset giữa giao dịch (mục 12) | (a) reset khi DUT đang phát byte dữ liệu; (b) reset khi slave đang kéo SDA thấp (đang đọc) | Ngay khi PRESETn=0: `scl_oe=sda_oe=irq=0`; sau reset mọi thanh ghi = reset, BUSY=0; (b) STA\|WR → AL (A2); sau khi reset slave, giao dịch đầy đủ PASS |
| T14 | interrupt | IF/irq/IACK (F12) | IEN=1/0; IF do hoàn thành và do AL; IACK; IACK + lệnh mới cùng lần ghi; đổi IEN khi IF=1 | `irq == IF & IEN` mọi lúc; IACK xóa IF |
| T15 | random_regression | Hồi quy ngẫu nhiên | N giao dịch (mặc định 200): địa chỉ (có/không tồn tại), loại (ghi/đọc Sr/đọc hiện tại), độ dài 1..40, tốc độ, stretching, `nack_after`; seed in ra log | Scoreboard khớp mô hình tham chiếu; 0 lỗi |
| T16 | en_abort | Hủy bằng EN=0 (F18, mục 7.6) | Xóa EN tại nhiều thời điểm quét qua một byte (đi qua mọi trạng thái FSM) và khi đang giữ bus giữa hai lệnh | SDA thả trước SCL; TIP=0, IF không đặt, BUSY=0; reset slave → giao dịch mới PASS |
| T17 | illegal_cmd | Lệnh không hợp lệ (F17, mục 7.1–7.2) | Mọi tổ hợp ✗ của bảng 7.2; CMD khi TIP=1; CMD khi EN=0; IACK kèm lệnh không hợp lệ | Không có hoạt động bus; TIP không lên; IF không đổi (IACK vẫn xóa) |
| T18 | glitch_filter | Lọc glitch (F13, mục 9) | Xung ≤ 50 ns trên SCL/SDA khi rảnh và trong lúc truyền (lệch pha PCLK) | Không START/STOP giả, BUSY không đổi, dữ liệu đúng |
| T19 | bus_busy_external | BUSY theo bus (F14, mục 10) | Master phụ tạo START/STOP khi EN=0 và EN=1; giao dịch của master phụ với slave khi DUT rảnh | BUSY theo đúng START/STOP; DUT không lái bus khi EN=0; sau STOP DUT giao dịch bình thường |

T16–T19 được bổ sung ngoài 15 test bắt buộc để phủ các hành vi mà đặc tả v1.1 thêm vào (review đã chỉ ra chúng chưa có test).
Các điều kiện A2, A3, A5 khó tạo ở mức hệ thống được kiểm trong unit test `tb_i2c_bit_ctrl` (đã PASS) và được ghi nhận ở coverage của unit test.

---

## 5. Assertion

| ID | Nội dung | Nguồn | Hiện thực | RTL / netlist |
|---|---|---|---|---|
| AS01 | SDA chỉ đổi khi SCL = 0, trừ START/STOP: `sda_oe` chỉ đổi khi `scl_oe = 1`, ngoại trừ chuyển STA_SETUP→STA_HOLD_STA (START), STO_SETUP→STO_BUF (STOP), hủy EN, AL (spec 8.2 P2) | Đề bài 5.1 | SVA trên tín hiệu nội của bit_ctrl | RTL; netlist dùng AS06 + kiểm khung của monitor |
| AS02 | `scl_oe`, `sda_oe`, `irq`, `PREADY`, `PSLVERR` không bao giờ X/Z sau reset; `PRDATA` không X khi đọc | Đề bài 5.1 | SVA + checker thủ tục | Cả hai |
| AS03 | Không có lệnh hợp lệ nào đồng thời START và STOP mà không có byte: `go → !(sta & sto & !rd & !wr)`; ở mức bus, giữa START/Sr và STOP/Sr của DUT có ≥ 1 byte (monitor) | Đề bài 5.1, spec 7.2 | SVA + monitor | RTL (SVA), cả hai (monitor) |
| AS04 | Sau lệnh có STO kết thúc không AL, BUSY = 0 tại chu kỳ TIP về 0; BUSY về 0 ≤ L+2 chu kỳ sau STOP trên bus | Đề bài 5.1, spec 10 | SVA | RTL; netlist kiểm qua đọc STATUS trong driver |
| AS05 | TIP = 1 trong suốt quá trình truyền một byte: `byte_busy → tip` | Đề bài 5.1 | SVA | RTL; netlist kiểm qua đọc STATUS |
| AS06 | P1: ngoài reset, `scl_oe` và `sda_oe` không đổi trên cùng một cạnh | Spec 8.2 | SVA + checker thủ tục | Cả hai |
| AS07 | Khi AL: `scl_oe = sda_oe = 0` không muộn hơn 1 chu kỳ sau `al` | Spec 11 | SVA | RTL |
| AS08 | `irq == STATUS.IF & CTRL.IEN` | Spec 7.5 | SVA + checker | RTL (SVA), cả hai (driver đọc STATUS) |
| AS09 | `PREADY == 1`, `PSLVERR == 0` | Spec 5 | Checker | Cả hai |
| AS10 | EN = 0 → sau ≤ 2 chu kỳ `scl_oe = sda_oe = 0` và `owner = 0` | Spec 7.6 | SVA | RTL |
| AS11 | Mọi pha SCL thấp do DUT tạo ≥ 3u (đếm chu kỳ `scl_oe = 1`), trừ khi bị cắt bởi hủy EN/AL | Spec 8.2, 8.5 | Checker thủ tục | Cả hai |
| AS12 | Lệnh chỉ được nhận khi EN = 1 và TIP = 0: `go → ctrl_en` và TIP trước đó = 0 | Spec 7.1 | SVA | RTL |

Mỗi vi phạm in `ASSERTION FAILED: <ID> ...` và tăng bộ đếm lỗi của scoreboard → test FAIL.

---

## 6. Coverage

### 6.1 Functional coverage (covergroup trong `tb/i2c_coverage.sv`)

| Covergroup / coverpoint | Bin | Nguồn mẫu |
|---|---|---|
| `cg_bit_fsm.cp_state` | 16 trạng thái của `i2c_bit_ctrl` | Trạng thái FSM, mỗi PCLK (RTL) |
| `cg_bit_fsm.cp_trans` | 21 chuyển trạng thái bình thường + 15 chuyển "hủy về IDLE" (một cho mỗi trạng thái ≠ IDLE) | như trên |
| `cg_byte_fsm.cp_state` | 6 trạng thái của `i2c_byte_ctrl` | Trạng thái FSM (RTL) |
| `cg_byte_fsm.cp_trans` | 10 chuyển bình thường + 4 chuyển hủy (START, WRITE, READ, ACK → IDLE do AL/EN) | như trên |
| `cg_txn.cp_rxack` | ACK, NACK (bit 9 của byte DUT ghi) | Monitor, mỗi byte |
| `cg_txn.cp_speed` | 100 kHz (PRER=199), 400 kHz (PRER=49) | Monitor, mỗi giao dịch |
| `cg_txn.cp_len` | 1, 2, 3..15, ≥ 16 byte dữ liệu | Monitor, mỗi giao dịch |
| `cg_txn.cp_sr` | có / không có repeated START | Monitor, mỗi giao dịch |
| `cg_txn.cp_stretch` | có / không có clock stretching | Monitor, mỗi giao dịch |
| `cg_txn.cp_dir` | ghi / đọc | Monitor, mỗi giao dịch |
| `cg_txn.x_speed_*` | cross tốc độ × độ dài, tốc độ × Sr, tốc độ × stretching | Monitor |
| `cg_cmd.cp_cmd` | mọi tổ hợp hợp lệ của bảng 7.2 được chấp nhận | `go` (RTL) |
| `cg_al.cp_cond` | AL do A1 (bit dữ liệu), A1 (bit NACK), A4, A6 | RTL + test |

**Loại trừ có lý do:**
- Nhánh phòng thủ của `i2c_byte_ctrl` (B_START → B_READ, B_START → B_STOP, B_START → B_IDLE kèm `done`, B_IDLE kèm `done` khi `go` không có bit lệnh): không đến được vì `i2c_regs_apb` đã chặn tổ hợp lệnh tương ứng (spec 7.2). Không đưa vào bin.
- Nhánh `default` của các FSM: không đến được (mã hóa đủ 16/8 giá trị, chỉ phòng lỗi). Không đưa vào bin.
- A2, A3, A5 ở mức hệ thống: cần master phụ tạo xung đột rất đặc biệt; đã kiểm ở unit test `tb_i2c_bit_ctrl`.

Covergroup chỉ thu thập trên Verilator; lần chạy Icarus không thu functional coverage (ghi rõ trong kết quả).

### 6.2 Code coverage
Verilator `--coverage` (line/block, toggle, expression) trên mọi test; gộp bằng `verilator_coverage --write`; script
`sim/cov_report.py` tính phần trăm cho từng file `rtl/` và liệt kê dòng chưa phủ. Mục tiêu ≥ 90% line và toggle. Coverage FSM
lấy từ covergroup ở mục 6.1 (Verilator không có FSM coverage riêng).

---

## 7. Ánh xạ tính năng → kiểm chứng

| Tính năng (spec) | Test | Assertion | Coverage |
|---|---|---|---|
| F01 master, single-master | T03–T15 | — | cg_txn |
| F02 địa chỉ 7 bit | T03–T09, T15 | — | cg_txn.cp_dir |
| F03 100/400 kHz, prescaler | T11, T15 (+ T04, T10) | AS11 | cg_txn.cp_speed |
| F04 START | T03–T15 | AS01, AS03 | cg_bit_fsm (STA_*) |
| F05 STOP | T03–T15 | AS01, AS03, AS04 | cg_bit_fsm (STO_*) |
| F06 repeated START | T07, T06, T15 | AS01 | cg_txn.cp_sr |
| F07 ghi nhiều byte | T03, T04, T15 | AS05 | cg_txn.cp_len |
| F08 đọc, ACK/NACK | T05, T06, T15 | AS05 | cg_txn.cp_len, cg_byte_fsm |
| F09 NACK slave | T08, T09, T15 | — | cg_txn.cp_rxack |
| F10 clock stretching | T10, T15 | AS11 | cg_txn.cp_stretch |
| F11 mất phân xử | T12, unit bit_ctrl (A1–A6) | AS07 | cg_al |
| F12 ngắt | T14, T12 | AS08 | — |
| F13 đồng bộ + lọc glitch | T18, unit sync_filter | — | — |
| F14 START/STOP, BUSY | T19, T12, T03 | AS04 | — |
| F15 APB3 | T01, T02 | AS09 | — |
| F16 một clock, reset async | T01, T13 | AS02 | — |
| F17 kiểm tra tổ hợp lệnh | T17, unit regs (60 tổ hợp) | AS03, AS12 | cg_cmd |
| F18 hủy bằng EN=0 | T16 | AS10 | cg_bit_fsm.cp_trans (hủy) |
| Bảng định thời 8.5 | T11 (+ monitor trong mọi test) | AS11 | — |
| Reset giữa giao dịch (mục 12) | T13 | AS02 | — |

---

## 8. Kiểm định thời bằng bus monitor
- Monitor ghi thời điểm mọi cạnh SCL/SDA (`$realtime`) và tính: chu kỳ SCL (cạnh lên → cạnh lên, chỉ giữa các bit trong cùng một byte, bỏ qua khi có kéo giãn), tLOW (mọi pha thấp), tHIGH, tSU;STA (Sr), tHD;STA, tSU;STO, tBUF, tHD;DAT, tSU;DAT.
- Giới hạn so sánh lấy theo tốc độ hiện hành do test đặt (`mon.mode = SM/FM`), số liệu từ UM10204 Rev. 7 Bảng 11 (mục 8.5 của đặc tả).
- Quy tắc đo theo spec 8.5: tHD;DAT/tVD;DAT chỉ kiểm max với bit không bị lõi kéo dài do chờ lệnh (monitor nhận biết qua pha thấp dài bất thường, > 3u + c + 2 chu kỳ); tSU;DAT ≥ min cho mọi bit.
- Mỗi tốc độ giữ min/max của từng thông số; cuối mô phỏng in bảng (dùng cho `05_results.md`).
- Vi phạm in `MONITOR TIMING ERROR` / `MONITOR PROTOCOL ERROR` và làm test FAIL (trừ test chủ động tạo xung đột, nơi test tắt kiểm tra tương ứng trong cửa sổ xung đột).

---

## 9. Mô phỏng netlist sau tổng hợp
- Netlist: `syn/out/i2c_master_top_netlist.v` (Yosys `write_verilog -noattr`), mô phỏng bằng Icarus với `cells_sim.v` của Yosys, define `GATE_SIM`.
- Chạy lại T01–T19 (cùng `tb_top`). Khi `GATE_SIM`: tắt SVA/coverage tham chiếu tín hiệu nội; giữ checker mức chân (AS02, AS06, AS09, AS11), monitor, scoreboard, và kiểm qua APB.
- Tiêu chí: cùng kết quả PASS như RTL.

---

## 10. Hồi quy, seed, log, waveform
- `make -C sim regress` chạy T01–T19 trên Verilator (kèm coverage) rồi trên Icarus; `make -C sim gate` tổng hợp rồi chạy trên netlist.
- `sim/run_review_regress.sh` chạy 8 kịch bản tái hiện lỗi của review RTL (`tb/unit/review/`) như hồi quy.
- Mỗi test in `SEED = <n>` (mặc định 1; T15 nhận `+SEED=`). Log: `sim/out/<sim>/<test>.log`; tóm tắt: `sim/out/regress_<sim>.txt`.
- Waveform: `+VCD` ghi `sim/out/<sim>/<test>.vcd` (dùng GTKWave trong OSS CAD Suite).
