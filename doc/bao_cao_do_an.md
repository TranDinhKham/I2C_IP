# THIẾT KẾ VÀ KIỂM CHỨNG LÕI IP I2C MASTER TRÊN FPGA SỬ DỤNG VERILOG/SYSTEMVERILOG

**Môn:** Thiết kế vi mạch số và lõi IP  
**Nhóm 11:** Ngô Việt Hoàng – 23200086; Trần Đình Khâm – 23200044  
**Trường:** Trường Đại học Khoa học Tự nhiên, ĐHQG-HCM  
**Ngày cập nhật:** 10/12/2026  
**Trạng thái:** bản nộp, bổ sung chương 6 (luồng ASIC front-end) ngày 10/12/2026.

## Tóm tắt

Báo cáo trình bày thiết kế và kiểm chứng một lõi IP I2C Master viết bằng Verilog cho FPGA Artix-7 (board Basys 3). Lõi hỗ trợ START, STOP, repeated START, địa chỉ 7 bit, ghi và đọc 1–255 byte, xử lý ACK/NACK và clock stretching; mỗi bit SCL được chia thành bốn pha bằng một bộ chia tần duy nhất. Lõi được kiểm chứng bằng testbench SystemVerilog gồm 21 nhóm test chạy với 3 seed ngẫu nhiên, monitor đo thời gian trên dây, 15 assertion, chứng minh hình thức và mô phỏng mức board. Trên Vivado, lõi dùng 89 LUT và 76 FF; top demo cho Basys 3 (93 LUT, 85 FF) đạt timing 100 MHz sau place & route với WNS +5,262 ns và tạo được bitstream. Một top demo thứ hai dùng chế độ thanh ghi để ghi và đọc 8 byte, đã đạt mô phỏng mức board. Nhóm không có board nên chưa đo trên phần cứng thật. Sau khi nộp, nhóm bổ sung luồng ASIC front-end trên thư viện cell chuẩn Sky130: lõi tổng hợp ra 401 cell (3759,9 µm²), được chèn scan, chứng minh tương đương với RTL, chạy lại toàn bộ test trên netlist và đạt STA ở ba corner. Báo cáo cũng tóm tắt một lõi mở rộng có giao diện APB3 do thành viên thứ hai thực hiện.

**Từ khóa:** I2C, FPGA, Verilog, SystemVerilog, kiểm chứng, Basys 3, ASIC, Sky130

## 1. Giới thiệu

### 1.1 Bài toán

I2C là chuẩn giao tiếp nối tiếp hai dây rất phổ biến: cảm biến, EEPROM, RTC, màn hình nhỏ đều dùng nó. Trong một hệ thống trên FPGA, logic điều khiển thường cần "nói chuyện" với các chip này. Vì vậy một lõi IP I2C Master gọn, dễ gắn vào thiết kế khác và đã được kiểm chứng kỹ là một khối dùng lại được nhiều lần.

Đề tài của nhóm là thiết kế lõi IP I2C Master ở mức RTL, kiểm chứng bằng mô phỏng và tổng hợp lên FPGA Artix-7 (board Basys 3). Lõi chính (gọi là **lõi A**) do Ngô Việt Hoàng thực hiện. Trần Đình Khâm làm thêm một **lõi mở rộng** có giao tiếp APB3 (gọi là **lõi B**), trình bày ngắn ở chương 7. Chương 6 là phần bổ sung sau khi nộp: đưa lõi A qua các bước front-end của quy trình ASIC trên thư viện Sky130.

### 1.2 Đối chiếu với đề tài đã đăng ký

Đề tài đăng ký yêu cầu: thiết kế RTL bằng Verilog/SystemVerilog; hỗ trợ START/STOP, Read/Write, địa chỉ 7 bit, ACK/NACK; mô phỏng và kiểm chứng bằng testbench; tổng hợp để đánh giá tài nguyên và khả năng triển khai trên FPGA. Bảng dưới cho thấy từng yêu cầu được lõi A đáp ứng ở đâu.

| Yêu cầu của đề tài | Lõi A thực hiện | Kiểm chứng bằng |
|---|---|---|
| Thiết kế RTL bằng Verilog/SystemVerilog | Lõi viết bằng Verilog (một module khoảng 400 dòng, có vài cấu trúc SystemVerilog như `$fatal` kiểm tham số); testbench viết bằng SystemVerilog | Chương 3, chương 4 |
| START / STOP | Các trạng thái START, STOP, RESTART (repeated START) trong FSM | Assertion A6, A7; mọi test có kiểm số START/STOP trên dây |
| Read / Write | Ghi và đọc 1–255 byte, có hoặc không có byte địa chỉ thanh ghi | T1–T3, T8–T11, T13, T16, T17 |
| Địa chỉ 7 bit | Cổng `slave_addr[6:0]`, byte đầu = địa chỉ + bit R/W | 5 slave mô phỏng ở 5 địa chỉ khác nhau; T4, T14 dùng địa chỉ không tồn tại |
| Xử lý ACK / NACK | Nhận ACK/NACK của slave, báo `ack_err` và dừng bằng STOP; master tự NACK byte đọc cuối | T4, T12, T14, T18, T19, T21; assertion A10, A11, A13 |
| Mô phỏng, kiểm chứng bằng testbench | 21 nhóm test, 3 seed ngẫu nhiên, monitor đo thời gian trên dây, 15 assertion, chứng minh hình thức, mô phỏng mức board | Chương 4 |
| Tổng hợp, đánh giá tài nguyên | Vivado: 89 LUT / 76 FF cho lõi; 93 LUT / 85 FF cho cả top demo | Chương 5 |
| Khả năng triển khai trên FPGA | Place & route đạt timing 100 MHz, tạo được bitstream cho Basys 3, mô phỏng mức chân bằng Vivado XSim | Chương 5, mục 4.7 |

Như vậy lõi A tự nó đã phủ đủ phạm vi đề tài. Lõi B và luồng ASIC ở chương 6 là phần làm thêm, không thay thế lõi A.

### 1.3 Điều kiện thực hiện

Nhóm **không có board Basys 3** để đo thực tế. Vì vậy mọi kết quả trong báo cáo đến từ mô phỏng, chứng minh hình thức và báo cáo của công cụ tổng hợp. Vivado được dùng cho hai việc: (1) tổng hợp, place & route, kiểm tra timing và tạo bitstream; (2) mô phỏng top Basys 3 ở mức chân bằng XSim, thay cho việc bấm nút và nhìn LED trên board thật. Báo cáo không khẳng định thiết kế đã chạy trên phần cứng.

| Công cụ | Dùng để |
|---|---|
| Icarus Verilog 12 và 14 | Chạy testbench lõi, testbench board và các probe (lượt chạy lại cuối dùng bản 14.0) |
| Yosys (YoWASP) | Ước lượng tổng hợp; chứng minh hình thức (k-induction) |
| Vivado 2023.2 | Tổng hợp, place & route, timing, bitstream; mô phỏng mức board bằng XSim |
| GTKWave, Python | Xem dạng sóng; vẽ hình và giải mã byte từ file VCD |
| Verilator 5.055, Yosys 0.71, OpenSTA 3.2.0, thư viện Sky130 HD | Luồng ASIC front-end ở chương 6: lint, coverage, tổng hợp, kiểm tra tương đương, STA, công suất |

## 2. Cơ sở về giao thức I2C

Phần này chỉ tóm tắt những gì cần để hiểu thiết kế. Tài liệu gốc là đặc tả UM10204 của NXP [1]. Báo cáo giữ cách gọi master/slave như trong mã nguồn (bản UM10204 mới gọi là controller/target).

### 2.1 Bus hai dây open-drain

I2C chỉ có hai dây: **SCL** (clock) và **SDA** (dữ liệu). Cả hai là kiểu **open-drain**: mỗi thiết bị chỉ có thể **kéo dây xuống 0** hoặc **thả dây ra**. Khi không ai kéo, điện trở pull-up đưa dây lên 1. Vì thế không bao giờ có chuyện hai thiết bị lái hai mức ngược nhau gây chập. Mức trên dây là phép AND của tất cả thiết bị: chỉ cần một thiết bị kéo xuống là dây bằng 0.

![Hình 2.1. Bus I2C open-drain: các thiết bị chỉ kéo xuống hoặc thả, pull-up đưa dây về 1](hinh/h2_1_bus_open_drain.png)

Trong lõi A, mỗi chân được tách thành hai tín hiệu: `scl_oe`/`sda_oe` (1 = kéo xuống, 0 = thả) và `scl_i`/`sda_i` (mức đọc lại từ dây). Bộ đệm ba trạng thái đặt ở top: `assign sda = sda_oe ? 1'b0 : 1'bz;`. Lõi không bao giờ chủ động lái mức 1.

### 2.2 START, STOP và khung byte

Quy tắc cơ bản: **SDA chỉ được đổi khi SCL đang thấp**. Có hai ngoại lệ được dùng làm tín hiệu điều khiển:

- **START (S):** SDA đi xuống khi SCL đang cao, báo bắt đầu giao dịch.
- **STOP (P):** SDA đi lên khi SCL đang cao, báo kết thúc giao dịch.
- **Repeated START (Sr):** một START mới phát ngay trong giao dịch, không qua STOP. Dùng khi cần đổi chiều từ ghi sang đọc mà không nhả bus.

Dữ liệu đi theo từng byte, MSB trước. Sau 8 bit là **bit thứ 9 (ACK/NACK)**, do **bên nhận** lái: kéo SDA xuống 0 là ACK ("đã nhận"), để SDA bằng 1 là NACK. Byte đầu tiên luôn là địa chỉ 7 bit ghép với bit R/W (0 = ghi, 1 = đọc). Ví dụ địa chỉ 0x50 ghi thì byte trên dây là 0xA0.

![Hình 2.2. Khung byte địa chỉ: START, 7 bit địa chỉ, R/W, ACK của slave, STOP](hinh/h2_2_khung_byte.png)

Ai lái bit thứ 9 là điểm hay bị hỏi:

- Master **ghi**: slave lái ACK/NACK. NACK nghĩa là slave từ chối, master phải dừng.
- Master **đọc**: master lái ACK/NACK. Master ACK nếu còn muốn đọc tiếp và **NACK ở byte cuối** để báo slave thôi gửi. NACK này là bình thường, không phải lỗi.

