# Phản biện độ phủ của bộ test lõi I2C Master

> **Vivado nguồn hiện tại — X009, 04/12/2026:** Đã build đúng RTL SHA256 `f7b87e1f2a0895a5e3f800bac042dbb6dd7804eefcb7e49b5656235f5a25ce74`, mã 0; IP OOC **89 LUT/76 FF**, top routed **93 LUT/85 FF**, WNS **+5,262 ns**, WHS **+0,174 ns**, TNS/THS **0**, DRC/methodology **0**. [Report, artifact và phạm vi timing](../evidence/X009-review.md), [summary/hash](../evidence/X009-summary.json). Kết quả timing vẫn theo XDC hiện tại với I/O false path; chưa có số đo board hoặc XSim sau route.

> **Phiên bản nguồn — 04/12/2026:** Các bảng T004/T005/T009 và tọa độ dòng mã lịch sử bên dưới thuộc nguồn trước X007; kết quả nguồn hiện tại nằm trong cập nhật X009 ở đầu tài liệu. RTL chính hiện đã sửa tick stretching và testbench đã bổ sung T17–T20; xem [hồ sơ X007](../evidence/X007-review.md) cho hash, hồi quy/formal mới và giới hạn. X009 đã có build Vivado/tài nguyên/timing sau route cho đúng hash RTL X007; xem [kết quả X009](../evidence/X009-review.md). Các bảng T004 bên dưới vẫn là số lịch sử. Các nhận xét về phần test còn thiếu ở mốc cũ cần đối chiếu cập nhật X007.

Tài liệu trả lời câu 1 và câu 2 ở mục 10 của [kế hoạch kiểm chứng](ke_hoach_kiem_chung_fpga.md). Căn cứ là mã nguồn ngày 03/12/2026: [testbench IP](../tb/tb_i2c_master.sv), [mô hình slave](../tb/i2c_slave_model.sv), [bộ assertion](../rtl/i2c_master_sva.sv) và [tài liệu SVA](sva.md).

Các mục 1–4 bên dưới giữ lại phân tích tại thời điểm trước T005 (03/12/2026, khoảng 12:33); số dòng và các câu chưa có phép kiểm là trạng thái của bản testbench cũ. **T005 đã bổ sung hai phép kiểm, chạy minh chứng và được review chéo đạt lúc 14:40 cùng ngày.** Mục 5 cập nhật kết quả thực chạy và giới hạn còn lại.

## 1. Ba nguồn bằng chứng trong testbench

| Nguồn | Nhìn vào đâu | Có phụ thuộc DUT không |
|---|---|---|
| Monitor trên bus | Cạnh của SCL/SDA: đếm START, repeated START, STOP, cạnh lên SCL, đo tLOW, tHIGH… | Không. Chỉ đọc dây |
| Mô hình slave | Byte slave giải mã từ bus và lưu lại: `mem`, `eeprom[]`, `wr_cnt`, `rd_cnt`, `master_ack` | Không. Slave chỉ thấy dây |
| Cờ và đầu ra DUT | `ack_err`, `wdata_taken`, `rdata`, `rdata_valid`, `busy`, `done` | Có. DUT tự báo về mình |
| Assertion A1–A15 | Trạng thái bên trong DUT ở từng chu kỳ clock | Có. Đọc thẳng FSM |

Kết luận về một yêu cầu đáng tin nhất khi có ít nhất một phép kiểm thuộc hai nguồn đầu.

## 2. Câu 1 · Yêu cầu nào được kiểm độc lập trên bus

