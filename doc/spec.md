# Đặc tả lõi IP I2C Master

> **Trạng thái nguồn cuối — 05/12/2026:** RTL SHA256 `f7b87e1f2a0895a5e3f800bac042dbb6dd7804eefcb7e49b5656235f5a25ce74`. Kiểm chứng cuối X016, review chéo đạt ([C003](../evidence/C003-mutants-20261205-150321-summary.json)); build Vivado X009 trên cùng RTL: IP OOC **89 LUT/76 FF**, top routed **93 LUT/85 FF**, WNS **+5,262 ns**, WHS **+0,174 ns** ([X009](../evidence/X009-summary.json)). Kết quả chi tiết ở [báo cáo](bao_cao_do_an.md) mục 5 và 6.

## 1. Tính năng

| Tính năng | Hỗ trợ |
|---|---|
| Chế độ | Single master, Standard-mode 100 kHz (tham số hóa bằng `I2C_HZ`) |
| Địa chỉ | 7-bit |
| Giao dịch | Ghi/đọc 1 đến 255 byte mỗi giao dịch |
| Truy cập thanh ghi | `use_reg = 1`: gửi địa chỉ thanh ghi trước. Khi đọc, IP tự phát repeated START |
| Điều kiện bus | START, repeated START, STOP |
| ACK/NACK | Nhận ACK/NACK từ slave: NACK thì dừng giao dịch và bật `ack_err`. Khi đọc, master ACK các byte giữa và NACK byte cuối |
| Clock stretching | Có: master chờ khi slave giữ SCL ở mức thấp |
| Ngõ vào SCL/SDA | Đồng bộ hóa 2 flip-flop |
| Không hỗ trợ | Multi-master/arbitration, địa chỉ 10-bit, khôi phục bus (bus recovery) |

### 1.1 Hợp đồng tham số và reset X007

`SYS_CLK_HZ` và `I2C_HZ` là tham số `integer` signed 32-bit, đơn vị Hz, yêu cầu giá trị dương trong 1..2.147.483.647. `clk` do môi trường cung cấp phải có tần số tương ứng `SYS_CLK_HZ`. Công thức thực thi là `(SYS_CLK_HZ / I2C_HZ) / 4` khi `I2C_HZ > 0`; bằng phép chia nguyên `floor(SYS_CLK_HZ/(4*I2C_HZ))` với số dương và tránh tràn tích `4*I2C_HZ`. Yêu cầu QDIV ≥ 1. Generate kiểm tham số gọi `$fatal(1, "I2C_CONFIG_REJECTED...")` tại thời điểm 0 khi SYS/I2C không dương hoặc QDIV=0, thay vì để FSM chạy một cấu hình vô nghĩa. Đây là kiểm cấu hình mô phỏng/elaboration, không phải cờ lỗi runtime hay logic timeout; tổng hợp cấu hình hợp lệ loại nhánh sai. Chưa kiểm hành vi từ chối của Vivado với cấu hình sai.

Cấu hình nộp được kiểm chứng timing vẫn là **100 MHz / 100 kHz, QDIV=250**. Probe chức năng X007 kiểm thêm SYS=400 kHz và 800 kHz với I2C=100 kHz (QDIV=1/2), dùng đúng chu kỳ clock 2.500/1.250 ns. Các tỷ số khác đạt điều kiện số học phải được kiểm chức năng/timing riêng trước khi dùng; chưa có chứng minh vét cạn cho mọi QDIV ≥ 1. Nếu phép chia không tròn, QDIV bị làm tròn xuống; `I2C_HZ` là mục tiêu danh định, không bảo đảm tần số/timing thực tế chỉ từ giá trị tham số. Độ trễ đồng bộ SCL cũng kéo dài pha cao. Không suy ra hỗ trợ 400 kHz, multi-master hoặc bus recovery.

`qtick = (div_cnt == QDIV-1) && !stretch`: khi master đã thả SCL nhưng SCL đồng bộ còn thấp, cả tick FSM lẫn bộ đếm chờ. Khi SCL đồng bộ cao, tick còn chờ được phát và FSM tiếp tục quarter tương ứng; điểm lấy mẫu SDA vẫn cuối pha 1, cạnh kéo thấp vẫn cuối pha 2. Với QDIV=1, điều kiện `!stretch` trực tiếp khắc phục tick luôn đúng của nguồn cũ. Với QDIV lớn hơn, điều kiện cũng ngăn tiến FSM nếu divider đã ở giá trị cuối khi stretch có hiệu lực. Độ trễ phản hồi hai FF được tính trong probe/timing số; chưa mô hình sườn analog hoặc metastability.

