# Ngày 6 — STA trước layout (bước 11) + timing repair

Chạy tất cả: `bash chay_tat_ca.sh` (12 bước). Lượt chính thức: `ket_qua/ngay6/`.

## 1. Quyết định công cụ

Máy không có WSL/OpenSTA. Nhóm chọn **tự viết STA bằng Python** (`06_asic/sta/sta.py`), không cài thêm gì.

| Hạng mục | `sta.py` |
|---|---|
| Trễ / slew | Bảng NLDM 2 chiều của liberty, trục đọc từ `lu_table_template`, nội suy song tuyến; cạnh lên/xuống riêng theo `timing_sense`; max và min tách riêng |
| Tải | Tổng điện dung chân vào + `set_load`; **không có tải dây** (trước layout) |
| Clock | Lý tưởng (trước CTS), `set_clock_transition`, uncertainty setup/hold |
| Kiểm tra | setup / hold (chân D), recovery / removal (`RESET_B`/`SET_B`), cổng ra + output delay, false path |
| DRV | max transition (SDC và liberty), max capacitance, max fanout |
| Công suất | Rò rỉ + nội tại (bảng `internal_power`) + chuyển mạch; hệ số hoạt động **từng net đo bằng GLS** (mục 6), α = 0,1 chỉ dùng làm trường hợp xấu |

**Hạn chế (ghi rõ trong báo cáo):** đây không phải công cụ công nghiệp và chưa được đối chiếu với OpenSTA. Mức tin cậy dựa trên: tra trực tiếp bảng liberty khớp (vd `dfstp_1` clk→Q ở ss = 2,32 ns, đúng như bảng); phần tổ hợp của đường găng khớp với ABC (6,78 so với 6,89 ns); và các check đã có đối chứng (xem mục 3).

## 2. Kết quả STA đầu tiên trên netlist tổng hợp (100 MHz, mọi corner)

| Corner | Setup WNS | Hold WNS | Removal WNS | DRV |
|---|---|---|---|---|
| tt | +5,201 | +0,108 | +0,169 | 0 |
| **ss** (−40 °C, 1,40 V) | **−0,416** | +0,539 | **−0,490** | 2 |
| ff | +5,693 | +0,053 | +0,172 | 0 |

**Bài học:** ngưỡng ABC ở Ngày 3 (8,75 ns cho đường reg→reg, dự trữ 1 ns cho clk→Q + setup) là **quá lạc quan** với corner ss. Riêng clk→Q của `dfstp` ở ss đã là 2,3–2,6 ns. Đây là lý do phải có STA thật.

## 3. Lỗi của chính STA đã bắt được trong quá trình

- **Parser SDC** đọc `[get_ports rst_n]` thành tên `rst_n]`, nên `rst_n` mất input delay và **toàn bộ check recovery/removal bị bỏ qua lặng lẽ**. Mình phát hiện vì thư viện có arc recovery/removal mà báo cáo không có dòng nào. Đã sửa.
- **Removal −0,49 ns** là do mô hình chứ không do thiết kế. SDC `-min 0` cho `rst_n` giả định reset nhả đúng tại cạnh clock. Spec quy định `rst_n` đến từ Q của FF bộ đồng bộ reset, nên ở ss nó chỉ nhả sau clk→Q ≈ 2 ns. Một hằng số trong SDC không thể đúng cho mọi corner (công cụ công nghiệp dùng SDC theo corner). SDC được bổ sung chỉ thị `# STA_DRIVEN_BY_FF rst_n sky130_fd_sc_hd__dfrtp_1`, khai báo tường minh và kèm giải thích.

## 4. Timing repair — `06_asic/sta/repair.py`

Thuật toán tham lam: mỗi nước đi được thử trên bản sao, chấm điểm bằng STA 3 corner (ưu tiên hold ≥ 0, rồi DRV, rồi WNS, rồi TNS), và **chỉ giữ khi cải thiện**.

| Nước đi | Ý nghĩa |
|---|---|
| Buffer fanout | Net có fanout > 16 (trừ clk) được chia nhóm, mỗi nhóm 1 `buf_8`: `rst_n` (76 chân reset), `scan_en` (76 chân SCE) |
| Đổi cỡ | Thay cell bằng cỡ lớn hơn cùng họ, cùng chân |
| FF set → reset | `dfstp` → `inv → dfrtp → inv` (FF lưu giá trị đảo; với scan FF đảo cả SCD). Clk→Q cạnh lên ở ss: 2,61 → ~1,4 ns |
| Phân rã cổng | `or4` → cây `or2`… (thử nhưng **xấu hơn**, không được chọn) |

Kết quả với mục tiêu theo corner (tt/ff 10 ns, ss 10,526 ns):