### 2.3 Clock stretching

Slave được phép **giữ SCL ở mức thấp** để kéo dài thời gian khi chưa kịp xử lý. Master đã thả SCL nhưng đọc lại vẫn thấy 0 thì phải chờ cho tới khi SCL thực sự lên 1 rồi mới đếm tiếp. Lõi A hỗ trợ cơ chế này (mục 3.4).

### 2.4 Các giao dịch lõi A hỗ trợ

| Chế độ | Chuỗi trên bus |
|---|---|
| Ghi trực tiếp | S, ADDR+W, A, D0, A, …, Dn, A, P |
| Đọc trực tiếp | S, ADDR+R, A, D0, A, …, Dn, NA, P |
| Ghi có địa chỉ thanh ghi | S, ADDR+W, A, REG, A, D0, A, …, P |
| Đọc có địa chỉ thanh ghi | S, ADDR+W, A, REG, A, **Sr**, ADDR+R, A, D0, A, …, Dn, NA, P |

(A = ACK, NA = NACK. Chế độ "có địa chỉ thanh ghi" là cách truy cập điển hình của EEPROM và cảm biến.)

### 2.5 Thông số thời gian Standard-mode

Lõi A nhắm Standard-mode, SCL tối đa 100 kHz. Các ngưỡng chính theo UM10204 [1]:

| Thông số | Ý nghĩa | Ngưỡng |
|---|---|---|
| f_SCL | Tần số SCL | ≤ 100 kHz |
| tLOW / tHIGH | Thời gian SCL thấp / cao | ≥ 4,7 µs / ≥ 4,0 µs |
| tHD;STA | Giữ sau START trước khi SCL xuống | ≥ 4,0 µs |
| tSU;STA | Thiết lập trước repeated START | ≥ 4,7 µs |
| tSU;STO | Thiết lập trước STOP | ≥ 4,0 µs |
| tBUF | Bus rảnh giữa STOP và START kế tiếp | ≥ 4,7 µs |
| tSU;DAT / tHD;DAT | SDA ổn định trước / sau cạnh SCL | ≥ 0,25 µs / ≥ 0 µs |
| tVD;DAT, tVD;ACK | Từ cạnh xuống SCL tới khi SDA hợp lệ | ≤ 3,45 µs |

## 3. Thiết kế lõi IP

### 3.1 Giao diện và cách dùng

Lõi có hai tham số: `SYS_CLK_HZ` (mặc định 100 MHz) và `I2C_HZ` (mặc định 100 kHz).

| Cổng | Hướng | Rộng | Chức năng |
|---|---|---:|---|
| `clk`, `rst_n` | vào | 1 | Clock hệ thống; reset bất đồng bộ tích cực thấp |
| `start` | vào | 1 | Yêu cầu bắt đầu giao dịch, chỉ được nhận khi rảnh |
| `rw` | vào | 1 | 0 ghi, 1 đọc |
| `slave_addr` | vào | 7 | Địa chỉ slave |
| `use_reg`, `reg_addr` | vào | 1, 8 | Có gửi byte địa chỉ thanh ghi không, và giá trị của nó |
| `nbytes` | vào | 8 | Số byte dữ liệu 1–255 (0 được hiểu là 1) |
| `wdata` / `wdata_taken` | vào / ra | 8 / 1 | Byte cần ghi / xung báo lõi đã lấy byte, đưa byte tiếp theo |
| `rdata` / `rdata_valid` | ra | 8 / 1 | Byte vừa đọc / xung báo có byte mới |
| `busy` | ra | 1 | Lõi đang thực hiện giao dịch |
| `done` | ra | 1 | Xung một chu kỳ khi giao dịch kết thúc bằng STOP |
| `ack_err` | ra | 1 | Slave NACK; giữ tới lần `start` kế tiếp hoặc reset |
| `scl_i`, `sda_i` | vào | 1 | Mức đọc lại từ bus |
| `scl_oe`, `sda_oe` | ra | 1 | 1 kéo dây xuống, 0 thả dây |

Cách dùng từ phía logic hệ thống:

1. Khi `busy = 0`: đặt `rw`, `slave_addr`, `use_reg`, `reg_addr`, `nbytes`. Nếu ghi thì đặt luôn byte đầu tiên lên `wdata`.
2. Phát `start = 1` một chu kỳ. Lõi chốt toàn bộ tham số, `busy` lên 1. Thay đổi đầu vào sau đó không ảnh hưởng giao dịch đang chạy.
3. Khi ghi nhiều byte: mỗi lần thấy `wdata_taken`, đưa byte kế tiếp lên `wdata`. Bên cấp dữ liệu có khoảng một byte I2C (cỡ 90 µs) để chuẩn bị.
4. Khi đọc: mỗi lần `rdata_valid = 1` thì lấy `rdata`.
5. Chờ `done`. Kiểm tra `ack_err`: bằng 1 nghĩa là slave đã từ chối địa chỉ hoặc một byte ghi.

### 3.2 Kiến trúc

Lõi gồm năm phần: khối chốt tham số và đếm byte, buffer ghi một byte, thanh ghi dịch 8 bit, bộ chia tần 4 pha và FSM điều khiển. Hai tín hiệu đọc lại từ bus đi qua bộ đồng bộ hai flip-flop trước khi FSM dùng.

![Hình 3.1. Kiến trúc dữ liệu và điều khiển của lõi A](fig/so_do_kien_truc.png)

- **Chốt tham số:** tại trạng thái rảnh, một lệnh `start` chốt địa chỉ, chiều, byte thanh ghi, số byte và byte ghi đầu. `nbytes = 0` được đổi thành 1 ngay lúc chốt để bộ đếm byte không bao giờ bằng 0 trong giao dịch.
- **Buffer ghi một byte:** lõi lấy trước byte kế tiếp vào buffer trong lúc đang gửi byte hiện tại, nên dữ liệu chảy liên tục mà không cần FIFO.
- **Thanh ghi dịch:** dịch ra MSB trước khi ghi, dịch vào khi đọc.
- **Bộ đồng bộ 2 FF:** SCL/SDA từ chân ngoài không đồng bộ với `clk`, nên phải qua hai flip-flop để tránh metastability.

### 3.3 Bộ chia tần 4 pha

Mỗi chu kỳ SCL được chia thành 4 phần bằng nhau, gọi là **quarter** Q0–Q3. Độ dài một quarter là `QDIV` chu kỳ clock hệ thống:

`QDIV = (SYS_CLK_HZ / I2C_HZ) / 4 = (100 000 000 / 100 000) / 4 = 250` → 1 quarter = 2,5 µs.

Mọi hành động của FSM xảy ra ở **cuối** một quarter (khi xung `qtick` bằng 1). Với một bit dữ liệu:

| Thời điểm | Hành động | Lý do |
|---|---|---|
| Cuối Q0 | Thả SCL (SCL lên 1) | Bắt đầu nửa cao của clock |
| Cuối Q1 | Lấy mẫu SDA (khi đọc dữ liệu hoặc nhận ACK) | Đúng giữa nửa cao, SDA chắc chắn đã ổn định |
| Cuối Q2 | Kéo SCL xuống 0 | Kết thúc nửa cao |
| Cuối Q3 | Đặt bit kế tiếp lên SDA | Đúng giữa nửa thấp, xa cả hai cạnh SCL |

![Hình 3.2. Bốn pha của một bit trong lõi A: SDA chỉ đổi ở giữa nửa thấp, lấy mẫu ở giữa nửa cao](hinh/h3_3_bon_pha.png)

Kết quả là SCL thấp 5 µs, cao 5 µs (chu kỳ 10 µs, 100 kHz), và SDA đổi 2,5 µs sau cạnh xuống, 2,5 µs trước cạnh lên. Cả hai đều có dư khá xa so với ngưỡng tVD ≤ 3,45 µs và tSU;DAT ≥ 0,25 µs. Các trạng thái START, STOP, RESTART dùng cùng bốn pha nhưng với thao tác riêng, ví dụ START kéo SDA xuống ở cuối Q0 khi SCL còn cao, rồi mới kéo SCL xuống ở cuối Q2.

### 3.4 Clock stretching và một lỗi tìm được khi kiểm chứng

Điều kiện phát hiện slave giữ SCL rất đơn giản:

`stretch = !scl_oe_r && !scl_in`

Tức là lõi đã thả SCL (`scl_oe_r = 0`) nhưng SCL đọc lại vẫn bằng 0. Khi `stretch = 1`, cả bộ đếm chia tần lẫn xung `qtick` của FSM đều bị chặn, lõi đứng yên cho tới khi SCL thực sự lên 1.

Bản RTL đầu tiên chỉ dừng bộ đếm chứ không chặn `qtick`. Khi `QDIV = 1`, bộ đếm luôn bằng 0 nên `qtick` vẫn bật mỗi chu kỳ và FSM chạy tiếp dù SCL đang bị giữ. Lỗi này lộ ra khi rà soát lại RTL và được tái hiện bằng một probe chạy ở QDIV = 1; cách sửa là đưa `!stretch` vào chính điều kiện `qtick`. Đây là ví dụ cho thấy việc chạy test ở nhiều giá trị tham số giúp lộ lỗi mà cấu hình mặc định (QDIV = 250) không bao giờ gặp.

Lõi chưa có timeout: nếu một slave giữ SCL mãi mãi thì lõi chờ mãi (xem mục 8.2).

Hình 3.3 là một phần sơ đồ RTL do Vivado elaborate từ mã nguồn (chưa tổng hợp). Có thể nhìn thấy đúng các khối vừa mô tả: thanh ghi đồng bộ `scl_sync_reg`, hai cổng đảo và cổng AND tạo `stretch`, bộ đếm `div_cnt_reg` với bộ cộng và mux, phép so sánh tạo `qtick`, và thanh ghi trạng thái `state_reg`.

![Hình 3.3. Một phần sơ đồ RTL elaborated của lõi trong Vivado: state_reg, bộ đếm div_cnt_reg, so sánh qtick và cổng AND tạo stretch](hinh/vivado_schematic.png)

### 3.5 Máy trạng thái (FSM)

FSM có 10 trạng thái, mã đúng như trong RTL:

