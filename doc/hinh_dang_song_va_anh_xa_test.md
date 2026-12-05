# Dạng sóng và bảng ánh xạ chức năng – test

> **Trạng thái 05/12/2026:** kết quả hiện tại là lượt X016 trên RTL SHA256 `f7b87e1f…` (review chéo đạt, [C003](../evidence/C003-review-X016.md)): ba seed T1–T21 đạt 2067/2060/2054 phép kiểm, 11 phép kiểm timing bus đạt ([seed 1](../evidence/X016-final-20261204-234347-ip-seed-1.log)). Ánh xạ T17–T21 và timing M1 ở mục 3, 4 và 7. Các hình T9/T12/B1–B4 dưới đây vẽ từ VCD lịch sử T005/T009 (nguồn trước X007); chúng minh hoạ cơ chế, tọa độ thời gian không áp dụng cho VCD X016.

Cập nhật ngày 03/12/2026 sau T005. Hai hình được sinh trực tiếp từ [VCD IP T005](../evidence/T005-ip.vcd) bằng [script plot_vcd.py](../sim/plot_vcd.py), không dựng lại từ sơ đồ lý thuyết. Bộ giải mã lấy mẫu SDA ở cạnh lên SCL, gom tám bit dữ liệu và bit ACK/NACK thứ chín. Thông tin thời gian, byte, ACK/NACK, START/Sr/STOP và SHA256 nguồn được lưu trong hai JSON đi kèm.

[Đối chiếu T001/T005](../evidence/T003-validation.log) xác nhận cửa sổ lệnh, chuỗi byte và các điều kiện bus của T9/T12 giống nhau hoàn toàn. Việc thêm phép kiểm không làm dịch mốc hai ca này; T16 nằm sau T15. Tổng hồi quy lịch sử T005 là 733 phép kiểm IP và 10 phép kiểm board, SVA 0 vi phạm; căn cứ [IP T005](../evidence/T005-ip.log), [board T005](../evidence/T005-board.log). Các số dưới đây là kết quả mô phỏng số.

## 1. T9 – đọc tám byte có repeated START

![T9: đọc tám byte có repeated START](../evidence/fig/T003-T9.png)

Lệnh có `slave_addr=0x54`, `rw=1`, `use_reg=1`, `reg_addr=0x10`, `nbytes=8`. Cạnh phát yêu cầu ở **11,882885 ms**, `done` lên ở **12,914915 ms**; cửa sổ hình **11,883395–12,914415 ms**, tập trung vào START/STOP trên bus. Nguồn mốc chính xác: [JSON T9](../evidence/T003-T9.json).

Chuỗi giải mã là START → A8/ACK → 10/ACK → Sr → A9/ACK → **09 C7 F9 67 74 62 AE 5E** → STOP. Bảy byte dữ liệu đầu được master ACK, byte cuối 5E được master NACK. Script so sánh tám byte này với dữ liệu thực sự đã ghi trên bus ở T8, rồi đối chiếu với tám lần `rdata_valid` và `rdata` của DUT. `eeprom.rd_cnt` tăng từ 0 lên 8; `master_ack` được slave lấy mẫu bằng 1 ở byte cuối.

Kết luận: trong giao dịch đã quan sát, master thực hiện đúng repeated START và đọc đủ tám byte, NACK byte cuối trước STOP. Giá trị `rdata=42` ở đầu hình là dữ liệu giữ từ giao dịch trước, không phải một byte của T9. Các xung `rdata_valid` chỉ dài một chu kỳ clock; hình dùng vạch đứng để chúng vẫn nhìn thấy ở thang tổng quan.

## 2. T12 – slave NACK ở byte ghi thứ ba

![T12: NACK ở byte thứ ba](../evidence/fig/T003-T12.png)

Lệnh có địa chỉ 7 bit **0x3C**, ghi năm byte A1…A5. Byte địa chỉ trên dây là **0x78**. Cạnh phát yêu cầu ở **13,786705 ms**, `done` lên ở **14,212425 ms**; cửa sổ hình **13,787215–14,211925 ms**. Nguồn: [JSON T12](../evidence/T003-T12.json).

