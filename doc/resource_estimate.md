# Ước lượng tài nguyên phần cứng

> **Vivado nguồn hiện tại — X009, 04/12/2026:** Đã build đúng RTL SHA256 `f7b87e1f2a0895a5e3f800bac042dbb6dd7804eefcb7e49b5656235f5a25ce74`, mã 0; IP OOC **89 LUT/76 FF**, top routed **93 LUT/85 FF**, WNS **+5,262 ns**, WHS **+0,174 ns**, TNS/THS **0**, DRC/methodology **0**. [Report, artifact và phạm vi timing](../evidence/X009-review.md), [summary/hash](../evidence/X009-summary.json). Kết quả timing vẫn theo XDC hiện tại với I/O false path; chưa có số đo board hoặc XSim sau route.

> **Phiên bản nguồn — 04/12/2026:** Các bảng T004/T005/T009 và tọa độ dòng mã lịch sử bên dưới thuộc nguồn trước X007; kết quả nguồn hiện tại nằm trong cập nhật X009 ở đầu tài liệu. RTL chính hiện đã sửa tick stretching và testbench đã bổ sung T17–T20; xem [hồ sơ X007](../evidence/X007-review.md) cho hash, hồi quy/formal mới và giới hạn. X009 đã có build Vivado/tài nguyên/timing sau route cho đúng hash RTL X007; xem [kết quả X009](../evidence/X009-review.md). Các bảng T004 bên dưới vẫn là số lịch sử. Các nhận xét về phần test còn thiếu ở mốc cũ cần đối chiếu cập nhật X007.

> **Yosys trên nguồn hiện tại — C002, 04/12/2026:** chạy lại [script](../fpga/yosys_estimate.ys) bằng Yosys 0.71 trên RTL `f7b87e1f…`: lõi riêng **131 LUT / 76 FF / 6 CARRY4**, top demo **118 LUT / 85 FF / 11 CARRY4**. Report ở [fpga/yosys_ip_stat.rpt](../fpga/yosys_ip_stat.rpt), [fpga/yosys_top_stat.rpt](../fpga/yosys_top_stat.rpt), [log](../evidence/C002-yosys.log). Các bảng Yosys bên dưới (132/117 LUT) là số nguồn trước X007, report gốc lưu ở [IP](../evidence/C002-yosys_ip_stat-truoc-X007.rpt) và [top](../evidence/C002-yosys_top_stat-truoc-X007.rpt).

## 1. Phương pháp

Số liệu trong tài liệu này lấy từ **Yosys 0.71** (gói `yowasp-yosys`), lệnh `synth_xilinx -family xc7`, nhắm tới **Artix-7 XC7A35T-1CPG236C** (chip trên board Basys 3).

- Script: [`fpga/yosys_estimate.ys`](../fpga/yosys_estimate.ys)
- Báo cáo gốc: `fpga/yosys_ip_stat.rpt`, `fpga/yosys_top_stat.rpt`
- Chạy lại bằng lệnh (đứng trong thư mục `i2c_master_ip`):

```
yowasp-yosys -s fpga/yosys_estimate.ys
```

**Giới hạn của Yosys:**
- Đây là **số ước lượng sau tổng hợp**. Vivado tối ưu khác Yosys, nên số LUT có thể lệch vài chục phần trăm.
- Yosys **không cho** timing (Fmax, WNS) và công suất. Những số này phải lấy từ Vivado bằng [`fpga/build.tcl`](../fpga/build.tcl).
- Cột LUT dưới đây là tổng LUT2–LUT6. Ngoài ra Yosys còn sinh khoảng 13–18 cell `INV`. Vivado thường gộp các cell này vào LUT khác hoặc biến thành LUT1.

## 2. Tài nguyên của Artix-7 XC7A35T

| Tài nguyên | Có sẵn |
|---|---|
| LUT | 20 800 |
| Flip-flop | 41 600 |
| CARRY4 | 8 150 |
| I/O (gói CPG236) | 106 |
| BUFG | 32 |

## 3. Kết quả

### 3.1 Lõi IP `i2c_master` (đứng riêng)

Tổng hợp riêng lõi IP, không tính bộ đệm I/O và BUFG:

| Tài nguyên | Số lượng | % XC7A35T |
|---|---|---|
| LUT | 132 | 0.63 % |
| Flip-flop (FDCE + FDPE) | 76 | 0.18 % |
| CARRY4 | 6 | 0.07 % |
| MUXF7 | 1 | – |

Số FF khớp với số thanh ghi trong RTL. Phân bổ cụ thể:

| Nhóm thanh ghi | FF |
|---|---|
| Bộ chia tần (`div_cnt`) | 8 |
| Đồng bộ SCL/SDA | 4 |
| FSM: `state`, `phase`, `bit_cnt` | 9 |
| Thanh ghi dịch, đệm ghi, dữ liệu đọc (`shreg`, `wbuf_r`, `rdata`) | 24 |
| Đếm byte, địa chỉ, thanh ghi (`byte_cnt`, `addr_r`, `reg_r`) | 23 |
| Cờ (`rw_r`, `reg_phase`, `scl_oe_r`, `sda_oe_r`, `done`, `ack_err`, `rdata_valid`, `wdata_taken`) | 8 |
| **Tổng** | **76** |