| Mã | Trạng thái | Việc làm |
|---:|---|---|
| 0 | IDLE | Thả cả hai dây, chờ `start` |
| 1 | START | Tạo START: SDA xuống khi SCL cao, rồi SCL xuống |
| 2 | ADDR | Gửi 8 bit địa chỉ + R/W |
| 3 | ADDR_ACK | Thả SDA, đọc ACK/NACK của slave cho byte địa chỉ |
| 4 | WRITE | Gửi 8 bit (byte thanh ghi hoặc dữ liệu) |
| 5 | WRITE_ACK | Đọc ACK/NACK của slave cho byte vừa ghi |
| 6 | READ | Nhận 8 bit từ slave |
| 7 | READ_ACK | Master gửi ACK (còn đọc) hoặc NACK (byte cuối) |
| 8 | STOP | Tạo STOP: SCL lên, rồi SDA lên; phát `done` |
| 9 | RESTART | Thả SDA, thả SCL để chuẩn bị repeated START, rồi quay lại START |

![Hình 3.4. FSM 10 trạng thái của lõi A (rút gọn đường lặp pha/bit)](fig/so_do_fsm.png)

Ví dụ đi qua FSM cho giao dịch **đọc 2 byte từ thanh ghi 0x10 của EEPROM 0x54**:

IDLE → START → ADDR (gửi 0xA8) → ADDR_ACK (slave ACK) → WRITE (gửi 0x10) → WRITE_ACK (ACK, vì là lệnh đọc nên chuyển) → RESTART → START (Sr) → ADDR (gửi 0xA9) → ADDR_ACK → READ (byte 1) → READ_ACK (master ACK) → READ (byte 2) → READ_ACK (master NACK vì byte cuối) → STOP → IDLE.

Quyết định ACK/NACK khi đọc nằm ở một dòng: `sda_oe_r <= ~last_byte`, với `last_byte = (byte_cnt == 1)`. Còn byte thì kéo SDA (ACK), byte cuối thì thả SDA (NACK).

### 3.6 Xử lý lỗi và tình huống đặc biệt

| Tình huống | Lõi A xử lý |
|---|---|
| Slave NACK byte địa chỉ (không tồn tại) | `ack_err = 1`, chuyển ngay sang STOP, không gửi byte nào nữa |
| Slave NACK một byte ghi | `ack_err = 1`, dừng bằng STOP, các byte còn lại không được gửi |
| Đọc tới byte cuối | Master NACK rồi STOP; không đặt `ack_err` vì đây là kết thúc bình thường |
| `start` khi đang bận | Bị bỏ qua, giao dịch đang chạy không bị ảnh hưởng |
| Reset giữa giao dịch | Lõi về IDLE ngay, thả cả hai dây |
| Slave giữ SCL | Lõi chờ (mục 3.4) |
| Tham số sai (tần số ≤ 0, QDIV < 1) | Bị từ chối ngay lúc biên dịch bằng `$fatal` |

### 3.7 Một số lựa chọn thiết kế

- **Một lệnh = cả giao dịch.** Logic hệ thống chỉ cần phát một xung `start`, không phải điều khiển từng byte. Đổi lại, lõi không linh hoạt bằng kiểu điều khiển từng byte qua thanh ghi như lõi B.
- **4 pha đều nhau.** Đơn giản, dễ kiểm và cho tVD, tSU;DAT dư nhiều. Nhược điểm là tỉ lệ 50/50 không đạt Fast-mode 400 kHz (tLOW sẽ chỉ 1,25 µs, dưới ngưỡng 1,3 µs).
- **Buffer ghi một byte thay vì FIFO.** Đủ để truyền liên tục, tốn ít tài nguyên.
- **`ack_err` được giữ lại** tới giao dịch sau, để logic hệ thống không bỏ lỡ lỗi nếu chỉ kiểm tra sau khi `done` đã qua.

### 3.8 Top demo trên Basys 3

Để triển khai lên FPGA, lõi được đặt trong top `basys3_top` cho chip xc7a35tcpg236-1. Top giữ giao dịch đơn giản một byte, không dùng địa chỉ thanh ghi.

| Tín hiệu board | Vai trò |
|---|---|
| SW[15] | Chọn đọc / ghi |
| SW[14:8] | Địa chỉ slave 7 bit |
| SW[7:0] | Byte cần ghi |
| BTNC | Phát lệnh `start` (qua bộ chống dội khoảng 10 ms) |
| BTNU | Reset |
| LED[7:0] | Byte đọc được |
| LED13 / LED14 / LED15 | Busy / đã xong / lỗi NACK |
| Pmod JA1 (chân J1) / JA2 (chân L2) | SCL / SDA, open-drain, bật pull-up nội của FPGA |

Đọc nhiều byte và repeated START không có trong top này; các chức năng đó được kiểm ở mức lõi (chương 4) và được đưa lên board bằng top thứ hai ở mục 3.9.

### 3.9 Top demo chế độ thanh ghi

Với EEPROM thật, lệnh "ghi một byte" ở chế độ trực tiếp chỉ đặt con trỏ địa chỉ chứ không lưu dữ liệu, nên top một byte không demo được cảnh ghi rồi đọc lại. Top thứ hai `basys3_top_reg` luôn bật `use_reg` và dùng thêm hai nút. Top một byte giữ nguyên để làm mốc hồi quy và là top của bitstream ở chương 5.

| Tín hiệu board | Vai trò |
|---|---|
| BTNL | Chốt địa chỉ thanh ghi = SW[7:0] |
| BTNC | SW15 = 0: ghi 1 byte SW[7:0]. SW15 = 1: đọc 8 byte liên tiếp, có repeated START |
| BTNR | Ghi 8 byte mẫu SW[7:0], SW[7:0]+1, …, +7 |
| SW[2:0] | Chọn byte hiện trên LED[7:0] trong bộ đệm 8 byte đọc về |
| LED12 | Bộ đệm hợp lệ (lần đọc gần nhất nhận đủ 8 byte, không NACK) |

Khi ghi nhiều byte, top tạo byte thứ k bằng SW[7:0] + k và tăng k sau mỗi xung `wdata_taken` của lõi. Đây là cách dùng cơ chế bắt tay ở mục 3.1. Khi đọc, mỗi xung `rdata_valid` cất một byte vào bộ đệm.

## 4. Kiểm chứng

### 4.1 Chiến lược

Mục tiêu không chỉ là "chạy thấy đúng" mà là có bằng chứng rằng bộ kiểm chứng **bắt được lỗi thật**. Nhóm dùng nhiều lớp kiểm tra bổ sung cho nhau:

1. **Testbench tự kiểm tra:** 21 nhóm test T1–T21, mỗi nhóm tự so sánh kết quả và in PASS/FAIL. Chạy với 3 seed ngẫu nhiên.
2. **Slave và monitor chỉ nhìn dây bus:** dữ liệu và ACK được kiểm từ phía slave, thời gian được đo trực tiếp trên SCL/SDA, không tin vào cờ do chính DUT báo.
3. **Assertion (SVA):** 15 thuộc tính kiểm từng chu kỳ trên tín hiệu bên trong lõi.
4. **Chứng minh hình thức:** chứng minh 15 assertion trên đúng cho mọi chuỗi đầu vào (ở QDIV nhỏ).
5. **Cài lỗi có chủ đích:** sửa sai lõi hoặc dạng sóng để xem testbench có báo lỗi không.
6. **Mô phỏng mức board:** kích thích nút/công tắc của top Basys 3 bằng Icarus và Vivado XSim.

Một lượt chạy chỉ được tính đạt khi log có dòng `ALL TESTS PASSED` (hoặc `BOARD TEST PASSED`), 0 vi phạm assertion và không có dòng ERROR/FAILED/TIMEOUT. Mã thoát 0 là chưa đủ, vì testbench luôn kết thúc bằng `$finish`.

### 4.2 Môi trường kiểm chứng

![Hình 4.1. Môi trường kiểm chứng lõi A: 5 slave mô phỏng và 2 monitor cùng gắn trên bus open-drain](hinh/h4_1_moi_truong_tb.png)

Năm mô hình slave có địa chỉ và hành vi khác nhau để tạo đủ tình huống:

| Địa chỉ | Hành vi |
|---:|---|
| 0x50 | Một thanh ghi, phản hồi bình thường |
| 0x3C | Giữ SCL 20 µs sau mỗi byte (clock stretching); NACK byte ghi thứ ba |
| 0x54 | EEPROM 256 byte, con trỏ tự tăng (giống 24C02 về chức năng) |
| 0x55 | NACK ngay byte địa chỉ thanh ghi |
| 0x56 | Nhận byte thanh ghi rồi NACK byte ADDR+R sau repeated START |

Hai monitor đo thời gian trên dây: monitor thứ nhất đo tLOW, tHIGH, tHD;STA, tSU;STA, tSU;STO, tBUF; monitor thứ hai đo chu kỳ SCL, tSU;DAT, tHD;DAT trên mọi lần SDA đổi, và tự giải mã bit để tách riêng tVD;DAT, tVD;ACK của những bit do master lái. Mỗi thông số là một phép kiểm có ngưỡng, không chỉ in ra cho xem.

### 4.3 Ma trận chức năng – test

Bảng đầy đủ T1–T21 ở Phụ lục C. Bảng dưới gom theo chức năng:

| Chức năng | Test chính |
|---|---|
| Ghi / đọc một byte | T1, T2, T3 (20 giá trị ngẫu nhiên và biên 00/FF) |
| Ghi / đọc nhiều byte, địa chỉ thanh ghi | T8, T9, T10, T11, T13 |
| Giao dịch dài 255 byte | T16 |
| Ma trận tổ hợp (chế độ × mẫu dữ liệu × độ dài) | T17 (32 ô + 2 ô dài 254/255 byte) |
| Địa chỉ không tồn tại (NACK địa chỉ) | T4, T14 |
| Slave NACK byte ghi giữa chừng / byte cuối | T12, T21 |
| NACK byte thanh ghi / NACK ADDR+R sau Sr | T18, T19 |
| Clock stretching | T5, T20 |
| `start` khi đang bận; `nbytes = 0` | T6, T15 |
| Reset giữa giao dịch | T7 |

### 4.4 Kết quả mô phỏng