Reset bất đồng bộ đưa master về IDLE và thả `scl_oe/sda_oe`; mức bus sau reset còn phụ thuộc driver của slave và pull-up. Slave đang gửi 00 có thể giữ SDA thấp dù master đã reset. Probe reset X006 là minh chứng lịch sử trên nguồn cũ; driver tạo chín xung bus clear thuộc testbench nghiên cứu, không nằm trong lõi. Slave giữ SCL vô hạn có thể làm giao dịch chờ vô hạn; chưa có timeout/recovery trong IP.

### Các dạng giao dịch

Ký hiệu: S = START, Sr = repeated START, P = STOP, A = ACK, NA = NACK.

| `use_reg` | `rw` | Chuỗi trên bus |
|---|---|---|
| 0 | 0 | S, ADDR+W, A, D0, A, …, Dn, A, P |
| 0 | 1 | S, ADDR+R, A, D0, A, …, Dn, NA, P |
| 1 | 0 | S, ADDR+W, A, REG, A, D0, A, …, Dn, A, P |
| 1 | 1 | S, ADDR+W, A, REG, A, **Sr**, ADDR+R, A, D0, A, …, Dn, NA, P |

## 2. Sơ đồ chân

| Tên | Hướng | Bit | Mô tả |
|---|---|---|---|
| `clk` | in | 1 | Clock hệ thống (mặc định 100 MHz) |
| `rst_n` | in | 1 | Reset bất đồng bộ, tích cực mức thấp |
| `start` | in | 1 | Xung bắt đầu giao dịch, chỉ được nhận khi `busy = 0` |
| `rw` | in | 1 | 0: ghi, 1: đọc |
| `slave_addr` | in | 7 | Địa chỉ slave |
| `use_reg` | in | 1 | 1: gửi `reg_addr` trước phần dữ liệu |
| `reg_addr` | in | 8 | Địa chỉ thanh ghi bên trong slave |
| `nbytes` | in | 8 | Số byte dữ liệu (giá trị 0 được hiểu là 1) |
| `wdata` | in | 8 | Byte cần ghi |
| `wdata_taken` | out | 1 | Xung báo IP vừa chốt `wdata`, người dùng đưa byte tiếp theo lên |
| `rdata` | out | 8 | Byte đọc về |
| `rdata_valid` | out | 1 | Xung báo `rdata` vừa có byte mới |
| `busy` | out | 1 | 1 khi đang có giao dịch |
| `done` | out | 1 | Xung 1 chu kỳ khi giao dịch kết thúc |
| `ack_err` | out | 1 | 1 nếu slave trả NACK; giữ nguyên đến lần `start` tiếp theo |
| `scl_i`, `sda_i` | in | 1 | Giá trị đọc về từ chân SCL, SDA |
| `scl_oe`, `sda_oe` | out | 1 | 1 = kéo đường dây xuống 0; 0 = thả nổi (điện trở kéo lên) |

Cổng 3 trạng thái được đặt ở module top: `assign sda = sda_oe ? 1'b0 : 1'bz;`

### Cách dùng khi ghi nhiều byte

IP có một thanh ghi đệm 1 byte (`wbuf_r`):

1. Đặt byte D0 lên `wdata`, rồi phát `start`. IP chốt D0 vào thanh ghi đệm và báo `wdata_taken`.
2. Thấy `wdata_taken` thì đặt byte kế tiếp lên `wdata`. Lúc bắt đầu gửi mỗi byte, IP lại chốt byte kế tiếp từ `wdata` (nếu còn) và báo `wdata_taken`.
3. Từ lúc có `wdata_taken` đến lần chốt tiếp theo, người dùng có ít nhất khoảng 1 byte I2C (khoảng 90 µs ở 100 kHz) để chuẩn bị dữ liệu. Ở FPGA chạy 100 MHz thì quá đủ.

Giao dịch ghi thành công `n` byte có đúng `n` lần `wdata_taken`. Nếu slave NACK, giao dịch có thể kết thúc sớm; `wdata_taken` đếm byte đã chốt vào buffer, không phải số byte đã được slave nhận/ACK trên dây. Khi kiểm điểm dừng do NACK cần dùng bộ đếm phía slave hoặc monitor bus.

### Cách dùng khi đọc nhiều byte

Mỗi khi đọc xong một byte, IP đưa byte đó ra `rdata` và báo `rdata_valid` trong 1 chu kỳ clock. Người dùng bắt byte ở chu kỳ đó, ví dụ ghi vào FIFO hoặc RAM.

## 3. Cấu trúc bên trong