| Yêu cầu | Phép kiểm hiện có | Nguồn | Đánh giá |
|---|---|---|---|
| Tạo START, repeated START, STOP | `start_seen`, `sr_seen`, `stop_seen` so với số giao dịch (`tb_i2c_master.sv:184-201, 430-433`) | Bus | Đủ |
| Thông số thời gian Standard-mode | Monitor đo tLOW, tHIGH, tHD;STA, tSU;STO, tBUF, tSU;STA (`:435-448`) | Bus | Đủ |
| Địa chỉ 7 bit, chọn đúng slave | `slave0.mem`, `slave1.mem` không bị ghi nhầm (T1, T4) | Slave | Đủ |
| Dữ liệu ghi | `mem`, `eeprom[]` khớp `wbuf`; T8 kiểm thêm 0x0F và 0x18 không bị ghi tràn | Slave | Đủ |
| Dữ liệu đọc | `rbuf` (chốt từ `rdata` khi `rdata_valid`) khớp dữ liệu đã ghi | DUT | Chấp nhận được: dữ liệu đi đủ vòng bus → slave → bus → DUT |
| Dừng sau NACK khi ghi (T12) | Đúng 37 cạnh lên SCL (`:391`), `slave1.wr_cnt` tăng 3 | Bus + slave | Đủ |
| NACK ở byte địa chỉ | `ack_err` (T4, T14) | DUT | Đủ, vì nếu master không thả SDA ở khe ACK thì T4 thấy ACK giả và fail |
| Số byte đã ghi | `n_taken` (`wdata_taken`) và nội dung EEPROM | DUT + slave | Đủ |
| **Số byte đã đọc** | `n_valid` (`rdata_valid`) | **Chỉ DUT** | Thiếu. `eeprom.rd_cnt` có sẵn nhưng không được kiểm |
| **Master ACK các byte giữa, NACK byte cuối khi đọc** | Không có phép kiểm chức năng | **Chỉ A13** | Thiếu |
| Clock stretching | Giao dịch có stretching dài hơn ít nhất 25 µs (`:307`) | Bus | Thô nhưng chấp nhận được |
| Bỏ qua `start` khi đang bận (T6) | `slave0.mem` giữ byte đúng, `busy` về 0 | Slave + DUT | Đủ |
| Reset giữa giao dịch (T7) | SCL, SDA về 1, `busy` = 0, giao dịch sau đúng | Bus + DUT | Đủ |
| `done` chỉ là xung 1 chu kỳ | Chỉ A8 | DUT | Chấp nhận được. Đây là tính chất giao diện bên trong, không có trên bus |

## 3. Câu 2 · Lỗi master có thể lọt qua

### 3.1 Master ACK byte cuối khi đọc

Đúng chuẩn, khi đọc n byte master phải ACK n−1 byte đầu và NACK byte cuối để slave ngừng gửi.

Giả sử master ACK cả byte thứ 8 trong T9:

1. Slave hiểu master muốn đọc tiếp, nạp byte kế `eeprom[0x18]` và đặt bit đầu lên SDA (`i2c_slave_model.sv:174-179`).
2. T8 đã kiểm `eeprom[0x18] = 0xE7`. MSB bằng 1 nên slave **thả** SDA.
3. Master vẫn tạo được STOP. Slave thấy STOP và về IDLE.
4. DUT báo đủ 8 `rdata_valid`, dữ liệu đúng, số START/STOP đúng. **T9 đạt.**

Lỗi này chỉ lộ tình cờ ở các lần đọc 1 byte trong T3, khi giá trị ngẫu nhiên có MSB bằng 0. Lúc đó slave giữ SDA thấp, STOP không xuất hiện và các giao dịch sau hỏng dây chuyền, nên báo lỗi không chỉ ra nguyên nhân. Bảng cài lỗi trong [sva.md](sva.md) §5 mới thử chiều ngược lại ("luôn NACK khi đọc").

### 3.2 Đọc sai số byte

Nếu DUT bật `rdata_valid` đúng n lần nhưng trên bus thực tế đọc nhiều hơn n byte, chẳng hạn vì lỗi ACK ở mục 3.1, thì `n_valid` vẫn đúng. `eeprom.rd_cnt` sẽ lệch nhưng hiện không được kiểm.

### 3.3 Các lỗi đã được chặn