Bộ giải mã thấy đúng **78/ACK → A1/ACK → A2/ACK → A3/NACK → STOP**. Không có A4 hoặc A5 trên bus trong giao dịch. Testbench còn kiểm slave đếm ba byte ghi và bộ nhớ giữ A2, vì A3 bị từ chối; 37 cạnh lên SCL gồm 9 cạnh địa chỉ, 27 cạnh cho ba byte và bit ACK/NACK, cùng một cạnh phục vụ STOP ([IP log](../evidence/T005-ip.log), [mã kiểm T12](../tb/tb_i2c_master.sv)).

`wdata` là giao diện cấp trước dữ liệu cho buffer của DUT nên có thể đã hiện A4/A5 khi chúng chưa được truyền; không dùng riêng `wdata_taken` để kết luận slave đã nhận byte. Hàng giải mã SCL/SDA phía trên hình xác định các byte thực sự xuất hiện trên bus. Kết luận: master dừng sau NACK ở A3 và bật `ack_err`, không truyền tiếp A4/A5.

## 3. Ánh xạ chức năng – phép kiểm

| Chức năng | Ca kiểm | Nguồn đối chiếu |
|---|---|---|
| Chọn địa chỉ 7 bit, ghi/đọc một byte | T1–T3 | Bộ nhớ slave, dữ liệu đọc, số byte/NACK cuối từ slave |
| NACK địa chỉ và phục hồi | T4, T14 | `ack_err`, bộ nhớ slave giữ nguyên; T14 không có dữ liệu đọc |
| Clock stretching | T5 | SCL trên bus, dữ liệu slave, thời gian giao dịch |
| Bỏ qua start khi đang bận | T6 | Bộ nhớ slave và trạng thái busy sau giao dịch |
| Reset giữa giao dịch | T7 | SCL/SDA được thả, busy về 0, giao dịch sau đúng |
| Ghi nhiều byte, địa chỉ thanh ghi | T8 | Tám ô EEPROM, số lần lấy dữ liệu, hai ô lân cận không đổi |
| Đọc nhiều byte và repeated START | T9 | Monitor START/Sr; slave đếm byte/NACK; dữ liệu đọc khớp T8 |
| Đọc một byte tại thanh ghi | T10 | Dữ liệu, slave đếm byte và lấy mẫu NACK cuối |
| Đọc tuần tự từ con trỏ hiện tại | T11 | Bốn byte đọc đúng, slave đếm byte/NACK cuối |
| Dừng sau NACK dữ liệu | T12 | 37 cạnh SCL, ba byte phía slave, A2 được giữ, bus rảnh |
| Vùng và độ dài ngẫu nhiên | T13 | Bộ nhớ/dữ liệu đọc từng byte; bộ đếm slave và NACK cuối |
| nbytes=0 được hiểu là một byte | T15 | Một lần bắt tay, dữ liệu và ACK đúng |
| Biên 255 byte | T16 | 255 lần bắt tay mỗi hướng, toàn bộ 255 ô và byte đọc, bộ đếm bus, NACK cuối, byte bảo vệ |
| Quy tắc nội bộ theo từng chu kỳ | A1–A15 | Checker SVA; 0 vi phạm trong mọi lượt nguồn đúng của X016 |
| Nút có rung, LED và reset ở mức top | B1–B4 | Chân nút/công tắc, số START của slave, dữ liệu và LED; bản XSim tự giải mã byte/ACK trên dây |
| Ma trận dữ liệu và độ dài, biên 254/255 | T17 (34 ô) | Scoreboard bộ nhớ và `rbuf`, đếm byte host/slave, NACK cuối |
| NACK byte thanh ghi / ADDR+R sau Sr | T18, T19 | Slave 0x55/0x56 đếm byte; không có payload hay `rdata_valid`; `ack_err` |
| SCL bị giữ trước START | T20 | Không `done` sớm; thả SCL thì ghi đúng, `ack_err` xoá |
| Slave NACK byte ghi cuối | T21 | `ack_err` tại xung `done`, đúng 3 byte trên dây, một STOP, bus rảnh, byte bị NACK không lưu, giao dịch sau phục hồi |
| Timing dữ liệu trên bus | Monitor M1 (mọi ca) | Chu kỳ SCL, tSU;DAT, tHD;DAT, tVD;DAT, tVD;ACK giải mã trực tiếp từ SCL/SDA |