```
            +-----------------------------------------------------------+
 start ---->|                                                           |
 rw    ---->|   +-----------+   qtick   +---------------------------+   |---> scl_oe
 addr  ---->|   | Bo chia   |---------->|   FSM chinh               |   |---> sda_oe
 reg   ---->|   | tan so    |           |   + thanh ghi dich 8 bit  |   |---> rdata, rdata_valid
 nbytes---->|   | (QDIV)    |<--stretch-|   + dem bit, dem byte     |   |---> wdata_taken
 wdata ---->|   +-----------+           |   + thanh ghi dem wbuf_r  |   |---> busy/done/ack_err
            |                           +---------------------------+   |
 scl_i ---->|--[2FF sync]--> scl_in                ^                    |
 sda_i ---->|--[2FF sync]--> sda_in ---------------+                    |
            +-----------------------------------------------------------+
```

- **Bộ chia tần:** tạo xung `qtick` mỗi 1/4 chu kỳ SCL, với `QDIV = SYS_CLK_HZ / (4 * I2C_HZ)`. Ở 100 MHz / 100 kHz thì QDIV = 250.
- **Clock stretching:** khi master đã thả SCL mà SCL đọc về vẫn bằng 0, nghĩa là slave đang giữ SCL. Lúc đó bộ chia tần dừng đếm và chặn qtick/FSM cho đến khi SCL đồng bộ lên 1.

### Chia 1 bit thành 4 phase

```
        Q0    Q1    Q2    Q3
SCL  ___|‾‾‾‾‾‾‾‾‾‾‾|______     SCL lên ở cuối Q0, xuống ở cuối Q2
SDA  X==========================X   SDA chỉ đổi ở cuối Q3 (giữa mức thấp)
               ^ lấy mẫu SDA ở cuối Q1 (giữa mức cao)
```

### FSM

```
IDLE --start--> START --> ADDR --> ADDR_ACK --NACK--------------------------------> STOP --> IDLE
                  ^                   |--use_reg--> WRITE(REG) --> WRITE_ACK --rw=1--> RESTART --+
                  |                   |                                   |--rw=0--> WRITE (D0)  |
                  +-------------------|--------------------------------------------------------+
                                      |--rw=0--> WRITE --> WRITE_ACK --con byte--> WRITE
                                      |                       |--byte cuoi / NACK--> STOP
                                      |--rw=1--> READ --> READ_ACK(ACK) --con byte--> READ
                                                              |--byte cuoi: NACK--> STOP
```

| Trạng thái | Việc làm |
|---|---|
| START | Kéo SDA xuống khi SCL = 1, sau đó kéo SCL xuống |
| RESTART | Đang SCL = 0, SDA = 1 thì thả SCL lên, rồi chuyển sang START để tạo Sr |
| ADDR / WRITE | Gửi 8 bit, MSB trước |
| ADDR_ACK / WRITE_ACK | Thả SDA, lấy mẫu ACK ở giữa mức cao của SCL |
| READ | Thả SDA, lấy mẫu 8 bit, báo `rdata_valid` |
| READ_ACK | Master gửi ACK nếu còn byte, gửi NACK nếu là byte cuối |
| STOP | Thả SCL, sau đó thả SDA khi SCL = 1 |

## 4. Thông số thời gian (100 MHz / 100 kHz)

Số đo lấy từ hai monitor đọc dây trong `tb_i2c_master.sv`, lượt [X016 seed 1](../evidence/X016-final-20261205-150222-ip-seed-1.log) trên RTL hiện tại; seed 42/2026 cho cùng min/max. Cả 11 dòng đều là **phép kiểm** có ngưỡng. Sáu dòng đầu do monitor cũ đo (giá trị trùng mốc lịch sử T005/T009/X007). Năm dòng sau do monitor M1 thêm ở X016 đo. Ngưỡng theo Bảng 11 của NXP UM10204 cho Standard-mode.

| Thông số | Yêu cầu Standard-mode (UM10204) | Thiết kế (giá trị xấu nhất đo được) |
|---|---|---|
| tLOW | ≥ 4.7 µs | 5.00 µs |
| tHIGH | ≥ 4.0 µs | 5.01 µs |
| tHD;STA | ≥ 4.0 µs | 5.00 µs |
| tSU;STA (repeated START) | ≥ 4.7 µs | 10.02 µs |
| tSU;STO | ≥ 4.0 µs | 5.01 µs |
| tBUF | ≥ 4.7 µs | 5.04 µs |
| Chu kỳ SCL (cạnh lên → cạnh lên trong một byte) | ≥ 10 µs, tức f_SCL ≤ 100 kHz | 10.01 µs (99.9 kHz) |
| tSU;DAT | ≥ 250 ns | 2.50 µs |
| tHD;DAT | ≥ 0 | 0 (slave model đổi SDA ngay ở cạnh xuống); SDA không đổi khi SCL cao, trừ START/STOP |
| tVD;DAT (bit do master lái) | ≤ 3.45 µs | 2.50 µs |
| tVD;ACK (ACK/NACK do master lái) | ≤ 3.45 µs | 2.50 µs |

