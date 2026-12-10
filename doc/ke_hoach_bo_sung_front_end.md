# Bổ sung các bước front-end ASIC cho lõi A: kế hoạch và kết quả

Tài liệu đối chiếu: bộ slide "Giới thiệu qui trình thiết kế ASIC", "Tổng hợp mạch", "Phân tích thời gian tĩnh", "Testbench".
Phạm vi: chỉ front-end, tức từ đặc tả đến khi có **netlist mức cổng đã kiểm chứng**. Không làm back-end (floorplan, CTS, route, DRC/LVS, tape-out).

Thư viện cell chuẩn: **SkyWater Sky130 HD** (`sky130_fd_sc_hd`, công nghệ 130 nm mã nguồn mở), 3 corner `ss_100C_1v60`, `tt_025C_1v80`, `ff_n40C_1v95`.
RTL dùng cho mọi bước: `rtl/i2c_master.v`, **không sửa** (SHA256 `f7b87e1f…`, như README).

## 0. Tóm tắt kết quả

Chạy lại toàn bộ: `py -I asic/run_frontend.py` (7–9 phút trên máy nhóm). Kết quả máy đọc được: [asic/out/summary.json](../asic/out/summary.json).

| Bước | Công cụ | Kết quả | Minh chứng |
|---|---|---|---|
| 1. Lint | Verilator 5.055 `-Wall` | 1 cảnh báo gốc (`WIDTHEXPAND`), đã xét và miễn trừ có lý do; **0 cảnh báo** ở cả 3 bộ tham số QDIV 250 / 2 / 1 | `asic/out/1_lint/` |
| 2. Code coverage | Verilator `--coverage`, T1–T21, seed 1 / 42 / 2026 | Gộp 3 seed: **99,6 %** (line 98,8 %, branch 98,8 %, toggle 100 %, expression 100 %). Điểm duy nhất chưa phủ là nhánh `default` của FSM, không thể xảy ra (A1 đã chứng minh hình thức) | `asic/out/2_coverage/` |
| 3. Ràng buộc SDC | — | `asic/i2c_master.sdc`: clock 100 MHz, uncertainty, input/output delay 30 %, driving cell, tải, false path cho SCL/SDA bất đồng bộ | `asic/i2c_master.sdc` |
| 4. Tổng hợp | Yosys 0.71 + ABC | **401 cell, 76 FF, 3759,9 µm²** (FF chiếm 50,8 %), không latch, `check` 0 lỗi | `asic/out/4_synth/` |
| 5. DFT (scan) | `asic/scan_insert.py` | 1 chuỗi **76 scan-FF**, diện tích **4250,3 µm² (+13,0 %)**; test chuỗi **336 kiểm tra PASS**; control âm (nối tắt chuỗi) bị bắt | `asic/out/5_scan/` |
| 6. Mô phỏng netlist | Icarus 14 + mô hình cell Sky130 | T1–T21 trên netlist: **2067 / 2060 / 2054 kiểm tra PASS** (seed 1 / 42 / 2026), đúng bằng số của RTL; SVA gắn lên netlist 0 vi phạm. Netlist có scan (`scan_en = 0`): 2067 PASS | `asic/out/6_gatesim/` |
| 7. Kiểm tra tương đương | Yosys `equiv_*` | RTL ↔ netlist: **77/77 điểm chứng minh**; RTL ↔ netlist scan (`scan_en = 0`): 77/77; control âm (đổi 1 cổng NAND2 → NOR2) bị bắt | `asic/out/7_lec/` |
| 8. STA trước layout | OpenSTA 3.2.0, 3 corner | **Đạt setup và hold ở cả 3 corner.** Setup xấu nhất +2,678 ns (ss), hold xấu nhất +0,147 ns (ff); Fmax ước lượng ≈ 137 MHz ở ss. Vi phạm design rule (slew/fanout/cap) chỉ trên net fanout lớn `rst_n`, `scan_en` và một net nội bộ: việc của back-end | `asic/out/8_sta/` |
| 9. Công suất | OpenSTA + VCD mô phỏng netlist | **≈ 323 µW** ở tt, 100 MHz (nội FF 316 µW, chuyển mạch 7 µW, rò 1,6 nW); 1556/1556 chân có hoạt động lấy từ VCD | `asic/out/8_sta/sta_func.rpt` |

