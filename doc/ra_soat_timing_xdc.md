# Rà soát ràng buộc XDC và phạm vi diễn giải timing

Tài liệu trả lời câu 3 ở mục 10 của [kế hoạch kiểm chứng](noi_bo/ke_hoach_kiem_chung_fpga.md). Căn cứ: [basys3.xdc](../fpga/basys3.xdc), [basys3_top.v](../fpga/basys3_top.v), [i2c_master.v](../rtl/i2c_master.v), [debounce.v](../fpga/debounce.v), [build.tcl](../fpga/build.tcl). Các mục 1–5 là rà soát mã trước khi build. Mục 6 đối chiếu với report thật của lượt build X009 (04/12/2026) và nêu các ngoại lệ timing còn giữ nguyên.

## 1. Từng nhóm ràng buộc so với RTL

| Ràng buộc | Đường tín hiệu trong RTL | Đánh giá |
|---|---|---|
| `create_clock` 10 ns trên `clk` | Toàn bộ thanh ghi chạy chung một clock 100 MHz | Đúng. Thiết kế chỉ có một miền clock |
| False path từ `i2c_scl`, `i2c_sda` | Qua bộ đồng bộ 2 FF `scl_sync`, `sda_sync` (`i2c_master.v:101-112`) | Đúng |
| False path từ `btnC` | Qua bộ đồng bộ 2 FF và bộ chống dội trong `debounce.v` | Đúng |
| False path từ `btnU` | Reset kích bất đồng bộ, nhả đồng bộ qua `rst_sync` (`basys3_top.v:33-38`) | Đúng. Đường từ `rst_sync[1]` tới các FF vẫn được phân tích recovery/removal |
| False path từ `sw[*]` | **Không qua bộ đồng bộ.** Đi thẳng vào `addr_r`, `rw_r`, `reg_r`, `wbuf_r`, `shreg`, được chốt khi `start` lên (`i2c_master.v:162-173`) | Đúng **với điều kiện** SW đứng yên lúc chốt. `start_pulse` đến sau khoảng 10 ms chống dội kể từ lúc nhấn BTNC, nên chỉ cần người dùng không gạt SW trong khoảng đó |
| False path tới `led[*]`, `i2c_scl`, `i2c_sda` | Ngõ ra từ thanh ghi, tín hiệu chậm (LED, I2C 100 kHz) | Đúng |

## 2. WNS/WHS nói lên điều gì

Vì các đường I/O được đặt false path, WNS/WHS sau route phản ánh **các đường timing nội bộ được phân tích** trong miền `sys_clk_pin`, gồm đường dữ liệu và nhóm async reset được liệt kê trong report. Đây là phạm vi dùng để đánh giá logic nội bộ ở clock 100 MHz, không bao gồm timing I/O đã loại trừ.

Khi đưa vào báo cáo, ghi đủ ba ý:

1. Timing của I/O không được phân tích. Ở SCL 100 kHz, chu kỳ bus 10 µs lớn hơn trễ I/O hàng nghìn lần.
2. Giả định: SW được đặt trước khi nhấn BTNC và không gạt trong 10 ms sau đó.
3. Clock hệ thống 100 MHz (chu kỳ 10 ns) và SCL 100 kHz là hai đại lượng khác nhau. WNS chỉ nói về clock hệ thống.

Fmax ở phần 1 của `build.tcl` tính bằng 1/(T − WNS) từ tổng hợp out-of-context. Đây là **ước lượng sau synthesis**, không phải sau route.

## 3. Report phải đọc trước khi kết luận

| Report | Xem gì | Có trong `build.tcl` |
|---|---|---|
| `post_route_timing.rpt`, phần `check_timing` ở đầu | `no_clock`, `unconstrained_internal_endpoints`, `multiple_clock` đều bằng 0 | Có |
| `post_route_timing.rpt`, phần Design Timing Summary | WNS, TNS, WHS, THS; số endpoint vi phạm | Có |
| `post_route_clock_interaction.rpt` | Chỉ có một cặp `sys_clk_pin → sys_clk_pin`, không có đường liên miền ngoài dự kiến | **Mới thêm** |
| `post_route_methodology.rpt` | Cảnh báo TIMING-* và các cảnh báo về reset/đồng bộ. Mỗi cảnh báo phải được giải thích hoặc sửa | **Mới thêm** |
| `post_route_drc.rpt` | Không có lỗi DRC mức Error | Có |
| `post_route_io.rpt` | Chân, IOSTANDARD, PULLUP khớp XDC | Có |