| Lượt chạy | Kết quả | Đơn vị đếm |
|---|---|---|
| Lõi, seed 1 / 42 / 2026 | **ALL TESTS PASSED**: 2067 / 2060 / 2054 phép kiểm | Mỗi seed: 21 nhóm test, 148 giao dịch |
| Board, Icarus | BOARD TEST PASSED, 10 phép kiểm | Kịch bản B1–B4 |
| Board, Vivado XSim | BOARD_XSIM_PASSED, 17 phép kiểm | 3 giao dịch, chống dội đúng 10 ms như bitstream |
| Board chế độ thanh ghi, Icarus | BOARD REG TEST PASSED, 36 phép kiểm | Kịch bản R1–R6 |
| Probe tham số | Đạt, 45 phép kiểm ở mỗi QDIV 250 / 2 / 1 | 9 giao dịch mỗi QDIV |
| Probe clock stretching | Đạt, 240 phép kiểm | 24 ca: 8 vị trí giữ SCL × 3 QDIV |
| Probe reset | Đạt, 10 phép kiểm | Reset ở các thời điểm chọn trước |
| Assertion | 0 vi phạm trong mọi lượt trên | 15 assertion |

Ba seed có số phép kiểm khác nhau vì T3 và T13 sinh dữ liệu, thanh ghi và độ dài ngẫu nhiên theo seed; số nhóm test và số giao dịch giống nhau. Trích các dòng cuối log seed 1:

```text
M1_TIMING period_min_ns=10010.000 limit_min=10000 samples=16962 errors=0
M1_TIMING setup_min_ns=2500.000 limit_min=250 samples=19083 errors=0
M1_TIMING vd_dat_max_ns=2500.000 limit_max=3450 samples=9411 errors=0
SVA: 0 lan vi pham assertion (15 assertion A1..A15)
ALL TESTS PASSED (2067 kiem tra)
```

### 4.5 Thông số thời gian đo được

| Thông số | Giá trị xấu nhất đo được | Ngưỡng UM10204 | Kết luận |
|---|---:|---:|---|
| tLOW | 5,00 µs | ≥ 4,70 µs | Đạt |
| tHIGH | 5,01 µs | ≥ 4,00 µs | Đạt |
| tHD;STA | 5,00 µs | ≥ 4,00 µs | Đạt |
| tSU;STA (repeated START) | 10,02 µs | ≥ 4,70 µs | Đạt |
| tSU;STO | 5,01 µs | ≥ 4,00 µs | Đạt |
| tBUF | 5,04 µs | ≥ 4,70 µs | Đạt |
| Chu kỳ SCL | 10,01 µs (≈ 99,9 kHz) | ≥ 10,00 µs | Đạt |
| tSU;DAT | 2,50 µs | ≥ 0,25 µs | Đạt |
| tHD;DAT | 0 µs | ≥ 0 µs | Đạt |
| tVD;DAT / tVD;ACK | 2,50 µs | ≤ 3,45 µs | Đạt |

Các giá trị khớp với thiết kế 4 pha ở mục 3.3. Chu kỳ dài hơn 10 µs khoảng 10 ns (một chu kỳ clk) vì lõi chờ thấy SCL đã lên qua bộ đồng bộ rồi mới đếm tiếp; đây cũng chính là cơ chế giúp hỗ trợ clock stretching. tHD;DAT = 0 là do mô hình slave đổi SDA ngay tại cạnh xuống SCL, chuẩn cho phép giá trị này. Kết quả chỉ đúng cho bus số lý tưởng trong mô phỏng, chưa tính thời gian sườn lên và điện dung dây.

### 4.6 Assertion, chứng minh hình thức và cài lỗi

**Assertion.** 15 assertion A1–A15 kiểm các quy tắc như: FSM luôn có mã hợp lệ; SDA chỉ đổi khi SCL thấp, trừ START/STOP (A5); đúng thứ tự tạo START/STOP (A6, A7); `done` chỉ rộng một chu kỳ (A8); tham số không đổi khi bận (A9); dừng đúng khi slave NACK (A10, A11); ACK khi còn byte, NACK ở byte đọc cuối (A13); repeated START chỉ xuất hiện trong lệnh đọc có thanh ghi (A15).

**Chứng minh hình thức.** Yosys chạy k-induction trên cùng 15 assertion với đầu vào tự do. Kết quả: **chứng minh thành công ở QDIV = 1 (độ sâu 23) và QDIV = 2 (độ sâu 30)**. Formal chỉ chạy được ở QDIV nhỏ (QDIV = 250 làm không gian trạng thái quá lớn) và chỉ chứng minh thuộc tính an toàn, không chứng minh nội dung dữ liệu. Nội dung dữ liệu được kiểm bằng mô phỏng.

**Cài lỗi.** Có hai bộ thử độc lập:

- *Bộ 16 control* trong lượt hồi quy cuối: 5 dạng sóng sai thời gian (chu kỳ ngắn, SDA đổi sát cạnh, SDA nhấp nháy khi SCL cao, tVD trễ cho dữ liệu và cho ACK), 3 lỗi dữ liệu đọc (sai bit 0, bằng X, bằng Z), master luôn ACK byte cuối, bỏ NACK byte ghi cuối, và 6 cấu hình tham số sai (5 + 5 + 6 = 16). Cả 16 đều bị phát hiện đúng ở phép kiểm mục tiêu.
- *Bộ 3 RTL cài lỗi* chạy lại độc lập khi kiểm tra chéo: SDA đổi trễ 5 µs, SCL nhanh (chia 5 thay vì 4), và bỏ NACK byte ghi cuối.

Lỗi thứ ba đáng kể nhất. Bản RTL lỗi bỏ qua NACK nếu slave từ chối **byte ghi cuối cùng**. Với testbench cũ (chỉ có T1–T20), lỗi này **lọt qua hoàn toàn**:

```text
ALL TESTS PASSED (2054 kiem tra)      <- testbench cũ, RTL có lỗi
```

Lý do: T12 chỉ kiểm NACK ở byte giữa (byte 3 trong 5 byte), không có test nào NACK đúng byte cuối. Nhóm thêm T21 (ghi 3 byte, slave NACK byte thứ 3) và chạy lại:

```text
ERROR: T21: ack_err must be 1 at done for final-byte NACK
ERROR: T21: final-byte NACK result must remain set
FAILED: 2 / 762 kiem tra bi loi       <- testbench mới bắt được
```

Lượt thứ hai chạy chế độ rút gọn (`+CORE_ONLY`, bỏ T17–T20 cho nhanh) nên tổng chỉ có 762 phép kiểm; hai lỗi đều nằm ở T21.

Ví dụ này cho thấy số PASS lớn chưa chắc đã đủ; phải thử cài lỗi mới biết testbench có "mù" chỗ nào. Cũng cần nói rõ: không assertion nào bắt được lỗi này, chỉ T21.

### 4.7 Mô phỏng mức board

Top Basys 3 được mô phỏng ở mức chân với bốn kịch bản:

| Ca | Thao tác | Kết quả quan sát |
|---|---|---|
| B1 | Ghi 0x5A vào slave 0x50, nhấn BTNC có rung phím | Slave nhận 5A, chỉ một START, LED lỗi tắt |
| B2 | Chọn đọc từ 0x50 | LED[7:0] hiện 5A |
| B3 | Ghi tới địa chỉ 0x51 (không có slave) | LED15 sáng (NACK), bộ nhớ slave 0x50 giữ nguyên |
| B4 | Nhấn BTNU | Các LED trạng thái về 0 |

Bản Icarus rút ngắn bộ chống dội để chạy nhanh (10 phép kiểm). Bản Vivado XSim dùng đúng bộ chống dội 10 ms như bitstream, có mô phỏng rung phím và monitor tự giải mã byte/ACK trên dây (17 phép kiểm). Đây là mô phỏng RTL mức chân, không phải đo trên board thật.

![Hình 4.2. Vivado XSim mô phỏng top Basys 3 (B1–B3): sw = 505A → D05A → 5133, ba lần nhấn btnC; led = 4000 → 405A → C05A](hinh/xsim_board.png)

Hình 4.2 là sóng XSim mở lại từ kết quả mô phỏng đã lưu, không chạy lại. Mỗi lần nhấn btnC (có rung phím, chống dội 10 ms) tạo đúng một giao dịch, thấy được ở cụm xung SCL/SDA ngay sau đó. Giá trị `led` đọc như sau: bit 14 là cờ đã xong (0x4000); sau B2, LED[7:0] = 0x5A là byte đọc lại; sau B3, bit 15 bật (0xC05A) vì địa chỉ 0x51 bị NACK. Lần nhấn btnU (B4) nằm sát cuối thời gian mô phỏng nên không đọc rõ trong ảnh toàn cảnh này.

Top chế độ thanh ghi (mục 3.9) có testbench Icarus riêng, nối EEPROM giả lập 0x54 và đếm START/STOP trên dây:

| Ca | Thao tác | Kết quả quan sát |
|---|---|---|
| R1 | BTNL chốt thanh ghi 0x10, BTNR ghi 8 byte A0..A7 | EEPROM 0x10..0x17 = A0..A7, ô lân cận không đổi, 1 START / 1 STOP |
| R2 | SW15 = 1, BTNC đọc 8 byte, gạt SW[2:0] từ 0 tới 7 | Đúng 1 repeated START (2 START / 1 STOP), master NACK byte cuối, LED hiện lần lượt A0..A7 |
| R3 | SW15 = 0, BTNC ghi 1 byte 3C | Chỉ ô 0x10 đổi thành 3C |
| R4 | Đọc từ địa chỉ 0x51 (không có slave) | LED15 sáng, bộ đệm bị đánh dấu không hợp lệ, bus về rảnh |
| R5 | Đọc lại sau lỗi | Đọc đúng, byte 0 = 3C, byte 7 = A7 |
| R6 | Nhấn BTNU | Mọi LED về 0 |

Kết quả 36/36 phép kiểm đạt, SVA 0 vi phạm. Để chắc testbench này không đạt giả, nhóm thử cài hai lỗi vào top: bỏ phần tăng byte khi ghi nhiều byte, và cất mọi byte đọc vào cùng một ô. Testbench báo lỗi ở cả hai trường hợp (16 và 10 phép kiểm sai).

### 4.8 Dạng sóng tiêu biểu