## 4. Bảng timing đo trên bus

Số đo từ [X016 seed 1](../evidence/X016-final-20261204-234347-ip-seed-1.log); seed 42/2026 cho cùng min/max. Cả 11 dòng là phép kiểm có ngưỡng Standard-mode. Sáu dòng đầu trùng mốc lịch sử T001/T005. Đây không phải phép đo thời gian sườn trên phần cứng.

| Thông số | Giá trị xấu nhất đo được | Ngưỡng | Số mẫu M1 (seed 1) |
|---|---:|---:|---:|
| tLOW | 5,00 µs | ≥ 4,70 µs | – |
| tHIGH | 5,01 µs | ≥ 4,00 µs | – |
| tHD;STA | 5,00 µs | ≥ 4,00 µs | – |
| tSU;STO | 5,01 µs | ≥ 4,00 µs | – |
| tBUF | 5,04 µs | ≥ 4,70 µs | – |
| tSU;STA (repeated START) | 10,02 µs | ≥ 4,70 µs | – |
| Chu kỳ SCL trong byte | 10,01 µs | ≥ 10,00 µs | 16 962 |
| tSU;DAT | 2,50 µs | ≥ 0,25 µs | 19 083 |
| tHD;DAT | 0 | ≥ 0 | 11 686 |
| tVD;DAT | 2,50 µs | ≤ 3,45 µs | 9 411 |
| tVD;ACK | 2,50 µs | ≤ 3,45 µs | 944 |

fSCL xấp xỉ **99,9 kHz**. Thời gian ghi một byte ở T5: thường **200,4 µs**, có stretching **230,4 µs**. [Bộ phân tích VCD độc lập C003](../evidence/C003-vcd_timing.py) cho cùng kết quả, kể cả chu kỳ qua ranh giới byte ([kết quả](../evidence/C003-vcd-timing.txt)).

## 5. Tái tạo và mở GTKWave

Chạy từ thư mục gốc `i2c_master_ip`, bằng Python/Pillow đã có trên máy:

```powershell
py -I sim/plot_vcd.py evidence/T005-ip.vcd --case T9 --output evidence/fig/T003-T9.png --json evidence/T003-T9.json
py -I sim/plot_vcd.py evidence/T005-ip.vcd --case T12 --output evidence/fig/T003-T12.png --json evidence/T003-T12.json
```

Có thể chỉ định `--start-ms`, `--end-ms` và `--signals` để đổi cửa sổ/tín hiệu. Script dừng nếu không tìm được duy nhất giao dịch cần vẽ hoặc nếu giải mã khác chuỗi mong đợi. Hai tệp lưu danh sách tín hiệu [T9.gtkw](../evidence/T003-T9.gtkw), [T12.gtkw](../evidence/T003-T12.gtkw) đã được tạo; chưa mở kiểm tra trong GUI GTKWave. Có thể nạp VCD rồi tệp save tương ứng và chỉnh zoom theo cửa sổ ở trên.

Không dùng các hình để suy ra sườn lên, nhiễu, điện dung hay khả năng chạy trên board thật: mô hình chỉ có mức số và pull-up lý tưởng.

## 6. Tổng quan mô phỏng mức board B1–B4

![B1–B4 từ VCD sạch đã có](../evidence/fig/X004-board-B1-B4.png)