Các control âm (cố tình làm sai để chắc bộ kiểm tra bắt được lỗi) nằm trong `summary.json` với `negative_control: true`.

## 1. Hiện trạng trước khi bổ sung

| Bước front-end theo slide | Lõi A đã có | Còn thiếu (trước 12/2026) |
|---|---|---|
| Đặc tả, sơ đồ khối | `doc/spec.md`, sơ đồ kiến trúc, FSM | Mục tiêu diện tích/công suất bằng số |
| RTL | `rtl/i2c_master.v` | — |
| Testbench, mô phỏng chức năng | T1–T21, 3 seed, SVA, formal, mutation | — |
| Lint, coverage | — | **Thiếu** (chỉ lõi B có) |
| Ràng buộc thời gian | XDC: `create_clock` và false path | SDC đầy đủ cho ASIC |
| Tổng hợp lên thư viện cell chuẩn | Chỉ Yosys chung và Vivado (LUT FPGA) | **Thiếu** |
| Chèn scan (DFT) | — | **Thiếu** |
| Kiểm chứng netlist (mô phỏng mức cổng, tương đương) | — | **Thiếu** |
| STA trước layout | STA Vivado trên FPGA | STA trên thư viện ASIC, nhiều corner |

## 2. Từng bước: làm gì, để làm gì, kết quả

### Bước 1. Lint RTL

- **Làm gì:** Verilator `--lint-only -Wall` trên `rtl/i2c_master.v` với 3 bộ tham số mà hồi quy đang dùng (QDIV = 250, 2, 1).
- **Tác dụng:** bắt các lỗi mà mô phỏng vẫn chạy đúng nhưng tổng hợp có thể ra mạch khác ý: sai độ rộng bit, tín hiệu thừa, `case` thiếu nhánh sinh latch, gán blocking/non-blocking lẫn lộn. Slide "Tổng hợp mạch" (mục "Chú ý trước khi tổng hợp") yêu cầu kiểm tra kiểu viết code trước khi tổng hợp; lint là cách làm việc đó tự động.
- **Kết quả:**
  - Không waiver: đúng **1 cảnh báo** `WIDTHEXPAND` ở dòng 129, `div_cnt == QDIV - 1`. `div_cnt` rộng 8 bit (1 bit khi QDIV ≤ 2) được mở rộng bằng 0 lên 32 bit để so với hằng `integer`. Phép so sánh vẫn đúng với mọi QDIV hợp lệ, vì `QDIV - 1 ≤ 2^DIV_W - 1`; tổng hợp ra bộ so sánh DIV_W bit, không tốn thêm logic.
  - Cảnh báo này được miễn trừ trong [asic/lint_waiver.vlt](../asic/lint_waiver.vlt), chỉ đúng cảnh báo đó, có ghi lý do. Không sửa RTL để giữ nguyên mã nguồn đã nộp và các minh chứng đã chạy trên nó.
  - Sau waiver: **0 cảnh báo** ở cả 3 bộ tham số.
  - Tham khảo (không tính đạt/không đạt): hai top FPGA có thêm `PINCONNECTEMPTY` (cố ý để trống `btn_level`, `wdata_taken`, `rdata_valid`), `PROCASSINIT` và `SYNCASYNCNET` ở `rst_sync`. `rst_sync` là bộ đồng bộ reset kiểu FPGA, có giá trị khởi tạo khi nạp bitstream. Các file này không thuộc lõi đưa đi làm ASIC. Log: `asic/out/1_lint/info_fpga_*.log`.

### Bước 2. Code coverage