Các hình 4.3 đến 4.7 đều là ảnh chụp GTKWave mở trực tiếp file VCD của lượt hồi quy cuối (`evidence/X016-final-20261205-150222-ip-seed-1.vcd`), không vẽ lại. Mã trạng thái FSM: 0 IDLE, 1 START, 2 ADDR, 3 ADDR_ACK, 4 WRITE, 5 WRITE_ACK, 6 READ, 7 READ_ACK, 8 STOP, 9 RESTART.

![Hình 4.3. GTKWave: T9 đọc 8 byte từ thanh ghi 0x10 của EEPROM 0x54 (khoảng 11,87–12,93 ms). Vạch đỏ (marker) ở 12 073 µs là lúc FSM vào 9 (RESTART)](hinh/gtk_t9_doc_eeprom.png)

Ở hình 4.3, nửa đầu là pha ghi: FSM đi 1 → 2 → 3 → 4 → 5 để gửi địa chỉ 0x54 + ghi và thanh ghi 0x10, rồi vào 9 (RESTART) tạo repeated START, đi tiếp 1 → 2 → 3 với địa chỉ 0x54 + đọc. Sau đó FSM lặp 6 (READ) → 7 (READ_ACK) tám lần. Mỗi byte đọc làm `rdata` đổi giá trị (6E, 16, 2F, 08, E8, 80, 68, FF), có một xung `rdata_valid`, và bộ đếm `rd_cnt` của slave tăng từ 1 tới 8. `eeprom.master_ack` là mức SDA mà slave đọc ở bit thứ chín: bằng 0 (master ACK) ở 7 byte đầu, lên 1 ở byte thứ tám (master NACK), sau đó FSM vào 8 (STOP). Phần ngoài cùng bên phải là giao dịch kế tiếp bắt đầu.

![Hình 4.4. GTKWave: T12 slave 0x3C NACK byte ghi thứ ba (khoảng 13,78–14,22 ms). Vạch đỏ (marker) ở 14 197 µs là lúc ack_err lên 1](hinh/gtk_t12_nack.png)

Ở hình 4.4, byte trên SDA là 78 (0x3C + ghi), rồi A1 và A2 được ACK, FSM đi 4 → 5 → 4 bình thường. Byte thứ ba A3 bị NACK: tại 5 (WRITE_ACK) `ack_err` lên 1 và FSM đi thẳng sang 8 (STOP), không quay lại 4. Hàng `wdata` là byte testbench đưa sẵn cho lõi: mỗi xung `wdata_taken` báo lõi đã chốt byte hiện tại vào buffer, testbench liền đưa byte kế tiếp, nên `wdata` luôn đi trước byte trên dây. Vì vậy A4 và A5 có hiện ở `wdata` nhưng không bao giờ xuất hiện trên SDA; điều này đúng thiết kế. Ở mép phải, giao dịch kế tiếp bắt đầu (`wdata` = CA, FSM về 1) và `ack_err` được xoá.

![Hình 4.5. GTKWave: T1 ghi 0xA5 vào slave 0x50 (0–200 µs). FSM đi 1 → 2 → 3 → 4 → 5 → 8; bit_cnt đếm 7 → 0 cho từng byte](hinh/gtk_t1_ghi.png)

Ở hình 4.5, trên dây có hai byte 0xA0 (địa chỉ 0x50 + ghi) và 0xA5, cả hai đều được slave ACK, rồi STOP và xung `done` ở khoảng 200 µs. Hàng `wdata` chỉ mang 0xA5 trong 20 ns rồi chuyển sang X (màu đỏ): ngay khi nhận `start`, lõi chốt 0xA5 vào buffer và phát `wdata_taken`, testbench liền đưa phần tử kế tiếp của mảng dữ liệu, vốn chưa khởi tạo vì giao dịch chỉ có một byte. Byte trên dây vẫn đúng 0xA5, chứng tỏ lõi dùng byte đã chốt chứ không đọc lại `wdata`.

![Hình 4.6. GTKWave: clock stretching ở T5. Slave 0x3C giữ SCL 20 µs sau bit ACK (slave1.scl_oe = 1); lõi thả SCL, thấy SCL vẫn thấp nên stretch = 1, phase đứng yên](hinh/gtk_t5_stretch.png)

Ở hình 4.6, trong khoảng slave giữ SCL, tín hiệu `stretch` của lõi bằng 1, `phase` và `state` (6 = READ) không đổi. Khi slave thả SCL, lõi đếm tiếp từ đúng quarter đang dở, nên bit đầu tiên của byte đọc vẫn có tHIGH đầy đủ.

![Hình 4.7. GTKWave: T4 ghi tới địa chỉ 0x23 không tồn tại. Ở xung SCL thứ 9 SDA vẫn cao (NACK), ack_err lên 1, FSM đi 3 (ADDR_ACK) → 8 (STOP)](hinh/gtk_t4_nack.png)

Ở hình 4.7, lõi gửi byte địa chỉ 0x46 (0x23 + ghi), `bit_cnt` đếm 7 → 0. Ở bit thứ 9 không slave nào kéo SDA, nên lõi lấy mẫu được 1 và đặt `ack_err = 1`, rồi đi thẳng sang STOP mà không gửi byte dữ liệu nào. `ack_err` giữ mức 1 sau khi `done` và chỉ bị xoá khi giao dịch kế tiếp nhận `start` (mép phải hình).

## 5. Tổng hợp và triển khai trên FPGA

### 5.1 Tài nguyên

Vivado 2023.2, chip xc7a35tcpg236-1 (Basys 3), clock 100 MHz:

| Thiết kế | LUT | FF | Ghi chú |
|---|---:|---:|---|
| Lõi `i2c_master` (tổng hợp OOC) | **89** | **76** | Khoảng 0,4 % LUT của chip |
| Top `basys3_top` (sau place & route) | **93** | **85** | Thêm 37 IOB, 1 BUFGCTRL |

Lõi rất nhỏ: dưới 0,5 % tài nguyên XC7A35T. Bảng hierarchy trong Vivado (hình 5.1) cho thấy bên trong top, lõi `u_i2c` chỉ còn 73 LUT / 58 FF và bộ chống dội `u_db_start` chiếm 20 LUT / 24 FF. Lõi trong top nhỏ hơn lõi đứng riêng (89 / 76) vì top cố định `nbytes = 1`, `use_reg = 0`, nên công cụ lược bỏ phần đếm nhiều byte, byte thanh ghi và repeated START. Yosys (công cụ mã nguồn mở) cho 131 LUT / 76 FF với lõi, khác Vivado do thuật toán ánh xạ khác nhau; báo cáo lấy số Vivado làm chính.

Top chế độ thanh ghi (mục 3.9) mới được ước lượng bằng Yosys: **269 LUT / 231 FF**, so với 118 LUT / 85 FF của top một byte cũng theo Yosys. Phần tăng chủ yếu do hai bộ chống dội mới (mỗi bộ có bộ đếm 20 bit) và bộ đệm 8 byte; ngoài ra lõi trong top này giữ lại phần đếm nhiều byte, byte thanh ghi và repeated START, là những phần công cụ lược bỏ ở top một byte. Top này chưa được build bằng Vivado.

![Hình 5.1. Utilization của top sau place & route (Vivado, theo hierarchy): 93 LUT, 85 FF, 37 IOB, 1 BUFGCTRL](hinh/vivado_util.png)

### 5.2 Timing

| Đại lượng | Top sau route |
|---|---:|
| Clock | 100 MHz (chu kỳ 10 ns) |
| WNS (setup) | **+5,262 ns** |
| WHS (hold) | **+0,174 ns** |
| Endpoint vi phạm | 0 / 201 |
| DRC / methodology | 0 vi phạm |
| Công suất ước lượng | 0,073 W |

WNS dương nghĩa là đường chậm nhất vẫn còn dư 5,262 ns trong chu kỳ 10 ns, nên thiết kế đạt 100 MHz. Kết luận này áp dụng cho các đường nội bộ (thanh ghi tới thanh ghi): XDC đặt false path cho cổng vào/ra vì công tắc, nút và SCL/SDA đều đi qua bộ đồng bộ, nên timing I/O không nằm trong phân tích. Lõi riêng sau tổng hợp có WNS +5,367 ns, ứng với Fmax ước lượng khoảng 215,8 MHz; đây chỉ là ước lượng sau tổng hợp, chưa tính trễ clock thật. Cần phân biệt clock hệ thống 100 MHz (FPGA chạy) với SCL 100 kHz (lõi tạo ra trên dây).

![Hình 5.2. Design Timing Summary của top sau route: WNS 5,262 ns, WHS 0,174 ns, 0/201 endpoint vi phạm](hinh/vivado_timing.png)

### 5.3 Bitstream

Vivado hoàn tất place & route và tạo được bitstream `basys3_top.bit` cho Basys 3, log không có ERROR hay CRITICAL WARNING. Do không có board, bitstream chưa được nạp. Hành vi của top được kiểm bằng mô phỏng XSim ở mục 4.7. Top chế độ thanh ghi chưa có bitstream; lệnh build là `vivado -mode batch -source fpga/build.tcl -tclargs reg`.

![Hình 5.3. Checkpoint đã route mở trong Vivado: cây netlist (basys3_top gồm u_db_start và u_i2c) và Device view của XC7A35T; phần logic dùng chỉ chiếm vài ô nhỏ](hinh/vivado_device.png)

## 6. Luồng ASIC front-end trên thư viện Sky130

Chương 5 triển khai lõi lên FPGA: Vivado ánh xạ RTL vào LUT và flip-flop có sẵn của Artix-7. Quy trình thiết kế ASIC của môn học còn những bước front-end mà FPGA không cần hoặc làm thay: tổng hợp lên thư viện cell chuẩn, chèn scan (DFT), kiểm chứng netlist và phân tích timing ở nhiều corner. Chương này bổ sung các bước đó cho lõi A. Phần này làm sau khi nộp đồ án (10/12/2026); mục tiêu đo được của từng bước ghi ở `doc/spec.md` mục 8 (ASIC-01 đến ASIC-08).

