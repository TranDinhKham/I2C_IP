# Ước lượng tài nguyên phần cứng

Tài liệu này ghi tài nguyên của lõi A theo hai công cụ: **Yosys** dùng để ước lượng nhanh, **Vivado 2023.2** là số chính thức dùng trong báo cáo. Cả hai cùng chạy trên RTL SHA-256 `f7b87e1f2a0895a5e3f800bac042dbb6dd7804eefcb7e49b5656235f5a25ce74`. Hai bộ số được giữ riêng, không cộng hay trộn với nhau.

## 1. Tài nguyên của Artix-7 XC7A35T

| Tài nguyên | Có sẵn |
|---|---|
| LUT | 20 800 |
| Flip-flop | 41 600 |
| CARRY4 | 8 150 |
| I/O (gói CPG236) | 106 |
| BUFG | 32 |

## 2. Kết quả Vivado (số chính thức)

Build X009 ngày 04/12/2026, Vivado 2023.2, part xc7a35tcpg236-1, clock 100 MHz. Report gốc ở `evidence/X009-*`, xem [chỉ mục minh chứng](../evidence/README.md).

| Thiết kế / bước | LUT | FF | Report |
|---|---:|---:|---|
| Lõi `i2c_master`, tổng hợp out-of-context | 89 | 76 | [X009-ip_utilization.rpt](../evidence/X009-ip_utilization.rpt) |
| Top `basys3_top`, sau route | 93 (0,45 %) | 85 (0,20 %) | [X009-post_route_utilization.rpt](../evidence/X009-post_route_utilization.rpt) |

- Timing top sau route: WNS **+5,262 ns**, WHS **+0,174 ns**, TNS/THS 0; DRC và methodology 0 vi phạm ([timing](../evidence/X009-post_route_timing.rpt)). I/O được đặt false path, nên kết luận chỉ áp dụng cho các đường nội bộ; xem [rà soát timing](ra_soat_timing_xdc.md).
- Fmax lõi **215,8 MHz** tính từ WNS +5,367 ns của lõi OOC sau tổng hợp ([X009-ip_fmax.txt](../evidence/X009-ip_fmax.txt)). Đây là ước lượng, không phải Fmax sau route.
- Top dùng 37 I/O (34,9 %) và 1 BUFG.
- Công suất 0,073 W là ước lượng mức tin cậy Low, không có file activity.
- Đã sinh bitstream `X009-basys3_top.bit`; chưa nạp và đo trên board thật.

## 3. Ước lượng Yosys

Script [`fpga/yosys_estimate.ys`](../fpga/yosys_estimate.ys), Yosys 0.71 (gói `yowasp-yosys`), lệnh `synth_xilinx -family xc7`. Chạy từ thư mục gốc gói nộp:

```
yowasp-yosys -s fpga/yosys_estimate.ys
```

| Thiết kế | LUT | FF | CARRY4 | Report |
|---|---:|---:|---:|---|
| Lõi `i2c_master` | 131 (0,63 %) | 76 (0,18 %) | 6 | [yosys_ip_stat.rpt](../fpga/yosys_ip_stat.rpt) |
| Top một byte `basys3_top` | 118 (0,57 %) | 85 (0,20 %) | 11 | [yosys_top_stat.rpt](../fpga/yosys_top_stat.rpt) |
| Top chế độ thanh ghi `basys3_top_reg` | 269 (1,29 %) | 231 (0,56 %) | 25 | [yosys_top_reg_stat.rpt](../fpga/yosys_top_reg_stat.rpt) |

Cột LUT là tổng LUT2–LUT6. Yosys còn sinh thêm 13–20 cell `INV`; Vivado thường gộp chúng vào LUT khác. Top chế độ thanh ghi chưa build bằng Vivado.

**Giới hạn của Yosys:** đây là số ước lượng sau tổng hợp. Vivado tối ưu khác nên số LUT lệch khá nhiều (131 so với 89 ở lõi). Yosys không cho timing và công suất.

### 3.1 Phân bổ flip-flop của lõi

Số FF của lõi là 76 ở cả Yosys lẫn Vivado, khớp với số thanh ghi trong RTL:

| Nhóm thanh ghi | FF |
|---|---|
| Bộ chia tần (`div_cnt`) | 8 |
| Đồng bộ SCL/SDA | 4 |
| FSM: `state`, `phase`, `bit_cnt` | 9 |
| Thanh ghi dịch, đệm ghi, dữ liệu đọc (`shreg`, `wbuf_r`, `rdata`) | 24 |
| Đếm byte, địa chỉ, thanh ghi (`byte_cnt`, `addr_r`, `reg_r`) | 23 |
| Cờ (`rw_r`, `reg_phase`, `scl_oe_r`, `sda_oe_r`, `done`, `ack_err`, `rdata_valid`, `wdata_taken`) | 8 |
| **Tổng** | **76** |

### 3.2 Vì sao top một byte dùng ít LUT hơn lõi

Theo Yosys, top một byte dùng 118 LUT, ít hơn lõi đứng riêng (131 LUT), dù có thêm bộ chống dội và LED. Lý do: top nối cố định `use_reg = 0`, `nbytes = 1`, `reg_addr = 0`. Công cụ lan truyền hằng số và xoá phần logic không bao giờ dùng: đếm byte, thanh ghi địa chỉ, repeated START. Vì vậy số liệu đúng để **đánh giá lõi IP là số của lõi đứng riêng**; số của top chỉ phản ánh bản demo. Top chế độ thanh ghi dùng đủ các tính năng nên lớn hơn hẳn (thêm 2 bộ chống dội và bộ đệm 8 byte).

## 4. Tối ưu đã làm: thu gọn độ rộng bộ đếm

Bản đầu tiên dùng bộ đếm rộng hơn mức cần:
- Bộ chia tần `div_cnt` dùng 16 bit, trong khi `QDIV = 250` chỉ cần 8 bit.
- Bộ chống dội `cnt` dùng 32 bit, trong khi `CNT_MAX = 1 000 000` chỉ cần 20 bit.

Cách sửa: tính độ rộng theo tham số bằng `$clog2`.

```verilog
localparam integer DIV_W = (QDIV > 1) ? $clog2(QDIV) : 1;
reg [DIV_W-1:0] div_cnt;
```

So sánh trước và sau bằng Yosys (giữ phân cấp, không flatten). Đây là số đo trên phiên bản RTL lúc tối ưu, trước khi sửa tick clock stretching, nên chỉ dùng để thấy mức giảm tương đối:

| Khối | FF trước | FF sau | LUT trước | LUT sau | CARRY4 trước | CARRY4 sau |
|---|---|---|---|---|---|---|
| `i2c_master` | 84 | 76 | 138 | 132 | 8 | 6 |
| `debounce` | 36 | 24 | 48 | 31 | 8 | 5 |
| Toàn bộ top | 123 | 103 | 187 | 164 | 16 | 11 |
| **Giảm** | | **−16 %** | | **−12 %** | | **−31 %** |

Lợi ích thêm: khi đổi tham số (ví dụ `SYS_CLK_HZ = 50 MHz` hoặc `I2C_HZ = 400 kHz`), độ rộng bộ đếm tự điều chỉnh, không cần sửa code.