- **Làm gì:** biên dịch testbench T1–T21 (kèm SVA) bằng Verilator `--coverage`, chạy 3 seed, gộp kết quả bằng [asic/cov_summary.py](../asic/cov_summary.py) cho riêng `dut` (`i2c_master`).
- **Tác dụng:** đo phần nào của RTL chưa từng được test chạy qua. 21 test PASS chưa nói được chúng đã đi qua bao nhiêu nhánh FSM. Slide nói "kiểm tra đầy đủ là bất khả thi" (ví dụ bộ cộng 32 bit), nên cần một con số đo độ đầy đủ của kiểm chứng.
- **Kết quả (gộp seed 1 / 42 / 2026):**

  | Loại | Phủ / tổng | Tỉ lệ |
  |---|---|---|
  | Line | 79 / 80 | 98,8 % |
  | Branch | 80 / 81 | 98,8 % |
  | Toggle (mọi bit đổi 0→1 và 1→0) | 244 / 244 | 100 % |
  | Expression (điều kiện con) | 43 / 43 | 100 % |
  | **Tổng** | **446 / 448** | **99,6 %** |

  - Điểm chưa phủ duy nhất: `default: state <= S_IDLE;` (dòng 368) của FSM. Trạng thái 10–15 không bao giờ đạt được; assertion **A1** (`state <= S_RESTART`) đã được chứng minh hình thức bằng Yosys (`formal/i2c_formal.ys`). Nhánh này là lập trình phòng thủ, không thiếu test.
  - Mỗi seed đều `ALL TESTS PASSED`, SVA 0 vi phạm. Số kiểm tra trên Verilator (2079 / 2071 / 2063) khác Icarus (2067 / 2060 / 2054), vì testbench dùng `$urandom`, mà chuẩn IEEE để thuật toán của hàm này tùy trình mô phỏng. Cùng seed nhưng dữ liệu ngẫu nhiên khác (ví dụ số byte của T13).
  - Mã nguồn có đánh dấu số lần chạy từng dòng: `asic/out/2_coverage/i2c_master.v.annotated`.

### Bước 3. Ràng buộc SDC

- **File:** [asic/i2c_master.sdc](../asic/i2c_master.sdc).

  | Ràng buộc | Giá trị | Lý do |
  |---|---|---|
  | `create_clock` | 10 ns (100 MHz) | Clock hệ thống của đặc tả |
  | `set_clock_uncertainty -setup` | 0,25 ns | Dự phòng skew và jitter trước khi có cây clock |
  | `set_clock_uncertainty -hold` | 0,10 ns | Chỉ dự phòng skew: hold so trên cùng một cạnh nên jitter chu kỳ không ảnh hưởng |
  | `set_clock_transition` | 0,15 ns | Slew clock lý tưởng trước CTS |
  | `set_input_delay` | 3 ns (30 %) cho cổng lệnh, `rst_n`, `scl_i`, `sda_i` | IP nằm trong SoC, logic bên ngoài cùng clock dùng 30 % chu kỳ |
  | `set_output_delay` | 3 ns cho mọi ngõ ra | Như trên |
  | `set_driving_cell` / `set_load` | `buf_2` / 0,01 pF | Môi trường điện cụ thể thay cho cổng lý tưởng |
  | `set_false_path -from {scl_i sda_i}` | — | SCL/SDA bất đồng bộ, đã có bộ đồng bộ 2 FF trong RTL |
  | `set_max_transition` / `set_max_fanout` | 1,5 ns / 16 | Giới hạn design rule |

- **Tác dụng:** công cụ tổng hợp và STA chỉ tối ưu hay kiểm tra được thứ được mô tả trong ràng buộc. XDC cũ cắt hết đường I/O, nên 3 trong 4 loại timing path của slide (input→reg, reg→output, input→output) chưa được kiểm tra. SDC mới đưa cả 4 loại vào phân tích, kể cả recovery/removal của reset bất đồng bộ (`rst_n` có input delay).
- **Ghi chú trung thực:** lúc đầu dùng uncertainty 0,25 ns cho cả setup lẫn hold. Khi đó STA báo **hold −0,003 ns ở corner ff** trên đường Q→D trực tiếp của bộ đồng bộ (`scl_sync[0]` → `scl_in`, trễ chỉ 0,246 ns). Tách hold uncertainty xuống 0,10 ns (lý do ở bảng trên) thì đạt +0,147 ns. Trên chip thật, hold được kiểm tra lại với skew thật sau CTS, và back-end chèn buffer nếu thiếu.

### Bước 4. Tổng hợp lên thư viện cell chuẩn