| Lỗi | Test bắt được |
|---|---|
| Master không thả SDA ở khe ACK | T4 (byte địa chỉ), T12 (byte dữ liệu) |
| Ghi tràn 1 byte | T8 kiểm 0x0F và 0x18 |
| Bỏ qua NACK khi ghi | T12 (đếm cạnh SCL) và A11 |
| Luôn NACK khi đọc | T9, T11, T13 và A13 (36 lỗi theo `sva.md`) |

Lỗi nhỏ: lần đọc sai địa chỉ ở T4 (`:290`) không kiểm `n_valid == 0`. T14 đã kiểm điều này cho trường hợp nhiều byte.

## 4. Ca bổ sung nhỏ nhất

| | Nội dung |
|---|---|
| Sửa đổi | Trước mỗi giao dịch đọc tới EEPROM, lưu `rd_before = eeprom.rd_cnt`. Sau giao dịch, kiểm `eeprom.rd_cnt - rd_before == n` và `eeprom.master_ack == 1`. Cả hai biến do slave giải mã từ bus. |
| Phép thử chấp nhận | Trên bản sao riêng, cài lỗi "ACK cả byte cuối" vào RTL. T9 phải FAIL **ngay tại phép kiểm mới**, không phải nhờ lỗi dây chuyền ở test khác. Với RTL đúng, toàn bộ hồi quy vẫn đạt. |
| Phương án đầy đủ hơn | Một monitor giải mã bit thứ 9 của mọi byte trên bus, gán ACK/NACK cho bên điều khiển SDA. Tốn công hơn, để sau nếu còn thời gian. |
| Người làm | Gộp vào task T005 cùng mã thoát và ca 255 byte. |

## 5. Cập nhật sau T005 đã được nghiệm thu

Mỗi lần đọc thành công tới slave0, slave1 hoặc EEPROM đều chụp `rd_cnt` trước giao dịch, đối chiếu độ tăng với độ dài yêu cầu và kiểm `master_ack` cuối bằng 1. Các biến này do mô hình slave giải mã bus. T16 bổ sung ghi/đọc 255 byte và kiểm toàn bộ dữ liệu, bắt tay cùng byte bảo vệ. [Hồi quy IP T005](../evidence/T005-ip.log) đạt 733 phép kiểm, SVA 0; [board T005](../evidence/T005-board.log) đạt 10 phép kiểm; hai lượt nguồn đúng trả 0.

Bằng chứng cài lỗi cần phân biệt phạm vi:

- Lỗi **chỉ tại T9**: [bản cũ](../evidence/T005-fault-t9-old.log) FAILED 1/146 do tổng SVA, các kiểm chức năng cũ vẫn qua và mã thoát 0; [bản mới](../evidence/T005-fault-t9-new.log) FAILED 2/733, báo trực tiếp master phải NACK byte cuối T9, mã thoát 1. A13 có một vi phạm trong mỗi lượt.
- Lỗi **luôn ACK trên mọi lần đọc**: [bản mới](../evidence/T005-fault-ack-last.log) FAILED 109/733, lỗi xuất hiện từ T2 và gây dây chuyền. Vì vậy không dùng lượt này để nói T9 cũ vẫn đạt; nhận định ở §3.1 chỉ được minh chứng trực tiếp bằng biến thể chỉ kích hoạt tại T9.

T005 cũng đã cho FAIL/TIMEOUT trả mã 1 ở testbench và batch runner; [validation](../evidence/T005-validation.log) lưu mã thực đo. Hai log sạch [IP T009](../evidence/T009-clean-ip.log) và [board T009](../evidence/T009-clean-board.log) xác nhận lại 733/10, SVA 0.

Hai khoảng trống chính ở bảng phân tích cũ về **số byte đọc** và **NACK cuối** đã được khắc phục theo phạm vi T005. Chưa xây monitor chức năng tổng quát kiểm mọi bit ACK trung gian của mọi giao dịch; A13 vẫn đảm nhiệm phần quy tắc nội bộ đó, còn bộ giải mã dùng để sinh [hình T9](hinh_dang_song_va_anh_xa_test.md) xác nhận chuỗi ACK/NACK của riêng giao dịch được vẽ.