# Hướng dẫn nghiên cứu và chạy thử lõi I2C Master

> **Vivado nguồn hiện tại — X009, 04/12/2026:** Đã build đúng RTL SHA256 `f7b87e1f2a0895a5e3f800bac042dbb6dd7804eefcb7e49b5656235f5a25ce74`, mã 0; IP OOC **89 LUT/76 FF**, top routed **93 LUT/85 FF**, WNS **+5,262 ns**, WHS **+0,174 ns**, TNS/THS **0**, DRC/methodology **0**. [Report, artifact và phạm vi timing](../evidence/X009-review.md), [summary/hash](../evidence/X009-summary.json). Kết quả timing vẫn theo XDC hiện tại với I/O false path; chưa có số đo board hoặc XSim sau route.

Mục tiêu hiện tại là hiểu thiết kế, tự quan sát mô phỏng và giải thích các kết quả đã có. Định dạng nộp, thông tin bìa và bản báo cáo cuối sẽ làm sau theo kế hoạch của nhóm. Phạm vi đã chốt là nghiên cứu lý thuyết dựa trên mô phỏng, formal và tổng hợp FPGA; mô phỏng mức board được chấp nhận cho phần trình diễn. Không cần board thật để thực hiện lộ trình này.

## 1. Nền kiểm chứng hiện tại

| Phần | Kết quả đã chạy | Nguồn |
|---|---|---|
| Lõi IP | X016: ba seed T1–T21 đạt 2067/2060/2054 phép kiểm, mỗi seed 148 giao dịch, SVA 0, mã 0 | [seed 1](../evidence/X016-final-20261204-234347-ip-seed-1.log), [hồ sơ X016](../evidence/X016-review.md) |
| Timing bus | 11 phép kiểm Standard-mode đạt, gồm chu kỳ SCL, tSU;DAT, tHD;DAT, tVD | [Báo cáo mục 5.3](bao_cao_do_an.md) |
| Mức board | Icarus 10 phép kiểm; Vivado XSim 17 phép kiểm, 3 giao dịch; SVA 0 | [board Icarus](../evidence/X016-final-20261204-234347-board.log), [XSim](../evidence/X016-20261204_234442-summary.json) |
| Cài lỗi | 16 control X016 bắt đúng lỗi mục tiêu; ba mutant RTL viết độc lập | [validation](../evidence/X016-validation.json), [C003](../evidence/C003-review-X016.md) |
| Formal nguồn đúng | 15 assertion an toàn, QDIV=1/2, induction SUCCESS độ dài 23/30 | [Q1](../evidence/X016-final-20261204-234347-formal-q1.log), [Q2](../evidence/X016-final-20261204-234347-formal-q2.log) |
| Top sau place & route | X009: 93 LUT/85 FF, WNS +5,262 ns, WHS +0,174 ns, TNS/THS 0; DRC/methodology 0 | [Hồ sơ X009](../evidence/X009-review.md) |

Các số T005/T009 (733/10 phép kiểm, formal QDIV=2 độ dài 20) và T004 (89 LUT, WNS +5,271 ns) trước đây ghi ở bảng này là mốc lịch sử của nguồn trước X007.

[Kiểm tra nguồn X004](../evidence/X004-source-audit.json) xác nhận các nguồn RTL/TB/FPGA/formal hiện tại vẫn khớp các hash đã dùng trong T009/T004. Lần rà này không chạy lại các kiểm chứng đó; hình board mới được giải mã từ VCD sạch đã có. T005 đã được review chéo đạt và chuyển done.

## 2. Học theo đường đi của một lệnh