**Nhận xét:**
- tHIGH và chu kỳ dài hơn giá trị lý tưởng khoảng 10–30 ns. Nguyên nhân là master phải chờ SCL đi qua 2 flip-flop đồng bộ rồi mới đếm tiếp (cơ chế hỗ trợ clock stretching).
- tSU;DAT = tVD = 2.5 µs vì master đổi SDA ở giữa pha thấp (cuối quarter 3), cách mỗi cạnh SCL một quarter.
- tSU;STA bằng 10 µs, gấp đôi mức cần thiết. Lý do là trạng thái RESTART dùng nguyên 4 phase rồi mới vào START. Có thể rút ngắn để tiết kiệm khoảng 5 µs cho mỗi lần Sr.
- Ở Fast-mode (400 kHz), tỉ lệ 50/50 cho tLOW = 1.25 µs, **thấp hơn** mức tối thiểu 1.3 µs. Muốn đúng chuẩn ở 400 kHz phải tăng thời gian mức thấp, ví dụ chia tỉ lệ thấp/cao thành 60/40 (LIM-02).
- Số đo là mô phỏng số với pull-up lý tưởng, không có thời gian sườn hay điện dung (LIM-05).

**Kết quả X016 trên nguồn hiện tại:** [seed 1](../evidence/X016-final-20261205-150222-ip-seed-1.log), [seed 42](../evidence/X016-final-20261205-150222-ip-seed-42.log), [seed 2026](../evidence/X016-final-20261205-150222-ip-seed-2026.log) đều chạy đủ T1–T21, đạt 2067/2060/2054 phép kiểm, mỗi seed 148 giao dịch và 34 ô ma trận. [Board Icarus](../evidence/X016-final-20261205-150222-board.log) đạt 10 phép kiểm; [board XSim](../evidence/X016-xsim-20261205_150223-summary.json) đạt 17 phép kiểm. Mọi lượt đúng có SVA 0, mã 0. [Formal QDIV1](../evidence/X016-final-20261205-150222-formal-q1.log)/[QDIV2](../evidence/X016-final-20261205-150222-formal-q2.log) chứng minh 15 safety assertion ở induction length 23/30. Hồ sơ: [X016](../evidence/X016-final-20261205-150222-summary.json); review chéo đạt và chạy lại độc lập: [C003](../evidence/C003-mutants-20261205-150321-summary.json). Số X007 (seed 1: 2054 phép kiểm/146 giao dịch; seed 42/2026 chỉ T1–T16) là mốc lịch sử.

## 5. Kế hoạch kiểm chứng

### Testbench lõi IP: `tb/tb_i2c_master.sv`

Bus có 5 slave (từ X007) (mô hình trong `tb/i2c_slave_model.sv`):

| Slave | Địa chỉ | Mô tả |
|---|---|---|
| slave0 | 0x50 | 1 thanh ghi |
| slave1 | 0x3C | 1 thanh ghi, giữ SCL 20 µs sau mỗi ACK, trả NACK ở byte ghi thứ 3 |
| eeprom | 0x54 | Mô phỏng EEPROM 24C02: 256 byte, có con trỏ địa chỉ tự tăng |
| reject_reg | 0x55 | MODE=1, NACK ngay byte thanh ghi |
| reject_raddr | 0x56 | MODE=1, nhận byte thanh ghi rồi NACK ADDR+R |