| Netlist | Ban đầu | Nước đi được giữ | Sau repair |
|---|---|---|---|
| Chức năng (sau tổng hợp) | setup ss +0,110, hold ff +0,053, **DRV 5** (fanout `rst_n` = 76) | 5 `buf_8` cho `rst_n`; 1 lần đổi cỡ `clkbuf_1 → clkbuf_2` | setup +0,110, hold +0,053, DRV 0 |
| Scan (sau chèn scan) | setup ss **−0,098**, DRV 1 (fanout `scan_en` = 76) | 5 `buf_8` cho `scan_en`; 1 FF `sdfstp` (`scl_sync[1]`) → inv + `sdfrtp` + inv | setup +0,023, hold +0,100, DRV 0 |

Mỗi lần repair đều được kiểm lại tương đương. LEC RTL ↔ netlist chức năng là 81/81. LEC RTL ↔ netlist scan (scan tắt) là 81/81. GLS và vector ATPG trên netlist scan đều đạt.

**Lỗi đã bắt khi chạy thử:** repair netlist scan đặt tên buffer `rpr_fo0`, trùng với buffer có sẵn từ lần repair netlist chức năng, nên Yosys từ chối đọc netlist. `repair.py` giờ sinh tên cell và net mới bằng `fresh()`, có kiểm tra trùng với toàn netlist.

## 5. Quyết định mục tiêu theo corner (nhóm chọn)

Netlist **có scan** (bản signoff) vẫn thiếu 0,39 ns ở 100 MHz tại ss_n40C_1v40. Các cách đã thử:
- **Scan FF có setup cạnh xuống 2,12 ns ở ss** (FF thường 0,84 ns) vì mux nằm trước D;
- Đổi cỡ vẫn kẹt ở −0,394 ns;
- Phân rã `or4` cho −0,51 ns (xấu hơn);
- Scan kiểu mux rời (`mux2` + `dfrtp`) cho −0,52 ns (xấu hơn).

→ **Nhóm chọn: 100 MHz ở tt/ff, ≥ 95 MHz ở ss_n40C_1v40** (corner điện áp thấp 1,40 V, dưới dải 1,8 V ± 10 %). Quyết định ghi trong `ppa_targets.json` (`clock_mhz_by_corner`) và `spec.md`. Mọi script đọc chu kỳ từng corner qua `06_asic/corners.sh`, không có số viết cứng.

## 6. Kết quả cuối

Netlist scan (bản signoff), mục tiêu theo corner:

| Corner | Mục tiêu | Setup WNS | Hold WNS | Recovery | Removal | DRV | Fmax ước lượng |
|---|---|---|---|---|---|---|---|
| tt_025C_1v80 | 100 MHz | +5,260 | +0,147 | +9,103 | +0,387 | 0 | 211 MHz |
| ss_n40C_1v40 | 95 MHz | +0,023 | +0,437 | +7,859 | +1,345 | 0 | 95 MHz |
| ff_100C_1v95 | 100 MHz | +5,743 | +0,100 | +9,323 | +0,246 | 0 | 235 MHz |

Netlist chức năng: tt +5,239 / ss +0,110 / ff +5,725 ns setup; hold nhỏ nhất +0,053 ns (ff); DRV 0.

**Công suất động: thêm phép đo hoạt động (nhóm chọn).**
- Với α = 0,1 cho mọi net, công suất động ở tt của netlist scan là **0,580 mW**, vượt mục tiêu 0,5 mW.
- Nhóm chọn đo hệ số hoạt động từ mô phỏng thay vì nâng mục tiêu.
- `06_asic/sta/gen_act_probe.py` sinh module `act_probe`: mỗi net của netlist có một `always @(net)` đếm số lần đổi. Cách này tương tự SAIF nhưng không cần VCD; VCD toàn netlist cho 7 triệu chu kỳ sẽ lên tới hàng GB.
- Chạy GLS netlist scan ở chế độ chức năng (`*_scan_func.v`), TB seed 42 `+CORE_ONLY`: 7 107 112 chu kỳ, 485 net, TB đạt 754/754, mô hình chuẩn đạt.
- Hệ số hoạt động trung bình là **0,026** lần đổi/chu kỳ, thấp hơn 4 lần so với giả định 0,1. Net hoạt động nhiều nhất là bộ chia `div_cnt[0]` (≈ 1/chu kỳ).
- Công suất động ở tt là **0,455 mW ≤ 0,5 mW**, gồm 0,385 mW nội tại (phần lớn ở chân clock của 76 FF) và 0,070 mW chuyển mạch. Ở ff là 0,586 mW (tham khảo).
- Hạn chế: mô phỏng zero-delay đếm cả glitch trong cùng một bước thời gian, nên kết quả hơi bi quan. TB gần như luôn bận, nên đây là công suất khi hoạt động, không phải khi nghỉ.

R24 trong review kiểm tra: công suất lấy từ mô phỏng, không có net nào thiếu số liệu, và không vượt `dynamic_tt_mw_max`.

## 7. Pipeline

`bash chay_tat_ca.sh ket_qua/ngay6`: 12/12 bước đạt trong 1 589 s; **REVIEW PASSED 49/49**, có R24 mới (STA 3 corner, repair, công suất đo bằng GLS). Diện tích sau repair là 4 105,2 µm². Các kết quả của Ngày 1–5 (lint, LEC, GLS, DFT, coverage, mutation) vẫn giữ nguyên.