Đọc [bảng giao diện](spec.md#2-sơ-đồ-chân), sau đó theo đường `start` trong [RTL](../rtl/i2c_master.v). Khi IDLE, IP chốt địa chỉ, chiều đọc/ghi, thanh ghi và độ dài. Bộ chia tạo từng pha cho FSM; FSM điều khiển kéo thấp hoặc thả SCL/SDA. Khi đọc, mức SDA qua hai FF rồi được dịch vào thanh ghi. Khi xong một byte, `rdata_valid` báo dữ liệu cho phía hệ thống; khi kết thúc qua STOP, `done` lên một chu kỳ.

Cần tự trả lời được:

1. Vì sao đầu ra `sda_oe=0` là **thả dây**, không phải kéo dây xuống 0?
2. Vì sao start đang bận bị bỏ qua? Các tham số được chốt ở đâu?
3. Khi `nbytes=0`, bộ đếm được gán 1 ở đâu?
4. Vì sao một xung `wdata_taken` có thể xuất hiện trước lúc byte được truyền trên bus?
5. Clock hệ thống 100 MHz và SCL gần 100 kHz liên hệ qua QDIV=250 như thế nào?

Nguồn đối chiếu là [đặc tả](spec.md), [top](../fpga/basys3_top.v) và [báo cáo nghiên cứu](bao_cao_do_an.md#3-thiết-kế-lõi-ip).

## 3. Quan sát mô phỏng mức board B1–B4 trước

![Toàn cảnh mô phỏng B1–B4](../evidence/fig/X004-board-B1-B4.png)

| Ca | Lệnh công tắc trong testbench | Byte thực trên bus | Điều cần hiểu |
|---|---|---|---|
| B1 | SW=505A, ghi đến địa chỉ 0x50 | A0/ACK rồi 5A/ACK | Địa chỉ trên dây gồm 7 bit địa chỉ và bit W; rung nút vẫn chỉ tạo một giao dịch |
| B2 | SW=D05A, chọn đọc | A1/ACK rồi 5A/NACK | Master chủ động NACK byte cuối; LED15 không bật, LED thấp có dữ liệu 5A |
| B3 | SW=5133, ghi đến 0x51 không có slave | A2/NACK rồi STOP | Không có slave kéo SDA thấp ở bit thứ chín; IP bật lỗi và LED15 lên 1 |
| B4 | Nhấn reset btnU | Không phát thêm giao dịch | LED về 0000 |

[JSON board](../evidence/X004-board-B1-B4.json) xác nhận ba xung start sau chống dội ở **6,015 / 210,425 / 414,835 µs** và ba cặp START/STOP trên dây. Mốc đổi SW là **2,000 / 206,415 / 410,825 µs**, còn START trên bus là **8,525 / 212,935 / 417,345 µs**. Đây là ba loại mốc khác nhau; không lấy mốc đổi SW làm thời điểm START.

Ở hình tổng quan, xung start một chu kỳ được đánh dấu bằng vạch. Để thấy rung phím rõ hơn, mở [VCD](../evidence/T009-clean-board.vcd), thêm `btnC`, `btnU`, `sw`, `dut.start_pulse`, `scl`, `sda`, `led`, rồi zoom vùng 2–7 µs. Giá trị LED là bus 16 bit: bit 15 lỗi, bit 14 done được giữ, bit 13 busy, tám bit thấp dữ liệu đọc. Các trạng thái done/reset liền nhau có thể rất ngắn trên VCD; log tự kiểm tra và hình tổng quan bổ sung cho nhau.

Trong RTL, `ack_err` được lấy mẫu ở các trạng thái nhận ACK địa chỉ/byte ghi (`S_ADDR_ACK`, `S_WRITE_ACK`). `S_READ_ACK` là lúc master tự phát ACK/NACK sau byte đọc, nên NACK kết thúc đọc không tự bật `ack_err`. Đây là nguyên nhân B2 và B3 có ý nghĩa lỗi khác nhau.

Các nút/công tắc/LED ở đây đều là tín hiệu trong testbench. DB_CNT=200 phục vụ chạy nhanh; không coi thời gian mô phỏng này là đo chống dội của nút thật.

## 4. Sau đó xem T9 và T12 để hiểu giao thức

**T9:** mở [hình đọc tám byte](../evidence/fig/T003-T9.png) và [JSON](../evidence/T003-T9.json). Tìm A8/ACK → REG 10/ACK → repeated START → A9/ACK → tám byte dữ liệu. Master ACK bảy byte đầu, NACK byte cuối. Đối chiếu tám lần `rdata_valid` với dữ liệu đã ghi T8; chú ý `eeprom.master_ack` do slave lấy mẫu từ bus.

**T12:** mở [hình NACK byte thứ ba](../evidence/fig/T003-T12.png). Trên bus chỉ có 78/ACK, A1/ACK, A2/ACK, A3/NACK rồi STOP. `wdata` có thể đã hiện A4/A5 do cơ chế cấp trước vào buffer; điều đó không có nghĩa slave đã nhận A4/A5. Phép kiểm đếm cạnh SCL và byte phía slave mới xác định điểm dừng.

[Giải thích hình và bảng chức năng–test](hinh_dang_song_va_anh_xa_test.md) có các mốc thời gian, dữ liệu và timing đầy đủ.


**Kết quả X007 (mốc lịch sử cùng RTL, trước M1/M2; kết quả hiện tại là X016 ở bảng mục 1):** [seed 1](../evidence/X007-current-20261204-133723-ip-seed-1.log) T1–T20 đạt 2054 phép kiểm/146 giao dịch/34 ô ma trận; [seed 42](../evidence/X007-current-20261204-133723-ip-seed-42.log) và [seed 2026](../evidence/X007-current-20261204-133723-ip-seed-2026.log) T1–T16 đạt 742/736 phép kiểm, mỗi lượt 75 giao dịch. [Board](../evidence/X007-current-20261204-133723-board.log) đạt 10 phép kiểm. Các lượt đúng đều SVA 0, mã 0; [formal QDIV1](../evidence/X007-current-20261204-133723-formal-q1.log)/[QDIV2](../evidence/X007-current-20261204-133723-formal-q2.log) chứng minh 15 safety assertion ở induction length 23/30, mã 0. [Hồ sơ X007](../evidence/X007-review.md) tách probe/negative controls và phiên bản nguồn; task chờ review; [Vivado X009 trên cùng hash RTL đã đạt](../evidence/X009-review.md).

## 5. Chạy lại khi cần thao tác thực tế

Từ thư mục gốc `i2c_master_ip`:

```powershell
.\sim\run_sim.bat board
$LASTEXITCODE
.\sim\run_sim.bat ip
$LASTEXITCODE
```

Board đạt khi có `BOARD TEST PASSED (10 kiem tra)`, SVA 0; IP phải có `ALL TESTS PASSED` với tổng thực tế của seed/mode, SVA 0. 733 là mốc T005/T009, không phải tổng cố định của testbench X007. Cả hai mã thoát phải bằng 0 và không có ERROR/FAILED/TIMEOUT trong chính lượt nguồn đúng. Không chỉ nhìn mã thoát hoặc sự tồn tại của VCD.

Script ghi đè `sim/sim_out`, nên chép log/VCD cần giữ sang `evidence/` với tên có mã lượt chạy trước khi chạy lượt khác; giữ T001/T005/T009 làm mốc so sánh. Muốn mở GTKWave có thể thêm `wave` sau mode, hoặc mở VCD đã lưu mà không chạy mô phỏng lại. Các `.gtkw` T003 mới là danh sách tín hiệu đã tạo, chưa kiểm GUI trong bộ minh chứng này.

Để tái tạo hình board mà không chạy lại testbench:

```powershell
py -I sim/plot_board_vcd.py evidence/T009-clean-board.vcd --output evidence/fig/X004-board-B1-B4.png --json evidence/X004-board-B1-B4.json
```

Đọc [fault T9 cũ/mới](sva.md#51-minh-chứng-trướcsau-cho-ack-byte-cuối-t005) sau khi hiểu nguồn đúng. Log fault có ERROR/FAILED là đúng mục đích của thử nghiệm cài lỗi; không dùng nó làm log hồi quy nguồn đúng.

## 6. Thử nghiệm tiếp theo khi đã nắm ca cơ bản

Các mục dưới từng là đề xuất X004. X007 đã tích hợp dữ liệu/độ dài/seed và probe stretching; xem [hồ sơ X007](../evidence/X007-review.md) cho kết quả thực chạy theo nguồn hiện tại:

| Ưu tiên | Thử nghiệm trên bản sao testbench | Quan sát cần ghi |
|---|---|---|
| 1 | Đổi mẫu dữ liệu thành 00, FF, 55, AA ở độ dài ngắn | Dữ liệu trên SDA và dữ liệu đọc khớp, đủ byte, NACK cuối đúng |
| 2 | So sánh độ dài 1, 2, 8 và 255 byte | Bộ đếm/bắt tay, thời gian giao dịch, byte đầu/cuối và byte bảo vệ |
| 3 | Đổi thời gian stretching hữu hạn của mô hình slave | Khoảng SCL bị giữ thấp tăng, master chờ và dữ liệu vẫn đúng |
| 4 | Thêm cơ chế seed rõ ràng cho chuỗi ngẫu nhiên | Lưu seed, số giao dịch, kết quả và nguồn của từng lượt |

Testbench X007 nhận đúng `+SEED=<số>` (phân biệt hoa/thường), seed trong chính tiến trình initial sinh ngẫu nhiên và in giá trị. `+CORE_ONLY` chỉ chạy T1–T16 để thử seed; mặc định chạy T1–T20, không ép tổng về 733. Chạy `py sim/verify_x007.py` từ gốc IP để có vùng output riêng, nguồn snapshot/hash, lệnh và mã thoát. X007 chờ peer review, mốc 733/10 đã nghiệm thu vẫn được giữ theo phiên bản cũ. Không chạy script X006 trực tiếp sau đổi nguồn: chúng có đường dẫn ghi cố định; dùng bundle lịch sử khi cần tái lập.

XSim sau route là hướng nâng cao có thể dùng netlist/SDF đã có, nhưng chưa chạy và không phải việc bắt buộc cho phạm vi đã chốt. Ngày 04/12 user đã giao quyền chuyển đặt chỗ X003 sang X009. X009 build nguồn mới và lưu routed checkpoint; không tự nghiệm thu phần GUI X003. Vẫn giữ nguyên quy tắc một build Vivado tại một thời điểm, không trộn số X003/T004/X009.

## 7. Khi nào chuyển sang chốt báo cáo

Về kỹ thuật, đã có thiết kế X007 với mô phỏng/formal mới và hình/report/bitstream lịch sử T004–T009. X009 đã build thành công và đối chiếu hash RTL X007; khi đóng gói nguồn mới dùng report/bitstream X009, giữ staging T004 làm lịch sử. Trước khi chốt nội dung, nhóm cần tự chạy/giải thích được B1–B4, T9, T12, lỗi cài vào và sự khác nhau giữa số phép kiểm, giao dịch, assertion và slack timing.

Sau đó mới làm phần trình bày: thống nhất mẫu/định dạng, thông tin bìa, phân công và thời lượng bảo vệ; xuất và kiểm bố cục Word/PDF; đóng gói mã nguồn, log/VCD, ảnh, report/bitstream và bảng chỉ mục theo yêu cầu. Không mở rộng giao diện hoặc tính năng chỉ để tăng số lượng nội dung.

Hiện [evidence/nop-bai/MANIFEST.md](../evidence/nop-bai/MANIFEST.md) mới gom 13 bản sao artifact Vivado đã đối chiếu hash, phục vụ chuẩn bị và nghiên cứu. Thư mục đó chưa phải toàn bộ hồ sơ báo cáo cuối.