- **Làm gì:** [asic/synth_sky130.tcl](../asic/synth_sky130.tcl) đi đúng 3 bước "translate + optimize + map" của slide:
  1. *translate*: `read_verilog`, `hierarchy`, `proc`, rồi kiểm tra không sinh latch;
  2. *optimize*: `synth -flatten -nofsm` (giữ mã hóa trạng thái của RTL để bước 7 ghép được từng FF);
  3. *map*: `dfflibmap` cho FF, `abc -liberty -D 10000` cho logic tổ hợp với mục tiêu trễ 10 ns. Cấm dùng cell clock (`clkbuf`/`clkinv`, để dành cho CTS), cell delay, fill, tap, lpflow.
- **Tác dụng:** biến RTL thành netlist gồm các cell thật của một công nghệ. Vivado chỉ map lên LUT của FPGA, chưa phải tổng hợp ASIC. Có netlist cell chuẩn mới có diện tích µm² và mới làm được bước 5–9.
- **Kết quả:** netlist `asic/out/4_synth/i2c_master_sky130.v`:
  - **401 cell, 41 loại**, diện tích **3759,9 µm²**;
  - **76 FF** (68 `dfrtp_1` reset về 0, 8 `dfstp_1` set về 1 cho `bit_cnt`, `byte_cnt[0]` và bộ đồng bộ), chiếm 50,8 % diện tích. Số FF khớp với 76 FF của Vivado;
  - Không latch, `check -assert -mapped` 0 lỗi, tên thanh ghi được giữ (`\state[0]`, `\bit_cnt[0]`…).

### Bước 5. Chèn scan chain (DFT)

- **Làm gì:**
  - [asic/scan_insert.py](../asic/scan_insert.py) thay 76 FF bằng scan-FF cùng loại reset (`dfrtp`→`sdfrtp_1`, `dfstp`→`sdfstp_1`), nối thành 1 chuỗi `scan_in` → 76 FF → `scan_out`, và thêm cổng `scan_en`. Thứ tự chuỗi theo tên thanh ghi (`asic/out/5_scan/scan_chain.txt`); trên chip thật back-end sẽ sắp lại sau placement.
  - Kiểm tra chuỗi bằng [asic/tb_scan_chain.sv](../asic/tb_scan_chain.sv) (mô phỏng mức cổng): S1 reset rồi dịch ra, phải đọc đúng giá trị reset của từng FF; S2 dịch qua dãy LFSR dài 140 bit; S3 dịch các mẫu chuẩn 0000…, 1111…, 0011….
- **Tác dụng:** slide 15 và quy trình tổng hợp ("DFT Insertion") đặt bước này trước khi giao netlist cho back-end. Scan chain cho phép kiểm tra lỗi chế tạo (stuck-at) sau khi sản xuất, bằng cách nạp và đọc trực tiếp mọi FF. Bước này cũng cho thấy chi phí diện tích của DFT.
- **Kết quả:**
  - 76 scan-FF, diện tích **4250,3 µm² (+13,0 %)**, `check` 0 lỗi;
  - test chuỗi **336 kiểm tra PASS**: chuỗi liền mạch, dài đúng 76, không đảo bit, đúng giá trị reset;
  - **control âm:** nối tắt `SCD` của FF vị trí 2 về `scan_in` (chuỗi bị đứt) thì test báo **101/336 lỗi**, tức bộ kiểm tra bắt được chuỗi hỏng;
  - chế độ chức năng (`scan_en = 0`) được chứng minh tương đương RTL ở bước 7 và chạy lại T1–T21 ở bước 6.
- **Không làm:** ATPG (sinh vector test và đo độ phủ lỗi stuck-at), vì không có công cụ mã nguồn mở phù hợp chạy trên Windows.

### Bước 6. Mô phỏng netlist mức cổng