| Test | Nội dung | Kết quả mong đợi |
|---|---|---|
| T1 | Ghi 0xA5 vào slave 0x50 | ACK, slave nhận đúng, slave khác không bị ảnh hưởng |
| T2 | Đọc lại | `rdata = 0xA5` |
| T3 | Ghi/đọc 20 giá trị ngẫu nhiên, thêm 0x00 và 0xFF | Đọc đúng giá trị đã ghi |
| T4 | Gửi tới địa chỉ không tồn tại (0x23) | `ack_err = 1`, phát STOP, giao dịch sau vẫn bình thường |
| T5 | Clock stretching (slave 0x3C) | Dữ liệu đúng, thời gian giao dịch tăng khoảng 30 µs |
| T6 | Phát `start` khi đang `busy` | Lệnh bị bỏ qua |
| T7 | Reset giữa giao dịch tại điểm slave không giữ SDA | Master thả driver, bus rảnh trong kịch bản này, giao dịch sau đúng |
| T8 | Ghi 8 byte vào thanh ghi 0x10 của EEPROM | Đúng 8 byte tại 0x10..0x17, không ghi tràn, có 8 lần `wdata_taken` |
| T9 | Đọc 8 byte từ thanh ghi 0x10 | Có repeated START, 8 lần `rdata_valid`, dữ liệu đúng |
| T10 | Đọc ngẫu nhiên 1 byte ở 0x13 | Đúng byte đã ghi |
| T11 | Đọc tuần tự 4 byte, không gửi thanh ghi | Đọc tiếp từ con trỏ hiện tại (0x14..0x17) |
| T12 | Ghi 5 byte, slave NACK ở byte thứ 3 | `ack_err = 1`, master dừng ngay: đúng 37 xung SCL, bus về rảnh |
| T13 | 5 lần ghi rồi đọc 1–16 byte, thanh ghi ngẫu nhiên | Dữ liệu khớp |
| T14 | Đọc nhiều byte từ địa chỉ không tồn tại | NACK, không có byte nào |
| T15 | `nbytes = 0` | Được hiểu là 1 byte |
| T16 | Ghi rồi đọc 255 byte từ 0x00 bằng mẫu i XOR 0x5A | Đủ 255 bắt tay mỗi hướng, toàn bộ dữ liệu đúng, slave đếm 255 byte đọc, NACK cuối và byte bảo vệ 0xFF giữ nguyên |
| T17 | 34 ô mẫu/độ dài, gồm đọc/ghi nbytes=0, 254/255 và vòng địa chỉ | Nội dung bộ nhớ/rbuf, số byte và NACK cuối đúng |
| T18 | NACK byte thanh ghi ở 0x55 | Dừng trước payload, bus idle |
| T19 | NACK ADDR+R ở 0x56 sau Sr | Không có rdata_valid, ack_err giữ khi idle |
| T20 | Giữ SCL thấp hữu hạn trước START | Không done sớm, thả SCL thì ghi thành công và ack_err xóa |
| T21 | Ghi đúng 3 byte tới 0x3C, slave NACK byte thứ 3 (byte cuối) | `ack_err = 1` tại xung `done`, đúng 3 byte trên dây, một STOP, bus rảnh, byte bị NACK không được lưu; giao dịch sau xoá `ack_err` và ghi đúng |
| Giao thức | Đếm START / Sr / STOP; hai monitor đo 11 thông số thời gian trên dây | Khớp số giao dịch, đạt bảng ở mục 4 |

Kết quả hiện tại: X016, ba seed đạt 2067/2060/2054 phép kiểm trong 21 nhóm T1–T21 (mục 4). Có 16 negative control bắt đúng lỗi mục tiêu, gồm 5 control timing M1 và control "bỏ NACK byte ghi cuối" chỉ T21 bắt được ([validation](../evidence/X016-final-20261205-150222-summary.json), [review C003](../evidence/C003-mutants-20261205-150321-summary.json)).

Mốc lịch sử T005 trên nguồn trước X007: **ALL TESTS PASSED (733 phép kiểm)** trong 16 nhóm T1–T16, **0 vi phạm trên 15 assertion SVA**; log IP, hồi quy sạch T009. Mỗi lần đọc thành công tới ba slave kiểm thêm số byte do slave đếm trên SCL/SDA và NACK cuối do slave lấy mẫu. Baseline trước T005 là 146 phép kiểm (T001); không dùng số baseline làm kết quả của nguồn mới. T005 đã được review chéo đạt ngày 03/12/2026; chi tiết trong [sva.md](sva.md).

