# Ngày 3 — Đặc tả PPA (bước 1), SDC (bước 7), tổng hợp lên thư viện ASIC (bước 8)

Chạy tất cả: `bash chay_tat_ca.sh` (giờ có 10 bước). Lượt chính thức: `ket_qua/ngay3/`.

## 1. Thư viện cell — `TKVMS_LoiIP\tools\sky130hd\`

Repo SkyWater gốc của Google chỉ có metadata `.lib.json`, không có file liberty dựng sẵn; OpenROAD-flow-scripts thì chỉ có corner tt. Vì vậy (bạn đã đồng ý) mình lấy từ **siliconcompiler/lambdapdk** (Apache-2.0, commit `c7e0cb6e…`). Nguồn, commit và SHA256 từng file ghi trong `NGUON.txt`.

| File | Dùng cho |
|---|---|
| `sky130_fd_sc_hd__tt_025C_1v80.lib` | Corner danh định |
| `sky130_fd_sc_hd__ss_n40C_1v40.lib` | Corner chậm nhất: tổng hợp netlist chính |
| `sky130_fd_sc_hd__ff_100C_1v95.lib` | Corner nhanh (hold, rò rỉ cao nhất) |
| `sky130_fd_sc_hd.v`, `primitives.v` | Mô hình cell cho mô phỏng netlist (Ngày 4) |

## 2. Đặc tả — `00_doc/spec.md` + `00_doc/ppa_targets.json`

- Gồm 10 yêu cầu chức năng F1–F10 và **bảng cổng viết lại cho đúng** (bảng trong PDF mục 3.1 bị lệch dòng).
- **Hợp đồng host:** công thức số xung `wdata_taken` = min(n, s + 1) khi bị NACK, đúng như golden model kiểm.
- Bảng thông số bus (ngưỡng / thiết kế / đo), **bảng PPA bằng số** cho ASIC và FPGA, giả định hệ thống, tiêu chí đạt của kiểm chứng.
- **Bảng truy vết** F1–F10 → test / assertion / bin coverage.
- `ppa_targets.json` là **nguồn số liệu duy nhất**: spec trích từ đây và mọi script đều đọc từ đây.

## 3. SDC — `06_asic/constraints/i2c_master.sdc`

| Hạng mục (theo bảng review) | Trước (XDC) | Sau (SDC ASIC) |
|---|---|---|
| Clock | `create_clock` | `create_clock 10 ns` + uncertainty setup 0,25 / hold 0,10 + transition 0,15 |
| Input/output delay | Không có | max 3 ns (30 % chu kỳ), min 0 cho mọi cổng hệ thống; `rst_n` được kiểm như tín hiệu nhả đồng bộ |
| Cổng bất đồng bộ | false path mọi I/O | false path **chỉ** cho `scl_i/sda_i` (vào bộ đồng bộ 2 FF) và `scl_oe/sda_oe` (thông số tính bằng µs), có ghi lý do |
| Load / drive | Không có | `set_driving_cell sky130_fd_sc_hd__buf_2`, `set_load 17,5 fF` |
| Giới hạn thiết kế | Không có | `max_transition 1,5 ns`, `max_fanout 16` |
| Điều kiện vận hành | Không có | Theo từng liberty tt/ss/ff (áp ở STA Ngày 6) |

Review R19 tự đọc **19 cổng** từ RTL và kiểm rằng cổng nào cũng có ràng buộc. Đối chứng âm: xoá `rdata_valid` khỏi SDC thì bị bắt.

**XDC (FPGA) được bổ sung:**
- `set_clock_uncertainty` setup 0,2 / hold 0,05 ns (cả trong `build.tcl` phần OOC);
- `DRIVE 8 SLEW SLOW` cho chân I2C, kèm lý do điện (UM10204: hút ≥ 3 mA tại V_OL ≤ 0,4 V);
- `set_operating_conditions -ambient_temp 25`;
- chú thích vì sao giữ false path cho I/O bất đồng bộ.

⚠ **Chưa chạy Vivado với XDC mới**, vì máy này không có Vivado. Nhóm phải chạy lại `build.tcl` (vốn đã cần chạy lại do RTL đổi SHA ở Ngày 1). Dự kiến WNS giảm khoảng 0,2 ns, từ +5,26 xuống còn khoảng +5,06 ns.

## 4. Tổng hợp ASIC — `06_asic/syn/run_syn_sky130.sh`

Netlist chính được **tổng hợp theo corner chậm nhất ss**, đúng cách làm chuẩn công nghiệp:
- Yosys `synth` → `dfflibmap` → `abc -D 6750` với driver/load lấy theo SDC;
- bỏ cell `lpflow*` và `probe*`;
- `hilomap` + `insbuf` để netlist không còn `assign`.