Phạm vi chỉ là front-end: đích cuối là một netlist mức cổng đã kiểm chứng kèm file ràng buộc, đủ để giao cho back-end. RTL dùng cho mọi bước là `rtl/i2c_master.v` đã nộp, không sửa dòng nào. Thư viện là SkyWater Sky130 HD (`sky130_fd_sc_hd`, công nghệ 130 nm mã nguồn mở [7]) với ba corner ss, tt, ff. Toàn bộ luồng chạy bằng một lệnh, `py -I asic/run_frontend.py` (7–9 phút), và ghi kết quả vào `asic/out/summary.json`. Lượt chạy ngày 10/12/2026 cho kết luận `ASIC_FRONTEND_PASSED`, không bước nào lỗi.

| Bước | Công cụ | Kết quả |
|---|---|---|
| Lint | Verilator 5.055 [9] | 0 cảnh báo ở QDIV 250 / 2 / 1 (1 cảnh báo đã xét và miễn trừ) |
| Code coverage | Verilator, 3 seed | 99,6 % (446/448) |
| Ràng buộc | SDC | Clock, uncertainty, input/output delay, môi trường điện, luật thiết kế |
| Tổng hợp | Yosys 0.71 + ABC | 401 cell, 76 FF, 3759,9 µm², không latch |
| Chèn scan | Script của nhóm | 1 chuỗi 76 FF, 4250,3 µm² (+13,0 %), test chuỗi 336/336 đạt |
| Mô phỏng netlist | Icarus 14 + mô hình cell Sky130 | T1–T21: 2067 / 2060 / 2054 phép kiểm đạt, SVA 0 vi phạm |
| Kiểm tra tương đương | Yosys | 77/77 điểm được chứng minh, cả với netlist có scan |
| STA trước layout | OpenSTA 3.2.0 [8] | Setup +2,678 ns (ss), hold +0,147 ns (ff), Fmax khoảng 137 MHz |
| Công suất | OpenSTA + VCD | Khoảng 323 µW ở corner tt |

### 6.1 Lint và code coverage

**Lint.** Verilator chạy `--lint-only -Wall` với ba bộ tham số mà hồi quy dùng (QDIV = 250, 2, 1). Khi chưa miễn trừ gì, công cụ báo đúng một cảnh báo `WIDTHEXPAND` ở dòng 129, `div_cnt == QDIV - 1`: thanh ghi `div_cnt` 8 bit được mở rộng lên 32 bit để so với hằng kiểu integer. Phép so sánh vẫn đúng với mọi QDIV hợp lệ, vì QDIV − 1 không vượt quá giá trị lớn nhất của `div_cnt`, và tổng hợp ra bộ so sánh 8 bit. Cảnh báo được miễn trừ trong `asic/lint_waiver.vlt`, chỉ đúng chỗ đó và có ghi lý do; RTL không sửa để giữ nguyên mã nguồn đã nộp. Sau miễn trừ, cả ba bộ tham số có 0 cảnh báo.

**Code coverage.** Testbench T1–T21 (kèm SVA) được biên dịch bằng Verilator với `--coverage`, chạy 3 seed, rồi gộp kết quả riêng cho module `i2c_master`:

| Loại | Phủ / tổng | Tỉ lệ |
|---|---:|---:|
| Line | 79 / 80 | 98,8 % |
| Branch | 80 / 81 | 98,8 % |
| Toggle | 244 / 244 | 100 % |
| Expression | 43 / 43 | 100 % |
| **Tổng** | **446 / 448** | **99,6 %** |

Điểm duy nhất chưa phủ (tính hai lần: một dòng và một nhánh) là `default: state <= S_IDLE;` ở dòng 368. FSM có 10 trạng thái mã hóa 4 bit nên mã 10–15 không bao giờ xuất hiện, và assertion A1 đã được chứng minh hình thức (mục 4.6). Nhánh này là lập trình phòng thủ, không phải thiếu test. Trên Verilator, số phép kiểm của ba seed là 2079 / 2071 / 2063, khác Icarus (2067 / 2060 / 2054), vì chuẩn IEEE để thuật toán của `$urandom` tùy trình mô phỏng; mỗi seed vẫn `ALL TESTS PASSED`, SVA 0 vi phạm.

Coverage chỉ cho biết dòng nào đã chạy, không cho biết kết quả của nó có được kiểm hay không: bản RTL lỗi ở mục 4.6 cũng chạy qua đúng những dòng đó mà vẫn đạt 2054 phép kiểm. Vì vậy coverage bổ sung chứ không thay cho việc cài lỗi.

### 6.2 Ràng buộc thời gian

XDC ở chương 5 viết cho top trên board và đặt false path cho mọi cổng vào/ra. Khi lõi là một IP trong SoC, cổng lệnh và dữ liệu nối với logic đồng bộ cùng clock, nên `asic/i2c_master.sdc` ràng buộc chúng thật:

| Ràng buộc | Giá trị | Lý do |
|---|---|---|
| `create_clock` | 10 ns | Clock hệ thống 100 MHz |
| `set_clock_uncertainty` | Setup 0,25 ns; hold 0,10 ns | Chưa có cây clock nên dự phòng skew và jitter. Hold chỉ dự phòng skew, vì hold so hai sự kiện trên cùng một cạnh clock |
| `set_clock_transition` | 0,15 ns | Slew clock lý tưởng trước khi dựng cây clock |
| `set_input_delay`, `set_output_delay` | 3 ns (30 % chu kỳ) | Giả định logic SoC bên ngoài dùng 30 % chu kỳ; `rst_n` cũng có input delay để kiểm recovery/removal |
| `set_driving_cell`, `set_load` | `buf_2`; 0,01 pF | Môi trường điện cụ thể thay cho cổng lý tưởng |
| `set_false_path` | Từ `scl_i`, `sda_i` | Hai chân bất đồng bộ, đã có bộ đồng bộ 2 FF |
| `set_max_transition`, `set_max_fanout` | 1,5 ns; 16 | Luật thiết kế |

Với SDC này, các đường vào → thanh ghi, thanh ghi → thanh ghi, thanh ghi → ra và đường reset bất đồng bộ đều được phân tích. Lõi không có đường vào → ra thuần tổ hợp vì mọi ngõ ra đều lấy từ thanh ghi.

Bản SDC đầu dùng uncertainty 0,25 ns cho cả setup lẫn hold. STA khi đó báo hold −0,003 ns ở corner ff trên đường Q → D nối thẳng của bộ đồng bộ (`scl_sync[0]` → `scl_in`). Nhóm tách hold uncertainty còn 0,10 ns với lý do ở bảng trên thì đạt +0,147 ns. Đây là sửa ràng buộc chứ không sửa mạch; trên chip thật, hold phải được kiểm lại với skew thật sau khi dựng cây clock.

### 6.3 Tổng hợp lên Sky130 HD

Script `asic/synth_sky130.tcl` đi theo ba pha dịch, tối ưu và ánh xạ:

1. Dịch: `read_verilog`, `hierarchy`, `proc`, rồi kiểm tra không có latch.
2. Tối ưu: `synth -flatten -nofsm`. Tùy chọn `-nofsm` giữ nguyên mã hóa trạng thái của RTL để bước kiểm tra tương đương ghép được từng flip-flop.
3. Ánh xạ: `dfflibmap` cho flip-flop, `abc -liberty -D 10000` cho logic tổ hợp với mục tiêu trễ 10 ns. Cell clock, cell trễ, fill và tap bị cấm dùng vì để dành cho back-end. Hằng số được thay bằng cell tie và dây nối thẳng bằng buffer, nên netlist không còn lệnh `assign`.

| Đại lượng (corner tt) | Giá trị |
|---|---:|
| Số cell / số loại cell | 401 / 41 |
| Diện tích | 3759,9 µm² |
| Flip-flop reset về 0 (`dfrtp_1`) + set về 1 (`dfstp_1`) | 68 + 8 = 76 |
| Diện tích phần tuần tự | 1911,8 µm² (50,8 %) |
| Latch / lỗi của `check -assert -mapped` | 0 / 0 |

Số flip-flop khớp với Vivado: 8 FF set về 1 trên Sky130 chính là 8 FDPE trên Artix-7 (bộ đồng bộ, `bit_cnt`, bit thấp của `byte_cnt`). Logic tổ hợp gồm các cổng nhỏ, nhiều nhất là `nand2` (61), `a21oi` (40), `nor2` (38), `o21ai` (35) và `mux2` (32). Một nửa diện tích là flip-flop vì lõi chủ yếu là các thanh ghi chốt lệnh và dữ liệu.

### 6.4 Chèn scan chain

Script `asic/scan_insert.py` thay 76 FF bằng scan-FF cùng kiểu reset (`sdfrtp_1`, `sdfstp_1`). Mỗi scan-FF có một mux bên trong: chân SCE chọn dữ liệu từ D (chế độ chức năng) hay từ SCD (chế độ scan). Các FF được nối thành một chuỗi `scan_in` → 76 FF → `scan_out` theo thứ tự tên thanh ghi, thêm cổng `scan_en`. Trên chip thật, back-end sẽ sắp lại thứ tự chuỗi theo vị trí đặt cell.

| Hạng mục | Kết quả |
|---|---|
| Diện tích | 3759,9 → 4250,3 µm² (+13,0 %) |
| Test chuỗi (`asic/tb_scan_chain.sv`, mô phỏng mức cổng) | 336/336 đạt: dịch ra giá trị reset của từng FF, dịch dãy LFSR 140 bit xuyên chuỗi, dịch các mẫu 0000…, 1111…, 0011… |
| Control âm: nối SCD của FF vị trí 2 thẳng về `scan_in` | Test báo 101/336 lỗi, đúng như mong đợi |
| Chế độ chức năng (`scan_en = 0`) | Tương đương RTL 77/77; T1–T21 seed 1 đạt 2067 phép kiểm |

Nhóm chưa làm ATPG (sinh vector test và đo độ phủ lỗi stuck-at) vì không có công cụ mã nguồn mở phù hợp chạy trên Windows. Phần này mới chứng minh chuỗi scan hoạt động đúng.

### 6.5 Kiểm chứng netlist

**Mô phỏng mức cổng.** Toàn bộ testbench T1–T21 chạy lại trên netlist, dùng mô hình Verilog của cell Sky130 ở chế độ chức năng (clk → Q 0,1 ns, logic tổ hợp không trễ). Testbench đọc một số tín hiệu bên trong lõi, nên nhóm viết module vỏ `asic/gate_shim.sv` mang đúng tên và tham số của `i2c_master`: bên trong nó gọi netlist, lấy lại các tín hiệu đó từ net cùng tên và gắn lại 15 assertion lên netlist. Testbench không phải sửa.