- **Làm gì:** chạy lại nguyên testbench T1–T21 trên netlist, dùng mô hình Verilog của cell Sky130 (`-DFUNCTIONAL`, trễ clk→Q 0,1 ns, logic tổ hợp trễ 0). [asic/gate_shim.sv](../asic/gate_shim.sv) là module vỏ mang tên và tham số của RTL: nó lấy các tín hiệu bên trong mà testbench đọc từ các net của netlist, và **gắn lại 15 assertion SVA lên netlist**. Nhờ vậy không phải sửa testbench.
- **Tác dụng:** chứng minh netlist sau tổng hợp hành xử giống RTL trên cùng bộ test, và bắt các lỗi do khác biệt giữa mô phỏng và tổng hợp (X sau reset, sensitivity list thiếu, `initial` bị bỏ khi tổng hợp).
- **Kết quả:** 4 lượt chạy song song, mỗi lượt 4–6 phút:

  | Netlist | Seed | Kiểm tra | SVA |
  |---|---|---|---|
  | Sau tổng hợp | 1 | 2067 PASS | 0 |
  | Sau tổng hợp | 42 | 2060 PASS | 0 |
  | Sau tổng hợp | 2026 | 2054 PASS | 0 |
  | Có scan, `scan_en = 0` | 1 | 2067 PASS | 0 |

  Số kiểm tra trùng khớp với lượt chạy RTL trên Icarus (README: 2067 / 2060 / 2054): cùng kích thích ngẫu nhiên, cùng kết quả. Monitor thời gian bus đo 11 thông số Standard-mode trên netlist, không lỗi.
- **Ghi chú:** lần đầu chạy với trễ clk→Q 1 ns thì T21 báo 1 lỗi giả. Testbench đọc `ack_err` đúng 1 ns sau cạnh clock, trùng thời điểm FF đổi giá trị, nên hai sự kiện tranh thứ tự. Giảm trễ còn 0,1 ns (gần clk→Q thật của Sky130) thì hết lỗi; netlist không thay đổi.

### Bước 7. Kiểm tra tương đương RTL ↔ netlist (LEC)

- **Làm gì:** Yosys `equiv_make` / `equiv_simple -seq 5` / `equiv_induct -seq 5` / `equiv_status -assert`. Phía netlist đọc thư viện bằng `read_liberty` (không có `-lib`) để Yosys dựng mô hình chức năng của từng cell từ chính file `.lib`. FF được ghép theo tên, rồi chứng minh bằng quy nạp.
- **Tác dụng:** mô phỏng (bước 6) chỉ đúng với các vector đã chạy. LEC **chứng minh bằng toán** rằng hai mạch giống nhau với **mọi** đầu vào. Đây là bước chuẩn trong công nghiệp sau mỗi lần tổng hợp hoặc chèn DFT.
- **Kết quả:**
  - RTL ↔ netlist sau tổng hợp: **77/77 điểm `$equiv` được chứng minh** (các FF và ngõ ra), 81 cặp tín hiệu ghép theo tên.
  - RTL ↔ netlist có scan, chế độ chức năng: **77/77**. Script bỏ thuộc tính cổng của `scan_en`/`scan_in`/`scan_out` và buộc `scan_en = scan_in = 0` ngay trong netlist, để giữ nguyên tên FF.
  - **Control âm:** đổi 1 cổng `nand2_1` thành `nor2_1` trong netlist thì LEC báo **10 điểm không chứng minh được**, tức là FAIL như mong đợi.
- **Ghi chú:** công cụ `eqy` của YosysHQ được thử trước nhưng không dùng. Nó dựng bài toán với giá trị khởi tạo FF phía RTL là `x`, nên báo "unknown" ở bước cơ sở. Lỗi nằm ở cách dựng bài toán, không phải ở netlist.

### Bước 8. STA trước layout, 3 corner