Để chắc testbench thật sự bắt được lỗi, đã thử cố tình cài lỗi vào RTL. Bảng dưới là số liệu lịch sử ghi trước khi thêm SVA; các biến thể này chưa được chạy lại trong T005/X002. Minh chứng cài lỗi mới được giữ trong [sva.md §5.1](sva.md#51-minh-chứng-trướcsau-cho-ack-byte-cuối-t005), không gộp số lỗi lịch sử vào kết quả hiện tại:

| Lỗi cài vào | Kết quả testbench |
|---|---|
| Đảo bit ACK | FAILED 126/145 |
| Gửi LSB trước | FAILED 128/145 |
| Bỏ hỗ trợ clock stretching | FAILED 19/145 |
| Luôn NACK khi đọc (không ACK các byte giữa) | FAILED 35/145 |
| Không phát repeated START (gửi STOP thay vào) | FAILED 52/145 |
| Đếm byte lệch 1 | FAILED 42/145 |
| Chốt thừa một byte ghi | FAILED 5/145 |
| Bỏ qua NACK của byte dữ liệu | FAILED 1/145 (lỗi này chỉ bị phát hiện sau khi thêm kiểm tra đếm 37 xung SCL ở T12) |

### Mô phỏng mức board: `tb/tb_basys3_top.sv`

Testbench đóng vai người dùng: gạt SW, nhấn BTNC (có giả lập rung phím), nhấn BTNU, rồi đọc LED. Trong mô phỏng mức board, mô hình slave 0x50 được nối vào hai cổng SCL/SDA tương ứng JA1/JA2. Top demo dùng giao dịch một byte.

**Top thứ hai, chế độ thanh ghi** (`fpga/basys3_top_reg.v`, testbench `tb/tb_basys3_top_reg.sv`, thêm ngày 05/12/2026): BTNL chốt địa chỉ thanh ghi, BTNR ghi 8 byte mẫu, BTNC ghi 1 byte hoặc đọc 8 byte có repeated START, SW[2:0] chọn byte hiện trên LED. Testbench R1–R6 dùng EEPROM giả lập 0x54, đếm START/STOP trên dây bus: **BOARD REG TEST PASSED (36 phép kiểm)**, SVA 0. Top một byte ở trên giữ nguyên làm mốc hồi quy và là top của bitstream X009. Cách dùng ở [README](../README.md#demo-chế-độ-thanh-ghi-top-thứ-hai).

Kết quả hiện tại: **BOARD TEST PASSED (10 phép kiểm)**, gồm 9 kiểm tra chức năng và 1 kiểm tra tổng SVA, có 0 vi phạm ([X016](../evidence/X016-final-20261205-150222-board.log); mốc lịch sử T005). Bản Vivado XSim `tb/tb_board_xsim.sv` dùng debounce 10 ms như bitstream: **17 phép kiểm, 3 giao dịch**, SVA 0 ([X016](../evidence/X016-xsim-20261205_150223-summary.json), [hướng dẫn](mo_phong_board_vivado_xsim.md)). Phạm vi đề tài đã chốt là nghiên cứu trên mô phỏng và tổng hợp; mô phỏng mức board được dùng cho phần trình diễn, không có số đo phần cứng.

> Đây là **mô phỏng**, không phải đo trên phần cứng thật.

## 6. Hạn chế và hướng phát triển

- Thêm giao tiếp bus chuẩn (APB / AXI4-Lite) và FIFO cho dữ liệu, để gắn vào SoC hoặc MicroBlaze.
- Bus recovery là hướng phát triển riêng: master reset khi slave giữ SDA có thể để bus tiếp tục thấp. Driver testbench X006 tạo chín xung chỉ minh họa một mô hình; chưa có cơ chế recovery hoặc bảo đảm cho mọi thiết bị trong lõi.
- Hỗ trợ Fast-mode 400 kHz đúng chuẩn (xem mục 4).
- Arbitration cho multi-master, địa chỉ 10-bit.

## 7. Yêu cầu nghiệm thu

Danh sách do nhóm duyệt ngày 04/12/2026. Nhóm A là yêu cầu cốt lõi của đề tài, nhóm B là chức năng hiện có cần giữ, nhóm C là điều kiện nghiệm thu và đóng gói. Cột "Trạng thái" phản ánh minh chứng trên RTL SHA256 `f7b87e1f…`, cập nhật theo X016 và review C003 ngày 05/12/2026; "Có" nghĩa là log PASS đã có và đã được review chéo, chưa đồng nghĩa nghiệm thu của giảng viên.

### 7.1 Ma trận yêu cầu → test → minh chứng

| Mã | Nhóm | Yêu cầu | Test | Minh chứng | Trạng thái |
|---|---|---|---|---|---|
| REQ-I2C-013 | A | START, STOP, Sr đúng điều kiện trên bus; mỗi giao dịch một START, một STOP (trừ khi bị reset) | Monitor bus đếm START/Sr/STOP; T9; SVA A5–A7, A15 | [X016 seed 1](../evidence/X016-final-20261205-150222-ip-seed-1.log) | Có |
| REQ-I2C-014 | A | Byte địa chỉ `{addr[6:0], R/W}` MSB trước; chỉ slave đúng địa chỉ ACK | T1, T4, T9, T19; slave model giải mã từ SCL/SDA | X016 seed 1 | Có |
| REQ-I2C-003 | A | Ghi N byte đúng nội dung, thứ tự, MSB trước | T1, T3, T8, T13, T16, T17 | X016 seed 1 | Có |
| REQ-I2C-004 | A | Đọc N byte đúng nội dung, thứ tự; slave đếm đúng N byte | T2, T3, T9–T11, T13, T16, T17 | X016 seed 1 | Có |
| REQ-I2C-007 | A | Master ACK các byte giữa, NACK byte cuối rồi STOP | Slave lấy mẫu `master_ack`; SVA A13 | X016 seed 1 | Có |
| REQ-I2C-008 | A | Slave NACK (địa chỉ, byte thanh ghi, ADDR+R sau Sr, byte ghi kể cả byte cuối) → STOP, `ack_err=1` | T4, T12, T14, T18–T21; SVA A10, A11 | X016 seed 1; control final-NACK chỉ T21 bắt ([C003](../evidence/C003-mutants-20261205-150321-summary.json)) | Có |
| REQ-I2C-012 | A | Timing bus Standard-mode ở 100 MHz / 100 kHz (mục 4) | Hai monitor đọc dây trong `tb_i2c_master.sv`, 11 phép kiểm (mục 4); 5 control timing | X016 seed 1, [C003](../evidence/C003-mutants-20261205-150321-summary.json) | Có |
| REQ-FPGA-001 | A | Tổng hợp, báo cáo tài nguyên lõi và top | Vivado OOC + post-route; Yosys | [X009](../evidence/X009-summary.json), Yosys C002 | Có |
| REQ-FPGA-002 | A | P&R, timing nội bộ 100 MHz đạt, DRC 0, bitstream, provenance khớp nguồn | Vivado X009 | [timing](../evidence/X009-post_route_timing.rpt), [provenance](../evidence/X009-summary.json) | Có |
| REQ-I2C-001 | B | Giao diện mục 2 không đổi; open-drain: OE=1 kéo 0, OE=0 thả | Rà mã; SVA A3 | RTL, `basys3_top.v` | Có |
| REQ-I2C-002 | B | Hợp đồng start/busy/done; xung `wdata_taken`, `rdata_valid` | T6, T8, T16, T17; SVA A2, A8, A9, A12, A14 | X016 seed 1 | Có |
| REQ-I2C-005 | B | `nbytes=0` là 1 byte; 1–255 byte; biên 0/1/2/8/254/255 | T15, T16, T17 | X016 seed 1 | Có |
| REQ-I2C-006 | B | `use_reg=1` gửi byte thanh ghi, đọc dùng Sr; `use_reg=0` không chèn byte | T8–T11, T17–T19 | X016 seed 1 | Có |
| REQ-I2C-009 | B | Clock stretching: chờ khi SCL bị giữ, tiếp tục đúng khi thả | T5, T20; 8 vị trí × QDIV 1/2/250 | [stretch](../evidence/X016-final-20261205-150222-stretch.log) | Có |
| REQ-I2C-010 | B | Reset đưa về IDLE, thả hai OE; không bắt buộc STOP | T7; probe reset | [reset](../evidence/X016-final-20261205-150222-reset.log) | Có |
| REQ-I2C-011 | B | Cam kết cấu hình 100 MHz / 100 kHz; QDIV 1/2 chỉ chức năng; cấu hình sai bị từ chối trong mô phỏng | Probe tham số; 6 control | [param](../evidence/X016-final-20261205-150222-param.log) | Có |
| REQ-DEMO-001 | B | Demo mô phỏng RTL mức board: ghi, đọc, NACK địa chỉ, reset | `tb_board_xsim.sv`, `tb_basys3_top.sv` | [XSim X016](../evidence/X016-xsim-20261205_150223-summary.json), [board Icarus X016](../evidence/X016-final-20261205-150222-board.log) | Có |
| REQ-VER-001 | C | Lượt chạy chỉ PASS khi có marker, không ERROR/FAILED/TIMEOUT/FATAL ngoài dự kiến, mã thoát 0, SVA 0 | Runner `verify_x016.py`, `run_board_xsim.py` | [X016 summary](../evidence/X016-final-20261205-150222-summary.json) | Có |
| REQ-VER-002 | C | Negative control bắt được lỗi; sửa test phải có lý do, chạy lại và review chéo | 16 control X016 (timing, payload/X/Z, ACK cuối, NACK ghi cuối, cấu hình sai); mutant độc lập C003 | [validation](../evidence/X016-final-20261205-150222-summary.json), [C003](../evidence/C003-mutants-20261205-150321-summary.json) | Có |
| REQ-VER-003 | C | Formal ghi đúng phạm vi: 15 safety assertion, QDIV 1/2 | Yosys SAT induction | [Q1](../evidence/X016-final-20261205-150222-formal-q1.log), [Q2](../evidence/X016-final-20261205-150222-formal-q2.log) | Có |
| REQ-DOC-001 | C | Spec, báo cáo, README khớp nguồn cuối | Rà tài liệu | Tài liệu này, [báo cáo](bao_cao_do_an.md), README; C003 | Có (05/12/2026) |
| REQ-REL-001 | C | Gói nộp có báo cáo PDF và chỉ mục minh chứng; RTL trùng hash ghi trong minh chứng | Đối chiếu SHA-256 RTL trong summary với `rtl/` | `Nhom11_BaoCao_I2C_Master_IP.pdf`, [evidence/README.md](../evidence/README.md) | Có (05/12/2026) |

### 7.2 Giả định môi trường

Đây là điều kiện hệ thống bên ngoài phải bảo đảm, không phải tiêu chí đạt của IP.

| Mã | Giả định |
|---|---|
| ENV-01 | Chỉ một master trên bus, có điện trở kéo lên. IP không có arbitration |
| ENV-02 | Bus rảnh (SCL = SDA = 1) trước khi phát `start`. IP không kiểm SDA trước START; chỉ chờ khi SCL đang thấp |
| ENV-03 | `start` là xung, hạ trước khi giao dịch xong. Giữ `rw`, `slave_addr`, `use_reg`, `reg_addr`, `nbytes`, `wdata` ổn định ở chu kỳ `start`. Đặt byte kế lên `wdata` trong khoảng 1 byte I2C sau `wdata_taken`. Lấy `rdata` khi có `rdata_valid` |
| ENV-04 | `clk` đúng `SYS_CLK_HZ`. Nhả `rst_n` đồng bộ với `clk` do hệ thống ngoài lo (top Basys 3 đã có) |
| ENV-05 | Slave tuân chuẩn I2C và thả SCL trong thời gian hữu hạn. IP không lọc địa chỉ dành riêng |
| ENV-06 | Trên Basys 3: công tắc giữ ổn định khi nhấn nút; cổng I/O được đặt false path |

### 7.3 Giới hạn

| Mã | Giới hạn |
|---|---|
| LIM-01 | Không timeout, không bus recovery. SCL bị giữ vô hạn thì IP chờ vô hạn. Slave đang kéo SDA thấp lúc master reset có thể giữ bus thấp sau reset |
| LIM-02 | Không Fast-mode 400 kHz, multi-master, địa chỉ 10-bit, APB/AXI, FIFO |
| LIM-03 | Chỉ QDIV 1/2/250 được kiểm; không suy ra mọi tỉ số tham số |
| LIM-04 | Formal chỉ 15 safety assertion ở QDIV 1/2; không chứng minh nội dung dữ liệu, liveness hay QDIV = 250 |
| LIM-05 | Timing bus đo trong mô phỏng số với pull-up lý tưởng; không có thời gian sườn, điện dung, nhiễu |
| LIM-06 | Mô phỏng timing sau route (SDF) chưa hoàn tất. Không nạp và đo trên board thật (phạm vi đã chốt dùng mô phỏng mức board) |
| LIM-07 | Chưa kiểm Vivado từ chối cấu hình tham số sai |

## 8. Luồng ASIC front-end (bổ sung 12/2026)

Các mục tiêu dưới đây được đặt **sau** khi đồ án đã nộp (12/2026), khi bổ sung luồng front-end ASIC cho lõi A trên thư viện Sky130 HD. Chúng không thuộc danh sách nghiệm thu ở mục 7. RTL không đổi (SHA256 `f7b87e1f…`). Chi tiết cách làm và log: [ke_hoach_bo_sung_front_end.md](ke_hoach_bo_sung_front_end.md); kết quả máy đọc: `asic/out/summary.json`.

| Mã | Mục tiêu | Ngưỡng | Đạt được | Trạng thái |
|---|---|---|---|---|
| ASIC-01 | Lint Verilator `-Wall` sạch ở QDIV 250/2/1 | 0 cảnh báo chưa xét | 1 cảnh báo `WIDTHEXPAND` đã xét, miễn trừ có lý do; 0 còn lại | Đạt |
| ASIC-02 | Code coverage của `i2c_master.v` (gộp 3 seed) | ≥ 95 %, mọi điểm chưa phủ có giải thích | 99,6 % (446/448); chỉ nhánh `default` FSM không thể đạt (A1) | Đạt |
| ASIC-03 | Tổng hợp Sky130 HD, clock 100 MHz | Không latch, `check` 0 lỗi | 401 cell, 76 FF, 3759,9 µm² | Đạt |
| ASIC-04 | Chèn scan, 1 chuỗi | Mọi FF có trong chuỗi; test chuỗi PASS | 76/76 FF, 4250,3 µm² (+13,0 %), 336 kiểm tra PASS | Đạt |
| ASIC-05 | Netlist chạy T1–T21 như RTL | Cùng số kiểm tra PASS, SVA 0 | 2067 / 2060 / 2054 (seed 1 / 42 / 2026) | Đạt |
| ASIC-06 | Tương đương RTL ↔ netlist (có và không scan) | Mọi điểm được chứng minh | 77/77 cả hai | Đạt |
| ASIC-07 | STA trước layout, setup ở ss và hold ở ff | Slack ≥ 0 | Setup +2,678 ns (ss), hold +0,147 ns (ff); Fmax ≈ 137 MHz | Đạt |
| ASIC-08 | Công suất ở tt, 100 MHz | Báo cáo được (chưa đặt ngưỡng) | ≈ 0,32 mW theo VCD mô phỏng netlist | Ghi nhận |

Giới hạn: chưa có ATPG, mô phỏng SDF và sửa design rule cho các net fanout lớn (`rst_n`, `scan_en`). Đây là việc của back-end, nằm ngoài phạm vi.