Sau đó tự kiểm netlist: không còn cell generic, đúng 76 FF, không có latch, không dùng cell cấm, `check -assert` sạch.

| Chỉ tiêu | Đo được | Mục tiêu (`ppa_targets.json`) | Kết quả |
|---|---|---|---|
| Diện tích cell | **4 021 µm²** (428 cell, 62 loại) | ≤ 5 000 µm² | ĐẠT |
| Flip-flop | **76** (68 `dfrtp` + 8 `dfstp`), khớp 76 FF trên FPGA | = 76 | ĐẠT |
| Trễ đường găng ở ss (thanh ghi → thanh ghi) | **6 889 ps** | ≤ 8 750 ps | ĐẠT (dư ~1,9 ns) |
| Rò rỉ tt / ss / ff | **1,67 nW** / 0,09 nW / 4,7 µW | tt ≤ 50 nW | ĐẠT |
| Netlist sạch | không cell generic / latch / cell cấm, `check` 0 vấn đề | — | ĐẠT |

Ước lượng trễ khi ánh xạ lại độc lập theo từng corner: **tt 2,15 ns · ss 6,89 ns · ff 1,31 ns.**

### Phát hiện trong quá trình làm

Lần chạy đầu ánh xạ theo tt với `-D 10000`. Kết quả 2,1 ns ở tt nhưng **9,5 ns ở ss**, vượt ngân sách mình đặt lúc đó (6,75 ns). Mình phân tích đường găng bằng ABC `stime -p` và thấy:

1. Đường găng là **thanh ghi → thanh ghi** (`byte_cnt[4]` → so sánh byte cuối → logic chọn FSM → mux → D của FF). Đường từ cổng vào không phải đường găng. Ngưỡng 6,75 ns là ngân sách cho đường từ cổng vào, áp lên đường reg→reg là sai loại. Ngân sách đúng cho reg→reg ở ss là 10 − 0,25 − 1,0 = **8,75 ns**.
2. Chuyển sang tổng hợp theo ss với `-D 6750` thì ABC đạt **6,89 ns** (đây là "sàn" cấu trúc, vì `-D 5000` cũng không thấp hơn). Diện tích chỉ tăng 4 % (3 837 → 4 021 µm²).

Script báo cáo **tự đọc điểm bắt đầu của đường găng**. Nếu đó là cổng vào thì nó áp ngân sách 6,75 ns, tức không thể "qua" bằng cách dùng nhầm ngưỡng. Setup/hold đầy đủ ở 3 corner sẽ kiểm bằng OpenSTA ở Ngày 6.

## 5. Pipeline `chay_tat_ca.sh` — 10 bước

Lượt `ket_qua/ngay3/`: **10/10 bước ĐẠT, REVIEW PASSED 45/45**, tổng 1 463 s (~24 phút; lượt này chạy song song với việc dựng Ngày 4 nên chậm hơn).

Mục review mới:

| Mã | Nội dung | Kết quả |
|---|---|---|
| R18 | Tổng hợp sky130 đạt mọi mục tiêu PPA | ĐẠT — 4 021 µm², 76 FF, 6 889 ps, 1,67 nW |
| R19 | SDC ràng buộc **mọi** cổng (tự đọc từ RTL) | ĐẠT — 19/19 cổng |
| R20 | Tài nguyên FPGA (Yosys) trong mục tiêu | ĐẠT — 139 LUT / 76 FF (≤ 150 / ≤ 100) |

## 6. Sửa ngay sau Ngày 3 (phát hiện khi làm Ngày 4)

Script tổng hợp ban đầu có `splitnets -ports` (tách bus thành từng bit) và `opt_clean -purge` (xoá tên thanh ghi). Netlist như vậy vẫn đúng nhưng khó dùng: TB không nối được bus, còn LEC và báo cáo STA không có tên thanh ghi. Đã bỏ cả hai từ Ngày 4. Netlist mới: 430 cell / 4 028,9 µm² (+2 cell, +7,5 µm² so với 428 / 4 021,4; có lẽ do buffer giữ tên thanh ghi); FF, đường găng ss (6 889 ps) và rò rỉ gần như không đổi — vẫn đạt mọi mục tiêu.

## 7. Còn lại

- Chạy lại Vivado (`build.tcl`) với RTL mới và XDC mới trên máy của Hoàng.
- Ngày 4: mô phỏng netlist sky130 (GLS) bằng `tools/sky130hd/*.v`, LEC giữa RTL và netlist, XSim timesim với SDF.
- Ngày 6: OpenSTA (setup/hold tt/ss/ff, công suất động so với mục tiêu ≤ 0,5 mW, đường từ cổng vào ≤ 6,75 ns).