- **Làm gì:** OpenSTA ([asic/sta.tcl](../asic/sta.tcl)) đọc netlist, SDC và 3 thư viện. Setup kiểm tra ở corner chậm nhất (ss: transistor chậm, 100 °C, 1,60 V), hold ở corner nhanh nhất (ff: −40 °C, 1,95 V), và báo cả tt. Chưa có dây thật nên dùng wire load model "Small" của thư viện; clock lý tưởng. Netlist có scan được phân tích ở 2 chế độ: chức năng (`scan_en = 0`) và dịch scan (`scan_en = 1`, đường Q→SCD giữa hai FF cạnh nhau rất ngắn, dễ vi phạm hold).
- **Tác dụng:** slide "Phân tích thời gian tĩnh" mô tả pre-layout STA là bước front-end để siết ràng buộc hoặc sửa RTL trước khi giao back-end. STA kiểm tra **mọi** đường mà không cần vector, ở các điều kiện PVT khác nhau. Vivado trước đây chỉ cho kết quả trên FPGA.
- **Kết quả, netlist chức năng** (slack, ns):

  | Corner | Setup | Hold |
  |---|---|---|
  | ss 100 °C 1,60 V | **+2,678** | +0,624 |
  | tt 25 °C 1,80 V | +4,858 | +0,272 |
  | ff −40 °C 1,95 V | +5,568 | **+0,147** |

  - Đường setup tệ nhất: `state` → `state` (FSM) ở ss. Đường thanh ghi→thanh ghi chậm nhất cho **Fmax ước lượng ≈ 137 MHz** ở ss, so với yêu cầu 100 MHz.
  - Không vi phạm recovery/removal của reset bất đồng bộ.
  - **Netlist có scan** (`asic/out/8_sta/sta_scan.rpt`), slack setup / hold, ns:

    | Chế độ | ss | tt | ff |
    |---|---|---|---|
    | Chức năng, `scan_en = 0` | +2,347 / +0,792 | +4,882 / +0,379 | +5,587 / +0,213 |
    | Dịch scan, `scan_en = 1` | +3,025 / +0,836 | +4,882 / +0,365 | +5,587 / **+0,195** |

    Setup chức năng giảm 0,33 ns so với netlist không scan, do scan-FF có thời gian setup lớn hơn (mux bên trong). Hold xấu nhất của cả luồng là đường Q→SCD trực tiếp giữa hai FF liền kề trong chuỗi, vẫn còn +0,195 ns.
  - **Ghi chú về cách tách chế độ:** trong `.lib` Sky130, cung kiểm tra setup/hold của chân D và SCD không có điều kiện `when` theo SCE, nên chỉ `set_case_analysis` trên `scan_en` thì OpenSTA vẫn kiểm cả hai chân ở mọi chế độ. Lần chạy đầu vì vậy cho số liệu FUNC và SHIFT giống hệt nhau. Kết luận đạt lúc đó vẫn đúng, vì đó là phân tích bi quan gộp mọi đường, nhưng không phải hai chế độ riêng. Script hiện đặt `set_false_path` tới chân dữ liệu mà FF không lấy mẫu ở chế độ đang xét (FUNC: SCD; SHIFT: D).
- **Vi phạm design rule (ghi lại, không tính đạt/không đạt):** ở corner ss có vi phạm max slew / max fanout / max capacitance trên:
  - `rst_n`: 1 cổng vào kéo 76 chân reset, fanout 76 > 16, slew 1,92 > 1,5 ns;
  - `scan_en`: 76 chân `SCE`;
  - net `_001_`: 1 cổng `nor4_1` yếu kéo khoảng 10 tải.

  Các net fanout lớn này được back-end xử lý bằng cách dựng cây buffer (high-fanout net synthesis, `repair_design`). Timing đã tính với slew xấu này mà vẫn đạt.

### Bước 9. Công suất

- **Làm gì:** chạy riêng netlist trong 2 ms đầu của testbench (reset, T1 ghi, T2 đọc, một phần T3), ghi VCD toàn bộ net, rồi đưa vào OpenSTA (`read_vcd`, `report_power`) ở corner tt.
- **Tác dụng:** hoàn thành bộ ba PPA (Power, Performance, Area) mà slide "Giới thiệu" yêu cầu cân bằng. Dùng hoạt động chuyển mạch thật thay vì giả định.
- **Kết quả** (corner tt, 25 °C, 1,80 V, 100 MHz; `asic/out/8_sta/sta_func.rpt`):

  | Thành phần | Công suất |
  |---|---|
  | Nội (internal) | 316,1 µW |
  | Chuyển mạch (switching) | 7,0 µW |
  | Rò (leakage) | 1,6 nW |
  | **Tổng** | **≈ 323 µW** |

  Hoạt động của 1556/1556 chân lấy từ VCD, không chân nào phải ước lượng. Gần như toàn bộ là công suất nội của FF: chân clock của 76 FF đảo ở 100 MHz, còn logic tổ hợp gần như đứng yên vì bus I2C chỉ chạy 100 kHz. Phân tích không dùng vector (vectorless, tỉ lệ đảo mặc định) cho ≈ 326 µW, gần bằng.