### 3.2 Top-level Basys 3 (IP + chống dội + LED + I/O)

| Tài nguyên | Số lượng | % XC7A35T |
|---|---|---|
| LUT | 117 | 0.56 % |
| Flip-flop | 85 | 0.20 % |
| CARRY4 | 11 | 0.13 % |
| I/O | 37 (19 vào, 16 ra, 2 hai chiều) | 34.9 % |
| BUFG | 1 | 3.1 % |

**Nhận xét:** top-level dùng **ít LUT hơn nhưng nhiều FF hơn** lõi IP đứng riêng: 117/85 so với 132/76. Đây là hai kết quả Yosys trong [report IP](../fpga/yosys_ip_stat.rpt) và [report top](../fpga/yosys_top_stat.rpt), đã đối chiếu trong [T008](../evidence/T008-source-check.log).
- Lý do: trong cấu hình top demo được mô phỏng ở mức board, các ngõ vào `use_reg = 0`, `nbytes = 1`, `reg_addr = 0` được nối cố định.
- Công cụ tổng hợp lan truyền hằng số (constant propagation) và xóa toàn bộ phần logic không bao giờ được dùng: đếm byte, thanh ghi địa chỉ, repeated START.
- Vì vậy số liệu đúng để **đánh giá lõi IP là mục 3.1**. Số liệu mục 3.2 chỉ phản ánh bản demo.

## 4. Tối ưu: thu gọn độ rộng bộ đếm

Bản đầu tiên dùng bộ đếm rộng hơn mức cần thiết:
- Bộ chia tần `div_cnt` dùng 16 bit, trong khi `QDIV = 250` chỉ cần 8 bit.
- Bộ chống dội `cnt` dùng 32 bit, trong khi `CNT_MAX = 1 000 000` chỉ cần 20 bit.

Cách sửa: tính độ rộng tự động theo tham số bằng `$clog2`.

```verilog
localparam integer DIV_W = (QDIV > 1) ? $clog2(QDIV) : 1;
reg [DIV_W-1:0] div_cnt;
```

So sánh trước và sau (tổng hợp giữ nguyên cấu trúc phân cấp, không flatten):

| Khối | FF trước | FF sau | LUT trước | LUT sau | CARRY4 trước | CARRY4 sau |
|---|---|---|---|---|---|---|
| `i2c_master` | 84 | 76 | 138 | 132 | 8 | 6 |
| `debounce` | 36 | 24 | 48 | 31 | 8 | 5 |
| Toàn bộ top | 123 | 103 | 187 | 164 | 16 | 11 |
| **Giảm** | | **−16 %** | | **−12 %** | | **−31 %** |

Số 145/145 và 9/9 là kết quả chức năng lịch sử của bước tối ưu, chưa có log riêng trong bộ minh chứng hiện tại. Hồi quy hiện tại sau T005 đạt **733 phép kiểm IP / 10 phép kiểm board**, SVA 0 và mã thoát 0: [IP sạch T009](../evidence/T009-clean-ip.log), [board sạch T009](../evidence/T009-clean-board.log). Không so trực tiếp tổng phép kiểm cũ/mới để suy ra thay đổi chức năng.

Một lợi ích nữa: khi đổi tham số (ví dụ `SYS_CLK_HZ = 50 MHz` hoặc `I2C_HZ = 400 kHz`), độ rộng bộ đếm tự điều chỉnh theo, không cần sửa code.

## 5. Kết quả Vivado đã chạy trong T004

Vivado 2023.2 Build 4029153 đã tổng hợp lõi OOC và triển khai top đến bitstream trên xc7a35tcpg236-1. Số liệu Yosys ở trên được giữ riêng để so sánh với các bước của Vivado, không cộng/trộn tài nguyên giữa hai công cụ.

| Thiết kế / bước | LUT | FF | Nguồn |
|---|---:|---:|---|
| Lõi i2c_master, sau synthesis OOC | 98 | 76 | [IP utilization T004](../evidence/T004-ip_utilization.rpt) |
| Top basys3_top, sau route | 89 | 85 | [Post-route utilization T004](../evidence/T004-post_route_utilization.rpt) |

[Timing top sau route](../evidence/T004-post_route_timing.rpt) ghi WNS +5,271 ns, WHS +0,139 ns, TNS/THS 0 ở clock 100 MHz. DRC và methodology đều 0 vi phạm. I/O được đặt false path nên kết luận chỉ áp dụng các đường nội bộ được phân tích; xem [rà soát timing](ra_soat_timing_xdc.md).

[Fmax lõi 252,8 MHz](../evidence/T004-ip_fmax.txt) là ước lượng sau synthesis OOC, có cảnh báo thiếu HD.CLK_SRC, không phải Fmax sau route. [Power 0,073 W](../evidence/T004-post_route_power.rpt) chỉ là ước lượng Low confidence, không có activity file. [Bitstream](../evidence/T004-basys3_top.bit) đã sinh, không có phép đo hoặc nạp board thật trong phạm vi đề tài.