Hai report mới được thêm vào `build.tcl` ngay sau `report_io`:

```tcl
report_clock_interaction -file [file join $outdir post_route_clock_interaction.rpt]
report_methodology       -file [file join $outdir post_route_methodology.rpt]
```

## 4. Điểm cần ghi vào phần giới hạn

- `PULLUP true` trên JA1/JA2 là điện trở kéo lên yếu bên trong FPGA, cỡ vài chục kΩ. Với tải bus vài chục pF, thời gian lên có thể vượt giới hạn tr ≤ 1 µs của Standard-mode. Trên board thật cần thêm điện trở 4,7 kΩ ra ngoài, như XDC và kế hoạch §9 đã ghi. Mô phỏng dùng `pullup` lý tưởng nên không thấy hiện tượng này.
- Nếu sau này mở rộng top để SW đổi trong lúc giao dịch, ví dụ demo EEPROM của hướng C, thì phải thêm bộ đồng bộ hoặc chốt SW, rồi rà lại false path trên `sw[*]`.

## 5. Đề xuất sửa XDC

Không cần sửa XDC. Ràng buộc hiện tại khớp với RTL, chỉ cần ghi rõ giả định ở mục 2. Phép thử chấp nhận khi có Vivado (task T004):

- `check_timing` không có endpoint thiếu ràng buộc.
- `report_clock_interaction` chỉ có một miền clock.
- WNS ≥ 0 và WHS ≥ 0.

## 6. Đối chiếu report thật X009 ngày 04/12/2026

Vivado 2023.2 Build 4029153 đã triển khai `basys3_top` trên `xc7a35tcpg236-1` đến bitstream, trên RTL SHA-256 `f7b87e1f…`. Log kết thúc mã 0. Report gốc ở `evidence/X009-*`.

| Kiểm tra | Kết quả thực tế | Minh chứng |
|---|---|---|
| Clock | sys_clk_pin, 10 ns, 100 MHz | [post_route_timing](../evidence/X009-post_route_timing.rpt) |
| Setup | WNS +5,262 ns, TNS 0, endpoint vi phạm 0 / 201 | như trên, Design Timing Summary |
| Hold | WHS +0,174 ns, THS 0, endpoint vi phạm 0 / 201 | như trên |
| Check_timing | no_clock 0; unconstrained_internal_endpoints 0; multiple_clock 0; loops 0 | như trên, đầu report |
| Các port có ngoại lệ | 20 input và 13 output không có delay vì đã khai báo false path; số port thiếu delay mà không có false path là 0 | như trên, mục no_input_delay / no_output_delay |
| Clock interaction | Chỉ sys_clk_pin → sys_clk_pin, Clean / Timed | [clock_interaction](../evidence/X009-post_route_clock_interaction.rpt) |
| DRC | 0 vi phạm | [drc](../evidence/X009-post_route_drc.rpt) |
| Methodology | 0 vi phạm | [methodology](../evidence/X009-post_route_methodology.rpt) |
| Utilization top sau route | 93 LUT, 85 FF, 37 IOB, một BUFGCTRL | [utilization](../evidence/X009-post_route_utilization.rpt) |

Phạm vi kết luận: các đường nội bộ được công cụ phân tích đáp ứng ràng buộc 100 MHz trong lượt route này. Ngoài nhóm setup/hold, report còn có nhóm async reset; không nói tất cả I/O đã được kiểm timing. Giữ nguyên giả định SW đứng yên khi chốt lệnh; không suy ra sườn bus hoặc hoạt động vật lý từ slack. No_clock/unconstrained_internal_endpoints bằng 0 không xoá bỏ phạm vi loại trừ do false path.

**Cảnh báo đã đọc** (đếm trong [X009-summary.json](../evidence/X009-summary.json)): không có ERROR hay CRITICAL WARNING. Các WARNING gồm Synth 8-7080 (không chia synthesis song song cho thiết kế nhỏ), filemgmt 56-12 (bỏ qua lần thêm lại cùng tệp RTL), Synth 8-3917 (LED[12:8] hằng 0 theo top) và Timing 38-242. Cảnh báo cuối thuộc lõi **OOC sau tổng hợp**: HD.CLK_SRC chưa đặt nên chưa ước lượng clock delay/skew vật lý. Vì vậy `X009-ip_fmax.txt` ghi 215,8 MHz chỉ là ước lượng từ WNS +5,367 ns của lõi, không phải Fmax sau route; nó tách khỏi bằng chứng timing top sau route ở bảng trên.