| Netlist | Seed 1 | Seed 42 | Seed 2026 | SVA |
|---|---:|---:|---:|---|
| Sau tổng hợp | 2067 | 2060 | 2054 | 0 vi phạm |
| Có scan, `scan_en = 0` | 2067 | – | – | 0 vi phạm |

Số phép kiểm trùng với RTL trên Icarus (mục 4.4), và monitor thời gian bus không báo lỗi trên netlist. Lần chạy đầu đặt clk → Q 1 ns thì T21 báo một lỗi giả: testbench đọc `ack_err` đúng 1 ns sau cạnh clock, trùng thời điểm FF đổi giá trị. Giảm trễ còn 0,1 ns (gần clk → Q thật của Sky130) thì hết lỗi; netlist không đổi.

**Kiểm tra tương đương.** Mô phỏng chỉ đúng với các vector đã chạy; kiểm tra tương đương (LEC) chứng minh hai mạch giống nhau với mọi đầu vào. Nhóm dùng các lệnh `equiv_make`, `equiv_simple -seq 5`, `equiv_induct -seq 5` và `equiv_status -assert` của Yosys: ghép flip-flop theo tên rồi chứng minh bằng quy nạp.

| So sánh | Kết quả |
|---|---|
| RTL và netlist sau tổng hợp | 77/77 điểm được chứng minh (flip-flop và ngõ ra) |
| RTL và netlist có scan, buộc `scan_en = scan_in = 0` | 77/77 |
| Control âm: đổi một cổng `nand2_1` thành `nor2_1` | 10 điểm không chứng minh được, LEC báo lỗi |

Công cụ `eqy` được thử trước nhưng không dùng: nó dựng bài toán với giá trị khởi tạo flip-flop phía RTL là `x` nên không kết luận được ở bước cơ sở.

### 6.6 STA trước layout và công suất

OpenSTA đọc netlist, SDC ở mục 6.2 và thư viện của ba corner. Chưa có layout nên trễ dây dùng wire load model "Small" của thư viện, clock là lý tưởng. Setup được xét ở corner chậm nhất, hold ở corner nhanh nhất.

| Corner | Điều kiện | Setup slack | Hold slack |
|---|---|---:|---:|
| ss | 100 °C, 1,60 V | **+2,678 ns** | +0,624 ns |
| tt | 25 °C, 1,80 V | +4,858 ns | +0,272 ns |
| ff | −40 °C, 1,95 V | +5,568 ns | **+0,147 ns** |

Đường setup chậm nhất ở ss đi từ `state[3]` qua 11 cổng tổ hợp tới chân D của `state[0]`, tức logic tính trạng thái kế của FSM; đường găng trên Vivado (mục 5.2) cũng bắt đầu từ `state_reg[3]`. Dữ liệu đến lúc 6,819 ns (clk → Q 0,760 ns, cổng 6,023 ns, dây 0,036 ns), hạn chót là 10 − 0,250 − 0,254 = 9,496 ns, nên Fmax ước lượng khoảng 136,6 MHz ở corner chậm. Hai cổng chậm nhất là `nor4_1` (1,225 ns) và `nor3_1` (0,853 ns), đều là cổng cỡ nhỏ kéo 8 tải. Trễ dây gần bằng 0 vì trước layout chỉ có ước lượng; số thật phải chờ STA sau layout. Recovery và removal của `rst_n` đều đạt (+5,191 ns ở ss, +3,136 ns ở ff).

Netlist có scan được phân tích ở hai chế độ. Chế độ chức năng có setup +2,347 ns ở ss, giảm 0,33 ns vì scan-FF có thời gian setup lớn hơn. Chế độ dịch có hold xấu nhất +0,195 ns ở ff, trên đường Q → SCD giữa hai FF liền kề. Cả hai chế độ đều đạt ở ba corner.

STA cũng báo vi phạm luật thiết kế ở corner ss trên các net fanout lớn: `rst_n` kéo 76 chân reset (fanout 76 > 16, slew 1,92 ns > 1,5 ns), `scan_en` kéo 76 chân SCE, và vài net nội bộ do cổng nhỏ kéo nhiều tải. Back-end xử lý các net này bằng cây buffer, giống cách dựng cây clock. Kết quả timing ở trên đã tính với slew xấu đó mà vẫn đạt.

**Công suất.** Netlist được mô phỏng trong 2 ms đầu của testbench (reset, T1, T2, một phần T3); file VCD của toàn bộ net được đưa vào OpenSTA ở corner tt, 100 MHz:

| Thành phần | Công suất |
|---|---:|
| Nội (internal) | 316,1 µW |
| Chuyển mạch (switching) | 7,0 µW |
| Rò (leakage) | 1,6 nW |
| **Tổng** | **khoảng 323 µW** |

97,3 % thuộc phần tuần tự: clock 100 MHz đảo ở chân clock của 76 FF mỗi chu kỳ, còn logic tổ hợp gần như đứng yên vì bus I2C chỉ chạy 100 kHz. Clock gating sẽ giảm mạnh con số này. Con số chưa gồm cây clock và điện dung dây thật, và không so trực tiếp được với 0,073 W của Vivado (đó là cả chip FPGA, phần lớn là công suất tĩnh).

### 6.7 Đánh giá

Cùng một RTL đã đi tới hai đích: FPGA Artix-7 (89 LUT, 76 FF, bitstream) và thư viện cell chuẩn Sky130 (401 cell, 3759,9 µm², netlist đã kiểm chứng kèm SDC). Netlist Sky130 được kiểm cả hai nửa của câu hỏi "netlist có đúng và đủ nhanh không": đúng chức năng (chạy lại T1–T21, chứng minh tương đương với RTL) và đủ nhanh ở cả ba corner. Hai control âm (chuỗi scan đứt, netlist bị đổi một cổng) cho thấy các bước kiểm tra bắt được lỗi.

Phần chưa làm: ATPG và độ phủ lỗi stuck-at; mô phỏng có trễ (SDF); kiểm tra CDC bằng công cụ; clock gating; và toàn bộ back-end (floorplan, cây clock, đi dây, trích RC, DRC/LVS). Netlist và SDC hiện có có thể đưa vào một luồng back-end mở như OpenLane/OpenROAD.

## 7. Lõi mở rộng APB3

### 7.1 Mục tiêu và kiến trúc

Lõi B đi theo hướng một IP gắn vào SoC: phần mềm điều khiển qua bus **AMBA APB3** bằng các thanh ghi, kiểu bố trí tham khảo lõi I2C của OpenCores [5]. Khác với lõi A (một lệnh = cả giao dịch), ở lõi B **mỗi lệnh phần mềm tương ứng một byte**; phần mềm tự ghép các lệnh thành giao dịch. Lõi B viết bằng SystemVerilog, 7 tệp RTL, chia thành 4 khối: thanh ghi APB → điều khiển byte → điều khiển bit (FSM 16 trạng thái) → bộ đồng bộ và lọc nhiễu đầu vào.

Các tính năng lõi B có thêm so với lõi A:

- đạt cả Standard-mode (100 kHz) và **Fast-mode (400 kHz)**, chỉnh bằng thanh ghi prescaler;
- **phát hiện mất phân xử** khi có nhiều master (6 điều kiện A1–A6);
- ngắt, bộ lọc xung nhiễu ≤ 50 ns trên SCL/SDA.

### 7.2 Kết quả nhóm chạy lại

Nhóm chạy lại lõi B trên máy của Hoàng ngày 05/12/2026:

| Hạng mục | Kết quả |
|---|---|
| Unit test 5 module | 5/5 đạt |
| 19 test hệ thống T01–T19 trên RTL và trên netlist sau tổng hợp | 19/19 đạt ở cả hai |
| Test ngẫu nhiên T15 thêm hai seed | Đạt: 31 243 và 12 454 phép kiểm, 0 lỗi |
| Thời gian bus (Sm / Fm) | Đạt UM10204; f_SCL 98,8 kHz và 381,7 kHz |
| Vivado, OOC sau route | 261 LUT / 135 FF, WNS +3,430 ns ở 100 MHz (≈ 152 MHz) |

Lint, coverage chức năng (110/110 bin) và code coverage (line 94,3 %) được ghi theo tài liệu của lõi B, vì máy chạy lại không có Verilator.

### 7.3 So sánh hai lõi

| Tiêu chí | Lõi A (chính) | Lõi B (mở rộng) |
|---|---|---|
| Giao diện | Cổng trực tiếp, một lệnh = một giao dịch | APB3 + thanh ghi, một lệnh = một byte |
| Tốc độ | Standard-mode | Standard-mode và Fast-mode |
| Nhiều master | Không | Phát hiện mất phân xử |
| Tài nguyên (Vivado) | 89 LUT / 76 FF | 261 LUT / 135 FF |
| FPGA | Top Basys 3, bitstream, mô phỏng board | Mới có timing OOC, chưa có top board |
| Kiểm chứng nổi bật | Formal, cài lỗi, monitor thời gian; coverage, chạy trên netlist Sky130 (chương 6) | Coverage, chạy cả trên netlist |
| ASIC (Sky130 HD) | 401 cell, 3759,9 µm², netlist đã kiểm chứng | Chưa làm |

Khi kiểm tra chéo, nhóm tìm thêm vài giới hạn của lõi B và đã tái hiện bằng mô phỏng: phần cứng không chặn prescaler quá nhỏ (PRER ≤ 2 làm mọi START báo mất phân xử); tắt EN ngay sau cạnh xuống SCL có thể tạo xung SCL thấp chỉ 30 ns; và ở hệ nhiều master, tắt rồi bật EN khi bus đang bận có thể làm lõi phát START đè lên giao dịch khác. Biên tHIGH ở Standard-mode cũng chỉ khoảng 0,1 µs. Các giới hạn này đã được ghi vào tài liệu lõi B.

## 8. Kết luận

### 8.1 Kết quả đạt được