[Script plot_board_vcd.py](../sim/plot_board_vcd.py) đọc [VCD sạch T009](../evidence/T009-clean-board.vcd), giải mã năm nhóm byte/ACK và kiểm ba cặp START/STOP, ba start_pulse, SW, LED và reset. [JSON](../evidence/X004-board-B1-B4.json) lưu SHA256 nguồn, các mốc và kết quả kiểm. Đây là phân tích lại VCD đã PASS, không phải lượt mô phỏng mới.

B1: A0/ACK → 5A/ACK. B2: A1/ACK → 5A/NACK, LED thấp đọc về 5A và LED15 không báo lỗi. B3: A2/NACK vì địa chỉ 0x51 không có slave, LED15 lên 1. B4 reset ở 525,055 µs, LED về 0000. Xung start sau chống dội ở 6,015/210,425/414,835 µs; START trên dây ở 8,525/212,935/417,345 µs. Các mốc đổi SW vẫn là 2,000/206,415/410,825 µs.

NACK cuối khi đọc B2 do master phát để kết thúc; NACK địa chỉ B3 do không có slave kéo SDA thấp. Hai tình huống có cùng mức SDA=1 ở bit thứ chín nhưng ý nghĩa và cờ lỗi khác nhau. Khi xem tổng quan, xung start một chu kỳ được đánh dấu bằng vạch; muốn thấy rung phím chi tiết, zoom vùng 2–7 µs trong VCD.

Tái tạo từ thư mục gốc IP:

```powershell
py -I sim/plot_board_vcd.py evidence/T009-clean-board.vcd --output evidence/fig/X004-board-B1-B4.png --json evidence/X004-board-B1-B4.json
```
## 7. Ánh xạ bổ sung X007 và X016

Các hình T003/X004 ở trên tiếp tục minh họa đúng các lượt T005/T009 đã ghi trong JSON. Seed và lịch chờ SCL của X007 có thể thay đổi dữ liệu/mốc thời gian; chưa tái tạo những hình đó từ nguồn mới. Không dùng tọa độ thời gian trong hình lịch sử làm mốc của VCD X007.

| Yêu cầu/rủi ro | Ca và phép kiểm | Minh chứng (X016 trừ khi ghi khác) |
|---|---|---|
| Dữ liệu 00/FF/55/AA, 0→1, 1/2/8 byte; biên 254/255 và vòng địa chỉ | T17: 34 ô, scoreboard bộ nhớ và rbuf, đếm host/slave, NACK cuối | Log seed 1 trong hồ sơ |
| NACK byte thanh ghi | T18, slave 0x55 đếm đúng một byte, không có payload, bus idle | Log seed 1 |
| NACK địa chỉ đọc sau Sr | T19, slave 0x56 nhận REG rồi từ chối ADDR+R, rdata_valid=0, ack_err giữ | Log seed 1 |
| Chờ và phục hồi SCL thấp | T20 trước START; probe tại tám vị trí bus × QDIV1/2/250, hold ≥ 2 ms | Log stretching, VCD QDIV1 đại diện |
| Checker bắt dữ liệu sai và unknown | Mutant XOR bit0, rdata=X, rdata=Z trên bản sao | Ba log negative control, mã thoát khác 0 |
| Safety nội bộ | Bộ A1–A15 tại QDIV1/2 | Hai log formal, không thay scoreboard dữ liệu |
| Slave NACK byte ghi cuối (M2) | T21, 8 phép kiểm | Log 3 seed; control final-NACK chỉ T21 bắt, testbench trước X016 bỏ lọt ([C003](../evidence/C003-review-X016.md)) |
| Timing dữ liệu trên bus (M1) | 5 phép kiểm M1 có số mẫu > 0 | Log 3 seed; 5 control sóng dây; mutant RTL late_data/fast_clk của C003 |

[Hồ sơ X007](../evidence/X007-review.md) và [hồ sơ X016](../evidence/X016-review.md) dẫn đúng log, hash nguồn và số thực chạy. Ô ma trận, phép kiểm, giao dịch và coverage là các đại lượng riêng; chưa đo branch/statement/toggle coverage.