- **Giới hạn:** clock lý tưởng nên chưa có công suất cây clock; chưa có điện dung dây thật. Clock gating sẽ giảm mạnh con số này, vì phần lớn thời gian FSM đứng yên.

### Bước 10. Đặc tả và báo cáo

- `doc/spec.md` mục 8: thêm mục tiêu PPA bằng số cho luồng ASIC và kết quả đạt được.
- Báo cáo `doc/bao_cao_do_an.md` và PDF nộp: **chưa sửa**, chờ nhóm quyết định có thêm chương "Luồng front-end ASIC" hay không.

## 3. Cách chạy lại

```powershell
py -I asic/run_frontend.py                      # toàn bộ bước 1-9
py -I asic/run_frontend.py --steps 4,5,7         # chỉ tổng hợp, scan, LEC
py -I asic/run_frontend.py --gate-seeds 1 --gate-scan-seeds ""   # mô phỏng netlist nhanh hơn
```

Đạt khi `asic/out/summary.json` có `"verdict": "ASIC_FRONTEND_PASSED"`. Mục `INFO` là thông tin tham khảo, không tính đạt/không đạt.

| Công cụ | Phiên bản đã dùng | Lấy ở đâu |
|---|---|---|
| OSS CAD Suite (Yosys 0.71, Icarus 14, Verilator 5.055) | bản portable trong `D:\I2C_IP\tools\oss-cad-suite` | YosysHQ |
| Thư viện Sky130 HD (`.lib` 3 corner, `primitives.v`, `sky130_fd_sc_hd.v`) | gói `sky130_fd_sc_hd.tar.zst` của release `sky130-ff08c23db8359afce3f134c454e7930586d0641c` (fossi-foundation/ciel-releases), giải nén vào `D:\I2C_IP\tools\pdk` | GitHub |
| OpenSTA | 3.2.0, commit `499e6e7` (03/12/2026), build bằng [asic/build_opensta.sh](../asic/build_opensta.sh) vào `D:\I2C_IP\tools\opensta` | parallaxsw/OpenSTA |
| MSYS2 UCRT64 | gcc 14.1, make, tcl 8.6 (đã có sẵn trên máy) | — |

Đường dẫn đổi được bằng biến môi trường `I2C_TOOLS`, `OSS_CAD`, `SKY130_HD`, `OPENSTA`, `MSYS2` (xem đầu `asic/run_frontend.py`). File trung gian lớn (obj Verilator, VCD) nằm trong `asic/out/_work/` và không đưa lên git.

## 4. Các file thêm vào

```
asic/
  run_frontend.py      chạy toàn bộ luồng, ghi asic/out/summary.json
  lint_waiver.vlt      waiver lint có giải thích (bước 1)
  cov_summary.py       tóm tắt coverage cho riêng i2c_master.v (bước 2)
  i2c_master.sdc       ràng buộc thời gian (bước 3)
  synth_sky130.tcl     tổng hợp Yosys lên Sky130 HD (bước 4)
  scan_insert.py       chèn scan chain (bước 5)
  tb_scan_chain.sv     testbench chuỗi scan (bước 5)
  gate_shim.sv         vỏ chạy testbench RTL trên netlist, gắn SVA (bước 6, 9)
  sta.tcl              STA 3 corner + công suất (bước 8, 9)
  build_opensta.sh     build OpenSTA trên Windows/MSYS2
  out/                 kết quả từng bước (1_lint ... 8_sta), summary.json
```

## 5. Chưa làm và giới hạn

- **ATPG** và độ phủ lỗi stuck-at: mới chèn scan và kiểm tra chuỗi.
- **Mô phỏng có trễ (SDF) trước layout:** mô phỏng mức cổng hiện là chức năng (trễ đơn vị); timing do STA đảm nhận.
- **Kiểm tra CDC bằng công cụ:** bộ đồng bộ 2 FF cho SCL/SDA mới được rà bằng mắt và có false path trong SDC.
- **Clock gating, sửa design rule (cây buffer cho `rst_n`, `scan_en`):** để back-end.
- Toàn bộ back-end (floorplan, CTS, route, rút trích RC, DRC/LVS) nằm ngoài phạm vi.