Nhóm đã thiết kế lõi IP I2C Master bằng Verilog, hỗ trợ START/STOP, repeated START, đọc/ghi 1–255 byte, địa chỉ 7 bit, xử lý ACK/NACK và clock stretching. Lõi được kiểm chứng bằng:

- 21 nhóm test với 3 seed, tất cả đạt (khoảng 2 060 phép kiểm mỗi seed);
- 11 thông số thời gian Standard-mode đo trên dây, tất cả đạt;
- 15 assertion, 0 vi phạm, và được chứng minh hình thức ở QDIV nhỏ;
- thử cài lỗi, trong đó một lỗi lọt testbench cũ đã dẫn tới việc bổ sung T21;
- mô phỏng mức board bằng Icarus và Vivado XSim, gồm cả top chế độ thanh ghi ghi/đọc 8 byte.

Trên FPGA, lõi chỉ dùng 89 LUT / 76 FF; top Basys 3 đạt timing 100 MHz sau place & route (WNS +5,262 ns) và tạo được bitstream. Lõi B của Trần Đình Khâm bổ sung hướng APB3, Fast-mode và phát hiện mất phân xử.

Trên thư viện cell chuẩn Sky130 (chương 6), lõi tổng hợp ra 401 cell, 3759,9 µm²; netlist chạy lại T1–T21 đạt cùng số phép kiểm như RTL, được chứng minh tương đương với RTL (77/77) và đạt setup, hold ở ba corner (Fmax khoảng 137 MHz ở corner chậm). Code coverage của bộ test là 99,6 %.

### 8.2 Giới hạn

- Chưa đo trên board thật; chưa chạy mô phỏng timing sau route (SDF).
- Không có timeout và cơ chế khôi phục bus: slave giữ SCL mãi thì lõi chờ mãi.
- Lõi A không đạt Fast-mode, không hỗ trợ nhiều master, địa chỉ 10 bit hay giao tiếp bus hệ thống (APB/AXI).
- Formal chỉ ở QDIV 1 và 2, chỉ thuộc tính an toàn. Mô phỏng chỉ chạy các tham số QDIV 250/2/1.
- Thời gian bus được đo với dây lý tưởng, chưa tính thời gian sườn lên và điện dung.
- Top một byte đã có bitstream; top chế độ thanh ghi mới qua mô phỏng và ước lượng Yosys, chưa build Vivado.
- Luồng ASIC mới dừng ở netlist: chưa có ATPG, mô phỏng SDF và back-end; STA mới là trước layout, mục tiêu công suất chưa có ngưỡng.

### 8.3 Hướng phát triển

- Nạp bitstream và đo bằng logic analyzer khi có board; chạy mô phỏng SDF sau route.
- Thêm timeout cho SCL và chuỗi khôi phục bus (9 xung clock).
- Cho tỉ lệ SCL thấp/cao lệch (ví dụ 60/40) để đạt Fast-mode, rồi gắn thêm giao tiếp APB như lõi B.
- Build Vivado cho top chế độ thanh ghi, rồi demo đọc/ghi EEPROM nhiều byte trên board.
- Đưa netlist và SDC Sky130 qua luồng back-end mở (OpenLane/OpenROAD); thêm ATPG và clock gating.

## 9. Phụ lục

### Phụ lục A. Vị trí mã nguồn và minh chứng

Các tiền tố như `X016`, `X009`, `C003` trong tên tệp là mã của từng lượt công việc trong quá trình làm đồ án; bảng giải thích từng mã nằm trong `README.md`.

| Nội dung | Đường dẫn trong gói nộp |
|---|---|
| RTL lõi A | `rtl/i2c_master.v`; assertion `rtl/i2c_master_sva.sv` |
| Testbench lõi, board | `tb/tb_i2c_master.sv`, `tb/i2c_slave_model.sv`, `tb/tb_basys3_top.sv`, `tb/tb_basys3_top_reg.sv` |
| Top FPGA, ràng buộc | `fpga/basys3_top.v`, `fpga/basys3_top_reg.v`, `fpga/debounce.v`, `fpga/basys3.xdc`, `fpga/basys3_reg.xdc`, `fpga/build.tcl` |
| Formal | `formal/i2c_formal.ys` |
| Đặc tả, tài liệu chi tiết | `doc/spec.md`, `doc/sva.md`, `doc/hinh_dang_song_va_anh_xa_test.md` |
| Log hồi quy cuối (3 seed, board, probe, formal) | `evidence/X016-final-20261205-150222-*` |
| Log mô phỏng board Vivado XSim | `evidence/X016-xsim-20261205_150223-*` |
| Log cài lỗi RTL (trước / sau T21) | `evidence/C003-mutants-20261205-150321-*` |
| Report Vivado, bitstream | `evidence/X009-*` (utilization, timing, DRC, power, `X009-basys3_top.bit`) |
| Chỉ mục minh chứng (ý nghĩa từng tệp, log nào cố ý FAIL) | `evidence/README.md` |
| Lõi B và minh chứng chạy lại | `loi_B/`, `loi_B/kiem_tra/` |
| Luồng ASIC front-end (chương 6) | Script `asic/`; netlist, log, report `asic/out/`; kết quả tổng `asic/out/summary.json`; mô tả chi tiết `doc/ke_hoach_bo_sung_front_end.md` |

### Phụ lục B. Lệnh chạy lại

Chạy tại thư mục gốc gói:

```powershell
py -I sim/verify_x016.py                     # hồi quy đầy đủ: 3 seed, board, probe, cài lỗi, formal (10–15 phút tuỳ máy)
py -I sim/run_board_xsim.py --task-id X016   # mô phỏng board bằng Vivado XSim
.\sim\run_sim.bat ip                         # chạy nhanh testbench lõi, seed mặc định
.\sim\run_sim.bat reg                        # chạy testbench top chế độ thanh ghi
yowasp-yosys -s formal/i2c_formal.ys         # chứng minh hình thức
vivado -mode batch -source fpga/build.tcl -tclargs reg   # build top chế độ thanh ghi
py doc/ve_hinh_bao_cao.py                    # vẽ lại hình của báo cáo
py doc/xuat_latex.py                         # xuất PDF báo cáo bằng XeLaTeX
py -I asic/run_frontend.py                    # luồng ASIC front-end Sky130 (7–9 phút)
```

Lượt chạy đạt khi log có `ALL TESTS PASSED` / `BOARD TEST PASSED` / `BOARD REG TEST PASSED` / `BOARD_XSIM_PASSED`, SVA 0 vi phạm, không có dòng ERROR/FAILED/TIMEOUT. Log của các lượt cài lỗi có chữ ERROR/FAILED là kết quả chủ ý. Luồng ASIC đạt khi `asic/out/summary.json` có `"verdict": "ASIC_FRONTEND_PASSED"`.

### Phụ lục C. Danh sách test T1–T21

Tất cả đạt ở cả 3 seed.

| Test | Nội dung |
|---|---|
| T1 | Ghi 0xA5 vào slave 0x50; kiểm bộ nhớ, slave khác giữ nguyên |
| T2 | Đọc lại 0xA5; kiểm dữ liệu, số byte và NACK cuối phía slave |
| T3 | 20 lần ghi/đọc giá trị ngẫu nhiên và hai giá trị biên 00/FF |
| T4 | Địa chỉ 0x23 không tồn tại: báo NACK, không ghi nhầm, giao dịch sau bình thường |
| T5 | Đọc/ghi với slave giữ SCL 20 µs; dữ liệu đúng, ghi một byte mất 230,4 µs thay vì 200,4 µs |
| T6 | Phát `start` khi đang bận: lệnh thứ hai bị bỏ qua |
| T7 | Reset giữa giao dịch: bus được thả, giao dịch sau đúng |
| T8 | Ghi 8 byte vào EEPROM 0x54 từ thanh ghi 0x10 |
| T9 | Đọc lại 8 byte có repeated START, NACK byte cuối |
| T10 | Đọc một byte tại thanh ghi 0x13 |
| T11 | Đọc tuần tự 4 byte từ vị trí con trỏ hiện tại (0x14) |
| T12 | Ghi 5 byte vào 0x3C, slave NACK byte thứ 3: dừng đúng chỗ, bus rảnh |
| T13 | 5 lần ghi/đọc 1–16 byte, thanh ghi ngẫu nhiên |
| T14 | Đọc 4 byte từ địa chỉ không tồn tại: NACK, không có byte hợp lệ |
| T15 | `nbytes = 0` được hiểu là 1 byte |
| T16 | Ghi/đọc 255 byte, mẫu i XOR 0x5A; kiểm toàn bộ dữ liệu và bộ đếm |
| T17 | Ma trận 34 ô: 2 chế độ (trực tiếp, qua thanh ghi) × 4 mẫu 00/FF/55/AA × độ dài 0/1/2/8 = 32 ô, thêm 2 ô dài 254 và 255 byte qua thanh ghi |
| T18 | Slave 0x55 NACK byte thanh ghi: dừng trước dữ liệu, `ack_err = 1` |
| T19 | Slave 0x56 NACK ADDR+R sau Sr: không có `rdata_valid`, `ack_err` giữ khi rảnh |
| T20 | SCL bị giữ thấp trước START: không `done` sớm; thả SCL thì giao dịch thành công |
| T21 | Ghi 3 byte vào 0x3C, slave NACK byte cuối: `ack_err = 1` tại `done`, đúng 3 byte trên dây, giao dịch sau xoá `ack_err` |

### Tài liệu tham khảo

1. NXP Semiconductors, *UM10204: I2C-bus specification and user manual*, Rev. 7.0, 2021.
2. Digilent, *Basys 3 FPGA Board Reference Manual*.
3. AMD Xilinx, *Vivado Design Suite User Guide: Synthesis (UG901)*.
4. AMD Xilinx, *Vivado Design Suite User Guide: Design Analysis and Closure Techniques (UG906)*.
5. R. Herveille, *I2C-Master Core Specification*, OpenCores.
6. C. Wolf và cộng sự, *Yosys Open SYnthesis Suite*, https://yosyshq.net/yosys/.
7. SkyWater Technology và Google, *SKY130 Process Design Kit*, https://skywater-pdk.readthedocs.io/.
8. Parallax Software, *OpenSTA: Static Timing Analyzer*, https://github.com/parallaxsw/OpenSTA.
9. W. Snyder và cộng sự, *Verilator*, https://verilator.org/.
