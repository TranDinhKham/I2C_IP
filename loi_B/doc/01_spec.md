# 01 — Đặc tả lõi IP I2C Master (giao tiếp APB)

| Mục | Nội dung |
|---|---|
| Đề tài | Thiết kế và kiểm chứng lõi IP I2C Master trên FPGA sử dụng Verilog/SystemVerilog |
| Phạm vi | Front-end: đặc tả, kiến trúc, RTL, kiểm chứng mô phỏng (RTL + post-synthesis), lint, tổng hợp logic |
| Phiên bản tài liệu | 1.2 (xem mục 16 "Thay đổi") |
| Tài liệu chuẩn | NXP UM10204 — I2C-bus specification and user manual, Rev. 7.0 (01/10/2021) |
| Tài liệu tham khảo kiến trúc | AMBA 3 APB Protocol Specification (ARM IHI 0024B) |

---

## 1. Giới thiệu và phạm vi

### 1.1 Mục tiêu
Lõi IP `i2c_master` là một bộ điều khiển I2C **master**, được CPU điều khiển qua bus **AMBA APB3**.
Lõi làm việc theo **từng byte**: phần mềm nạp byte cần gửi vào thanh ghi TXR, ghi lệnh vào thanh ghi CMD
(START / STOP / đọc / ghi / ACK), rồi chờ cờ TIP về 0 hoặc chờ ngắt. Lõi tự tạo dạng sóng SCL/SDA đúng
định thời UM10204 cho Standard-mode (100 kHz) và Fast-mode (400 kHz) — khẳng định trên bus lý tưởng của mô phỏng
(không có rise/fall time); xem lưu ý trong mục 8.5 về board thực.

### 1.2 Phạm vi công việc
- **Có làm:** đặc tả, kiến trúc, RTL SystemVerilog tổng hợp được, testbench, kiểm chứng chức năng bằng mô phỏng
  RTL và mô phỏng netlist sau tổng hợp, lint, tổng hợp logic để lấy báo cáo tài nguyên.
- **Không làm:** place & route, gán chân, tạo bitstream, chạy trên board thật.
- **Cấu hình được tổng hợp và mô phỏng netlist** là bộ tham số mặc định (`CLK_FREQ_HZ = 100 MHz`, `PRER_RST = 199`,
  `FILTER_LEN = 7`). Các cấu hình khác (ví dụ 50 MHz ở mục 8.1) chỉ kiểm chứng ở mức RTL.
- **Mô phỏng netlist** là mô phỏng chức năng zero-delay (không SDF). Các kiểm tra PASS/FAIL chạy trên netlist chỉ
  dùng chân top-level (APB, `irq`, `scl_oe/sda_oe`, `scl_i/sda_i`) và giá trị đọc qua APB. SVA/coverage tham chiếu
  tín hiệu nội (owner, trạng thái FSM) chỉ dành cho RTL và được bọc trong `` `ifndef GATE_SIM ``.

### 1.3 Thuật ngữ và ký hiệu

| Ký hiệu | Ý nghĩa |
|---|---|
| `f_clk`, `T_clk` | Tần số và chu kỳ của PCLK (mặc định 100 MHz, 10 ns) |
| `PRER` | Giá trị 16 bit của prescaler = `{PRER_HI, PRER_LO}` |
| `u` | **Đơn vị định thời** của bus: `u = (PRER + 1) · T_clk` |
| `L` | Độ trễ đường vào tính bằng chu kỳ PCLK: từ khi SCL trên bus lên 1 tới khi FSM bắt đầu đếm pha cao. `L = FILTER_LEN + 3` (2 FF đồng bộ + FILTER_LEN chu kỳ lọc + 1 chu kỳ phản ứng của FSM) = **10** ở cấu hình mặc định |
| `c` | Chi phí chuyển lệnh giữa `byte_ctrl` và `bit_ctrl` trong cùng một lệnh CMD: **2** chu kỳ PCLK (chốt trong `02_architecture.md`) |
| owner | Cờ nội bộ: lõi đang **sở hữu bus**. Đặt khi lõi tạo xong START. Xóa khi: STOP của chính lõi được thấy trên bus, mất phân xử, `CTRL.EN = 0` (bất kể TIP), reset. |
| Sm / Fm | Standard-mode (≤ 100 kHz) / Fast-mode (≤ 400 kHz) theo UM10204 |
| "kéo xuống" | Chân `*_oe = 1`: lõi kéo đường dây về 0 (open-drain) |
| "thả" | Chân `*_oe = 0`: lõi không lái, đường dây lên 1 nhờ điện trở kéo lên (trừ khi thiết bị khác kéo xuống) |

---

## 2. Danh sách tính năng

Mỗi tính năng có mã `Fxx` để truy vết sang kế hoạch kiểm chứng (`03_verification_plan.md`).

| Mã | Tính năng | Mục chi tiết |
|---|---|---|
| F01 | Chế độ I2C master, ưu tiên hệ một master (single-master) | 1, 11 |
| F02 | Địa chỉ slave 7 bit (phần mềm tạo byte địa chỉ `{addr7, R/W}` trong TXR) | 7, 13 |
| F03 | Tốc độ Sm 100 kHz và Fm 400 kHz, cấu hình bằng prescaler 16 bit | 8 |
| F04 | Tạo điều kiện START | 7, 8 |
| F05 | Tạo điều kiện STOP | 7, 8 |
| F06 | Tạo điều kiện repeated START | 7, 8 |
| F07 | Ghi một hoặc nhiều byte (mỗi lệnh WR = 1 byte, độ dài giao dịch không giới hạn) | 7 |
| F08 | Đọc một hoặc nhiều byte, master gửi ACK hoặc NACK sau mỗi byte theo bit CMD.ACK | 7 |
| F09 | Phát hiện NACK từ slave (STATUS.RxACK) | 7.4 |
| F10 | Clock stretching: chờ khi slave giữ SCL ở mức thấp | 8.4 |
| F11 | Phát hiện mất phân xử (arbitration lost), đặt cờ AL và dừng truyền an toàn | 11 |
| F12 | Ngắt `irq` khi hoàn thành một lệnh (byte) hoặc khi mất phân xử | 7.5 |
| F13 | Đồng bộ SCL/SDA đầu vào qua 2 flip-flop và lọc glitch | 9 |
| F14 | Phát hiện START/STOP trên bus, cờ BUSY | 10 |
| F15 | Giao tiếp APB3 8 bit, không chờ (PREADY = 1), không lỗi (PSLVERR = 0) | 5, 6 |
| F16 | Một miền clock duy nhất (PCLK), reset bất đồng bộ tích cực thấp | 3, 12 |
| F17 | Kiểm tra tổ hợp lệnh: lệnh không hợp lệ bị bỏ qua | 7.1, 7.2 |
| F18 | Tắt lõi / hủy giao dịch bằng `CTRL.EN = 0` | 7.6 |

---

## 3. Tham số (parameter) của IP

| Tham số | Kiểu | Mặc định | Ý nghĩa |
|---|---|---|---|
| `CLK_FREQ_HZ` | int | `100_000_000` | Tần số PCLK (Hz). Dùng để tính giá trị mặc định của các tham số khác. |
| `PRER_RST` | `logic [15:0]` | `(CLK_FREQ_HZ + 499_999) / 500_000 − 1` = ⌈f_clk / 500 kHz⌉ − 1 = **199 (0x00C7)** | Giá trị reset của prescaler, ứng với 100 kHz (làm tròn lên để f_SCL danh định không vượt 100 kHz). |
| `FILTER_LEN` | int | `(CLK_FREQ_HZ + 19_999_999) / 20_000_000 + 2` = ⌈50 ns · f_clk⌉ + 2 = **7** (100 MHz), 5 (50 MHz) | Số mẫu liên tiếp bằng nhau cần có trước khi đầu ra bộ lọc glitch đổi giá trị (mục 9). Chỉ dùng số học nguyên. |

- Phạm vi hợp lệ của `FILTER_LEN` là 2 … 16, **được kiểm tra lúc elaboration** (`$error` trong khối generate; đã
  thử trên Icarus và Verilator). Với công thức mặc định, điều này tương ứng `f_clk ≤ 280 MHz`.

Quy ước thiết kế bắt buộc:
- Toàn bộ IP chạy trên **một miền clock duy nhất là PCLK**. **Tuyệt đối không dùng SCL (hoặc bất kỳ tín hiệu nào suy ra từ bus I2C) làm clock.**
- Reset: **bất đồng bộ, tích cực thấp (`PRESETn`)**, áp dụng thống nhất cho mọi flip-flop trong IP.
- Không dùng chân `inout` bên trong IP; tri-state chỉ nằm trong wrapper (`i2c_master_pad_wrapper.sv`) hoặc testbench.

---

## 4. Mô tả chân

### 4.1 Lõi `i2c_master_top`

| Chân | Hướng | Độ rộng | Mô tả |
|---|---|---|---|
| `PCLK` | in | 1 | Clock hệ thống (miền clock duy nhất) |
| `PRESETn` | in | 1 | Reset bất đồng bộ, tích cực thấp. Giả định cạnh nhả reset đã được đồng bộ với PCLK ở cấp hệ thống. |
| `PSEL` | in | 1 | APB select |
| `PENABLE` | in | 1 | APB enable (pha access) |
| `PWRITE` | in | 1 | 1 = ghi, 0 = đọc |
| `PADDR` | in | 5 | Địa chỉ byte; chỉ giải mã `PADDR[4:2]`, `PADDR[1:0]` bị bỏ qua |
| `PWDATA` | in | 8 | Dữ liệu ghi |
| `PRDATA` | out | 8 | Dữ liệu đọc |
| `PREADY` | out | 1 | Luôn = 1 (không có wait state) |
| `PSLVERR` | out | 1 | Luôn = 0 |
| `irq` | out | 1 | Ngắt mức cao: `irq = STATUS.IF & CTRL.IEN` |
| `scl_i` | in | 1 | Giá trị SCL đọc về từ bus (bất đồng bộ với PCLK) |
| `sda_i` | in | 1 | Giá trị SDA đọc về từ bus (bất đồng bộ với PCLK) |
| `scl_oe` | out | 1 | 1 = kéo SCL xuống 0; 0 = thả SCL |
| `sda_oe` | out | 1 | 1 = kéo SDA xuống 0; 0 = thả SDA |

- Trong lúc reset và sau reset: `scl_oe = 0`, `sda_oe = 0`, `irq = 0`.
- `PRDATA = 0` khi `PSEL = 0` hoặc `PWRITE = 1`; khi đọc (kể cả trong lúc reset), `PRDATA` trả về giá trị hiện tại của thanh ghi (giá trị reset ở mục 6.1).
- `scl_oe`, `sda_oe` là đầu ra trực tiếp của flip-flop (không có glitch tổ hợp).

### 4.2 Wrapper minh họa `i2c_master_pad_wrapper`
Có cùng các chân APB và `irq` như trên, nhưng thay 4 chân `scl_i/scl_oe/sda_i/sda_oe` bằng 2 chân hai chiều:
```systemverilog
inout wire scl, sda;
assign scl   = scl_oe ? 1'b0 : 1'bz;
assign sda   = sda_oe ? 1'b0 : 1'bz;
assign scl_i = scl;
assign sda_i = sda;
```
Điện trở kéo lên nằm ngoài IP (trên board, hoặc `pullup()` trong testbench).

---

## 5. Giao tiếp APB3

- Giao thức AMBA APB3, độ rộng dữ liệu 8 bit. Mỗi truyền gồm pha setup (`PSEL=1, PENABLE=0`) và pha access (`PSEL=1, PENABLE=1`).
- `PREADY` luôn = 1, nên mỗi truyền kết thúc ngay ở chu kỳ access đầu tiên. `PSLVERR` luôn = 0, kể cả với địa chỉ không ánh xạ.
- **Ghi:** thanh ghi được cập nhật tại cạnh lên PCLK kết thúc chu kỳ access (`PSEL & PENABLE & PWRITE`).
- **Đọc:** `PRDATA` là hàm tổ hợp của `PADDR` khi `PSEL=1 & PWRITE=0`, và bằng 0 trong mọi trường hợp khác. Đọc **không có tác dụng phụ** (không thanh ghi nào bị xóa khi đọc).
- Giải mã địa chỉ dùng `PADDR[4:2]`. Địa chỉ không ánh xạ (0x14, 0x18, 0x1C): đọc ra 0x00, ghi bị bỏ qua.
- Nếu tích hợp vào bus APB 32 bit, các bit dữ liệu [31:8] do hệ thống nối 0 khi đọc và bỏ qua khi ghi.

---

## 6. Bản đồ thanh ghi

### 6.1 Tổng quan

| Offset | Tên | R/W | Reset | Mô tả ngắn |
|---|---|---|---|---|
| 0x00 | PRER_LO | RW | `PRER_RST[7:0]` = 0xC7 | Prescaler byte thấp |
| 0x04 | PRER_HI | RW | `PRER_RST[15:8]` = 0x00 | Prescaler byte cao |
| 0x08 | CTRL | RW | 0x00 | Bật lõi, bật ngắt |
| 0x0C | TXR | W | 0x00 | Byte cần gửi (địa chỉ + R/W hoặc dữ liệu) |
| 0x0C | RXR | R | 0x00 | Byte vừa nhận |
| 0x10 | CMD | W | 0x00 | Lệnh (các bit tự xóa) |
| 0x10 | STATUS | R | 0x00 | Trạng thái |
| 0x14–0x1C | — | — | — | Không ánh xạ: đọc 0, ghi bỏ qua |

Quy ước chung: bit dự trữ (reserved) luôn đọc ra 0 và bỏ qua khi ghi.

### 6.2 PRER_LO / PRER_HI — Prescaler (0x00 / 0x04, RW)

| Bit | Tên | Mô tả |
|---|---|---|
| 7:0 | PRER[7:0] / PRER[15:8] | Giá trị prescaler 16 bit |

- Công thức: **`PRER = ⌈f_clk / (5 · f_SCL)⌉ − 1`** (xem mục 8). Làm tròn lên để f_SCL danh định không vượt mục tiêu.
- Ví dụ với `f_clk = 100 MHz`: 100 kHz → PRER = 199 (0x00C7); 400 kHz → PRER = 49 (0x0031).
- **Chỉ ghi được khi `CTRL.EN = 0`.** Khi `EN = 1`, ghi vào PRER_LO/PRER_HI bị bỏ qua (đọc lại vẫn ra giá trị cũ). Lý do: tránh thay đổi định thời giữa chừng một giao dịch.
- Giới hạn chức năng: `PRER ≥ FILTER_LEN + 2` (= 9 ở cấu hình mặc định). Với giá trị nhỏ hơn, lõi không đảm bảo hoạt động đúng (không kiểm chứng).
- Tuân thủ định thời UM10204 chỉ được khẳng định khi `u ≤ 3,45 µs` ở Sm (f_SCL danh định ≈ 58–100 kHz tại 100 MHz) và
  `u ≤ 0,9 µs` ở Fm (≈ 222–400 kHz), trên bus mô phỏng lý tưởng (trên board phải trừ thêm tr). Dải ≈ 100–222 kHz không tuân thủ
  (tVD;DAT > 0,9 µs). Cấu hình được kiểm chứng: **PRER = 199 và PRER = 49**.

### 6.3 CTRL — Điều khiển (0x08, RW)

| Bit | Tên | Reset | Mô tả |
|---|---|---|---|
| 7 | EN | 0 | 1 = bật lõi. 0 = tắt: lõi không nhận lệnh, thả SCL/SDA, owner = 0. Xóa EN khi TIP = 1 hoặc owner = 1 (kể cả khi TIP = 0 và lõi đang giữ bus giữa hai lệnh) sẽ hủy giao dịch (mục 7.6). |
| 6 | IEN | 0 | 1 = cho phép ngắt `irq` |
| 5:0 | — | 0 | Dự trữ |

### 6.4 TXR — Byte truyền (0x0C, W)

| Bit | Tên | Mô tả |
|---|---|---|
| 7:0 | TXD | Byte cần gửi. Khi gửi địa chỉ: `TXD[7:1]` = địa chỉ 7 bit, `TXD[0]` = R/W (1 = đọc, 0 = ghi). |

- TXR có thể ghi bất cứ lúc nào. Byte được **chốt tại cạnh lệnh WR được chấp nhận**, nên ghi TXR khi `TIP = 1` không ảnh hưởng tới byte đang truyền.
- Đọc tại 0x0C trả về RXR, không trả về TXR.

### 6.5 RXR — Byte nhận (0x0C, R)

| Bit | Tên | Mô tả |
|---|---|---|
| 7:0 | RXD | Byte nhận được ở lệnh RD gần nhất kết thúc bình thường (bit đầu tiên trên bus là MSB = `RXD[7]`) |

- Được cập nhật khi lệnh RD **kết thúc bình thường** (cùng chu kỳ TIP về 0 và IF được đặt). Giữ nguyên khi lệnh kết thúc do AL hoặc bị hủy bằng EN = 0.

### 6.6 CMD — Lệnh (0x10, W)

| Bit | Tên | Mô tả |
|---|---|---|
| 7 | STA | Tạo START (hoặc repeated START nếu lõi đang sở hữu bus); luôn đi kèm WR |
| 6 | STO | Tạo STOP sau khi xong phần dữ liệu của lệnh |
| 5 | RD | Đọc 1 byte từ slave |
| 4 | WR | Ghi 1 byte (TXR) tới slave |
| 3 | ACK | Bit master gửi sau khi đọc: 0 = ACK, 1 = NACK. Chỉ có nghĩa khi RD = 1. |
| 2:1 | — | Dự trữ |
| 0 | IACK | 1 = xóa cờ ngắt STATUS.IF |

- Các bit của CMD **tự xóa**, không đọc lại được (đọc 0x10 trả về STATUS).
- IACK được xử lý độc lập với phần lệnh: một lần ghi CMD có thể vừa xóa IF vừa khởi động lệnh mới.
- Quy tắc chấp nhận lệnh và các tổ hợp hợp lệ: xem mục 7.

### 6.7 STATUS — Trạng thái (0x10, R)

| Bit | Tên | Reset | Mô tả |
|---|---|---|---|
| 7 | RxACK | 0 | ACK nhận được từ slave ở **lệnh WR** gần nhất kết thúc bình thường: 0 = ACK, 1 = NACK. Lệnh RD không thay đổi bit này. |
| 6 | BUSY | 0 | 1 = bus bận: đặt khi phát hiện START trên bus; xóa khi phát hiện STOP trên bus hoặc khi EN chuyển 1→0 (mục 7.6). Không phân biệt START/STOP do lõi này hay master khác tạo. Hoạt động cả khi `EN = 0`. |
| 5 | AL | 0 | 1 = mất phân xử (mục 11). Giữ nguyên cho tới khi một lệnh mới được chấp nhận. |
| 4:2 | — | 0 | Dự trữ |
| 1 | TIP | 0 | 1 = đang thực hiện lệnh. Lên 1 ở cạnh chấp nhận lệnh, giữ 1 liên tục cho tới khi lệnh kết thúc (kể cả phần START/STOP của lệnh). Ngoại lệ: lệnh kết thúc bằng A4 ngay tại cạnh chấp nhận thì TIP không lên 1. |
| 0 | IF | 0 | Cờ ngắt. Đặt khi một lệnh kết thúc (bình thường hoặc do mất phân xử). Xóa bằng CMD.IACK. |

---

## 7. Hoạt động theo lệnh

### 7.1 Điều kiện chấp nhận lệnh
Một lần ghi CMD có ít nhất một trong các bit STA/STO/RD/WR bằng 1 là một **yêu cầu lệnh**. Yêu cầu được
**chấp nhận** khi và chỉ khi đồng thời:
1. `CTRL.EN = 1`;
2. `STATUS.TIP = 0` (không có lệnh nào đang chạy);
3. tổ hợp bit là **hợp lệ** theo bảng 7.2.

Các điều kiện chấp nhận (và A4) dùng giá trị thanh ghi EN, TIP, owner, BUSY **trong chu kỳ access APB** (trước cạnh ghi).
Vì vậy CMD ghi khi TIP còn = 1 trong chu kỳ access — kể cả chu kỳ ngay trước cạnh lệnh trước hoàn thành — bị bỏ qua.

Yêu cầu không được chấp nhận thì **bị bỏ qua hoàn toàn**: không có hoạt động trên bus, TIP không lên 1,
IF không được đặt, các cờ trạng thái khác giữ nguyên. Bit IACK trong cùng lần ghi vẫn có tác dụng.

### 7.2 Tổ hợp lệnh

| STA | STO | RD | WR | Điều kiện owner | Hợp lệ | Hành vi |
|:-:|:-:|:-:|:-:|---|:-:|---|
| 1 | 0 | 0 | 1 | bất kỳ | ✓ | START (hoặc repeated START nếu owner = 1) → ghi TXR → nhận ACK |
| 1 | 1 | 0 | 1 | bất kỳ | ✓ | START → ghi TXR → nhận ACK → STOP |
| 0 | 0 | 0 | 1 | owner = 1 | ✓ | ghi TXR → nhận ACK |
| 0 | 1 | 0 | 1 | owner = 1 | ✓ | ghi TXR → nhận ACK → STOP |
| 0 | 0 | 1 | 0 | owner = 1 | ✓ | đọc 1 byte → gửi ACK/NACK theo CMD.ACK |
| 0 | 1 | 1 | 0 | owner = 1 | ✓ | đọc 1 byte → gửi ACK/NACK → STOP |
| 0 | 1 | 0 | 0 | owner = 1 | ✓ | chỉ tạo STOP |
| 1 | 0 | 0 | 0 | — | ✗ | START không kèm byte địa chỉ: sau START/Sr master phải gửi địa chỉ ngay |
| 1 | 1 | 0 | 0 | — | ✗ | "void message" (START ngay sau đó là STOP) — UM10204 3.1.10 coi là định dạng không hợp lệ |
| x | x | 1 | 1 | — | ✗ | Vừa đọc vừa ghi |
| 1 | x | 1 | 0 | — | ✗ | START rồi đọc: sau START master bắt buộc phải gửi byte địa chỉ |
| 0 | x | x | x | owner = 0 | ✗ | Lệnh không có STA khi lõi chưa sở hữu bus |

Ghi chú:
- Vì mọi lệnh hợp lệ có STA đều có WR, sau mỗi START/Sr luôn có một byte địa chỉ trong **cùng lệnh**. Do đó void message
  (S–P), S–Sr và đọc ngay sau START không thể xảy ra, kể cả khi ghép nhiều lệnh liên tiếp.
- Assertion của đề bài "không đồng thời START và STOP trong cùng một lệnh hợp lệ" được hiểu là: (a) không lệnh nào được
  chấp nhận có STA = STO = 1 với RD = WR = 0; (b) ở mức bus, giữa mỗi START/Sr do lõi tạo và STOP/Sr kế tiếp của lõi có ít
  nhất một byte đủ 9 xung SCL. Lệnh STA|STO|WR là hợp lệ và không vi phạm assertion này.
- Lệnh có STA khi `owner = 0` nhưng `BUSY = 1` (bus đang do master khác dùng) kết thúc ngay bằng mất phân xử (mục 11, A4).
- Nếu lệnh không có STO, khi kết thúc lệnh lõi **giữ SCL ở mức thấp** (giữ bus) và chờ lệnh tiếp theo. Đây là hành vi hợp lệ của master theo UM10204.
- Lõi **không tự tạo STOP** khi slave NACK; phần mềm quyết định (thường là ra lệnh STO).
- Master-receiver phải gửi NACK (CMD.ACK = 1) cho byte cuối trước STOP hoặc trước repeated START (UM10204 3.1.10). Lõi không chặn
  vi phạm. Hệ quả: sau một byte được ACK, slave lái MSB của byte kế tiếp ngay sau cạnh xuống SCL; nếu bit đó = 0 thì STOP kết thúc
  bằng AL (A3), repeated START kết thúc bằng AL (A2); nếu bit đó = 1 thì khung đi qua. Trách nhiệm thuộc về phần mềm.

### 7.3 Trình tự thực thi một lệnh
Khi lệnh được chấp nhận:
1. TIP = 1, AL = 0. Nếu có WR thì chốt TXR vào thanh ghi dịch.
2. Nếu STA: tạo START hoặc repeated START (định thời ở mục 8). Sau khi tạo xong, `owner = 1`.
3. Nếu WR: gửi 8 bit dữ liệu (MSB trước), thả SDA ở bit thứ 9 và lấy mẫu ACK của slave vào **thanh ghi nội**.
   Nếu RD: thả SDA trong 8 bit, lấy mẫu từng bit (MSB trước) vào thanh ghi nội; ở bit thứ 9 lái SDA theo CMD.ACK.
4. Nếu STO: tạo STOP. `owner = 0` khi bộ phát hiện thấy STOP của chính lõi trên bus.
5. Khi lệnh kết thúc bình thường (không AL): TIP = 0, IF = 1; trong cùng chu kỳ, RxACK (lệnh WR) và RXR (lệnh RD) được cập nhật từ giá trị nội.

Bất kỳ lúc nào trong các bước 2–4, nếu phát hiện mất phân xử thì lệnh dừng ngay theo mục 11.

### 7.4 Cập nhật các cờ trạng thái

| Cờ | Đặt (set) | Xóa (clear) |
|---|---|---|
| TIP | Cạnh chấp nhận lệnh (trừ A4 tại chấp nhận) | Khi lệnh kết thúc (bình thường hoặc do AL), khi EN = 0, khi reset |
| IF | Khi lệnh kết thúc (bình thường hoặc do AL) | Ghi CMD với IACK = 1; reset |
| RxACK | Khi lệnh WR kết thúc bình thường: = giá trị SDA lấy mẫu ở bit thứ 9 | Bị ghi đè ở lệnh WR tiếp theo; reset |
| AL | Khi phát hiện mất phân xử | Khi một lệnh mới được chấp nhận; reset |
| BUSY | Phát hiện START trên bus | Phát hiện STOP trên bus; EN chuyển 1→0; reset |

Quy tắc ưu tiên:
- Với **AL** cũng như **IF**: nếu đặt và xóa xảy ra cùng cạnh thì **đặt thắng** (không mất sự kiện).
- Nếu cạnh ghi xóa EN trùng với cạnh lệnh hoàn thành (bình thường hoặc AL), lệnh được coi là đã hoàn thành: IF = 1, AL/RxACK/RXR
  cập nhật như bình thường; sau đó các hiệu ứng EN = 0 ở mục 7.6 vẫn áp dụng. Sự kiện hoàn thành chưa được tạo trước chu kỳ EN = 0
  thì bị hủy theo 7.6.

### 7.5 Ngắt
- `irq = STATUS.IF & CTRL.IEN`, mức cao, giữ mức cho tới khi IF bị xóa hoặc IEN bị xóa.
- IF được đặt bất kể IEN (phần mềm có thể hỏi vòng IF hoặc TIP).
- Nguồn ngắt: (a) hoàn thành một lệnh, bao gồm cả lệnh chỉ STOP; (b) mất phân xử.
  Slave NACK **không** phải nguồn ngắt riêng: lệnh WR vẫn kết thúc và đặt IF, phần mềm đọc RxACK để biết.

### 7.6 Tắt lõi và hủy giao dịch (EN = 0)
- Khi `EN = 0`: lõi không nhận lệnh (IACK vẫn hoạt động), `owner = 0`, A5/A6 không được đánh giá. Bộ đồng bộ/lọc và bộ phát hiện START/STOP (BUSY) vẫn hoạt động.
- Xóa EN (cạnh ghi làm EN 1→0) khi TIP = 1 hoặc owner = 1 sẽ **hủy ngay**: các FSM về IDLE, TIP = 0, owner = 0, **không đặt IF**; AL, RxACK, RXR giữ nguyên.
- **Thứ tự thả chân cố định:** `sda_oe = 0` từ cạnh PCLK đầu tiên sau cạnh ghi EN = 0. Nếu lúc đó lõi đang kéo SDA thì `scl_oe` được
  thả ở cạnh kế tiếp; nếu không, `scl_oe` được thả cùng cạnh đầu tiên. Như vậy `scl_oe` và `sda_oe` không bao giờ đổi trên cùng một cạnh.
  (Nếu lúc hủy SCL đang cao và lõi đang kéo SDA — bước (4) START hoặc STOP — việc thả SDA tạo một STOP trên bus; điều này chấp nhận được.)
- **BUSY được xóa về 0 khi EN chuyển 1→0** (cạnh PCLK đầu tiên sau cạnh ghi EN = 0). Lý do: khi hủy, lõi bỏ bus mà không tạo STOP, nếu
  không xóa thì BUSY kẹt ở 1 và mọi lệnh STA sau đó đều thất bại do A4. Nếu lúc đó lõi đang sở hữu bus hoặc đang thực hiện lệnh, bộ phát hiện START/STOP bị
  **khóa thêm FILTER_LEN + 5 chu kỳ** (≥ L) để START/STOP của chính lõi còn nằm trong bộ lọc đầu vào không đặt lại BUSY. Hệ quả trong hệ nhiều
  master: nếu tắt lõi trong khi master khác đang dùng bus, BUSY = 0 cho tới START/STOP kế tiếp trên bus (và START của master khác
  trong cửa sổ khóa bị bỏ qua).
- Đây là cơ chế khôi phục (recovery). Slave có thể bị bỏ dở giữa một byte và cần được khôi phục ở cấp hệ thống.
- Các chu kỳ hủy được miễn trừ khỏi assertion về SDA (mục 8.2, P2).

---

## 8. Định thời bus

### 8.1 Prescaler và đơn vị định thời
- `u = (PRER + 1) · T_clk`. Một chu kỳ SCL danh định gồm **5u**: SCL thấp **3u**, SCL cao **2u**.
- Do đó `f_SCL(danh định) = f_clk / (5 · (PRER + 1))` ⇔ `PRER = ⌈f_clk / (5 · f_SCL)⌉ − 1`.
- Mỗi khi thả SCL, lõi **chờ cho tới khi thấy SCL = 1 (sau bộ lọc)** rồi mới bắt đầu đếm pha cao. Chu kỳ SCL giữa hai bit liên tiếp
  trong cùng một lệnh, không kéo giãn, **đúng bằng `5·(PRER + 1) + L + c` chu kỳ PCLK**, với `tLOW = 3u + c` và `tHIGH = 2u + L`.
  Tần số thực tế luôn ≤ giá trị danh định, không bao giờ vượt giới hạn tối đa của UM10204.

| f_clk | f_SCL mục tiêu | PRER | u | L | f_SCL thực tế (L + c chu kỳ thêm, c = 2) |
|---|---|---|---|---|---|
| 100 MHz | 100 kHz | 199 (0x00C7) | 2,0 µs | 10 | 10⁸ / 1012 ≈ **98,81 kHz** |
| 100 MHz | 400 kHz | 49 (0x0031) | 0,5 µs | 10 | 10⁸ / 262 ≈ **381,7 kHz** |
| 50 MHz | 100 kHz | 99 (0x0063) | 2,0 µs | 8 | 5·10⁷ / 510 ≈ 98,04 kHz |
| 50 MHz | 400 kHz | 24 (0x0018) | 0,5 µs | 8 | 5·10⁷ / 135 ≈ 370,4 kHz |

Các hàng 50 MHz là cấu hình ghi đè tham số (FILTER_LEN = 5), chỉ kiểm chứng ở RTL. Giá trị đo thực tế lấy từ mô phỏng T11.

**Tiêu chí của T11:** đo chu kỳ SCL (cạnh lên → cạnh lên) giữa các bit 1–9 trong cùng một lệnh, không kéo giãn:
`f_meas ≤ f_nom` và chu kỳ khớp công thức `5·(PRER+1) + L + c` trong ±1 chu kỳ PCLK; đồng thời các thông số thỏa bảng 8.5.
Bin tốc độ của coverage xác định theo PRER đã lập trình (199 / 49).

### 8.2 Định thời một bit dữ liệu
Lấy gốc thời gian là cạnh xuống của SCL do lõi tạo (trong cùng một lệnh):

```
             |<------- tLOW = 3u + c ------->|<---- tHIGH = 2u + L ---->|
SCL  ‾‾‾‾‾‾‾‾\_______________________________/‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾\______
SDA  ========|=======X=========================================================X==
             |<u + c>|<-------- 2u --------->|<- L + 1u ->^
              tHD;DAT        tSU;DAT                       điểm lấy mẫu SDA
```

- SDA (khi lõi là bên phát) chỉ đổi giá trị **u + c sau cạnh xuống SCL** và giữ nguyên cho tới cạnh xuống tiếp theo.
- Khi một lệnh bắt đầu lúc lõi đang giữ SCL thấp (giữa hai lệnh), các mốc 1u/3u của bit đầu tiên, hoặc của bước (1) START/STOP,
  được đếm từ lúc lệnh được chấp nhận. Do đó **mọi pha SCL thấp do lõi tạo đều dài ≥ 3u** (= khoảng chờ phần mềm + 3u + vài chu kỳ).
- Lõi lấy mẫu SDA (dữ liệu đọc, ACK của slave, kiểm tra phân xử) tại **1u sau khi thấy SCL = 1**.
- Tỷ lệ 3:2 được chọn để thỏa đồng thời tLOW của Fm (≥ 1,3 µs) và tHIGH của Sm (≥ 4,0 µs) với cùng công thức prescaler.

**Tính chất bắt buộc ở chân DUT** (dùng cho assertion):
- **P1** — ngoài reset, `scl_oe` và `sda_oe` không bao giờ đổi trên cùng một cạnh PCLK (kể cả khi hủy EN và khi mất phân xử, nhờ thứ tự thả SDA trước).
- **P2** — `sda_oe` chỉ đổi khi `scl_oe = 1` (lõi đang kéo SCL thấp), trừ: 0→1 ở bước (4) START/Sr (tạo START), 1→0 ở bước (4) STOP
  (tạo STOP), reset, hủy EN. Assertion "SDA chỉ đổi khi SCL = 0, trừ START/STOP" của đề bài được kiểm trên `scl_oe/sda_oe` của DUT theo
  P1–P2, **không** kiểm trên đường SDA chung (slave và master thứ hai trong T12 cũng lái đường này).
- **P3** — sau cạnh xuống SCL cuối cùng của một lệnh không có STO, `sda_oe` giữ nguyên cho tới mốc 1u của lệnh kế tiếp (hoặc tới khi hủy EN).

### 8.3 Định thời START / repeated START / STOP
- **START / repeated START:** (1) giữ nguyên SCL/SDA 1u (thời gian giữ dữ liệu sau cạnh xuống SCL); (2) thả SDA, chờ **2u**;
  (3) thả SCL, chờ thấy SCL = 1, đếm thêm 3u (tSU;STA), kiểm tra SDA = 1 (A2); (4) kéo SDA xuống (điều kiện START), giữ 3u (tHD;STA);
  (5) kéo SCL xuống. Khi bắt đầu từ trạng thái rảnh, SCL và SDA đều đã ở mức 1 nên bước (1)–(3) chỉ là thời gian chờ
  1u + 2u + L + 3u ≥ 6u, đồng thời đảm bảo tBUF.
- **STOP:** (1) giữ nguyên 1u; (2) kéo SDA xuống, chờ **2u**; (3) thả SCL, chờ thấy SCL = 1, đếm 3u (tSU;STO);
  (4) thả SDA (điều kiện STOP), chờ 3u (tBUF) rồi kết thúc lệnh; nếu trong khoảng này bộ phát hiện không thấy STOP thì AL (A3).
- Nhờ bước (1) 1u + bước (2) 2u, pha SCL thấp ngay trước Sr và trước P cũng dài 3u + c như một bit dữ liệu.

Chi tiết từng trạng thái FSM được mô tả trong `02_architecture.md`; tài liệu kiến trúc phải đạt các giá trị ở bảng 8.5.

### 8.4 Clock stretching
- Ở mọi pha mà lõi thả SCL (bit dữ liệu, bit ACK, START, STOP), lõi chờ tới khi SCL thực sự lên 1 rồi mới tính thời gian mức cao.
  Do đó slave có thể giữ SCL ở mức thấp **bao lâu tùy ý** (cả kéo giãn ở mức byte sau ACK lẫn ở mức bit).
- Không có timeout cho clock stretching (không hỗ trợ timeout kiểu SMBus). Phần mềm có thể thoát bằng cách xóa EN (mục 7.6).

### 8.5 Bảng mục tiêu định thời so với UM10204
Giá trị tính với `f_clk = 100 MHz`, Sm: PRER = 199 (u = 2,0 µs), Fm: PRER = 49 (u = 0,5 µs), L = 10 chu kỳ (0,10 µs), c = 2 chu kỳ (0,02 µs).
Các công thức là **giá trị tối thiểu** (pha thấp đầu lệnh có thể dài thêm khoảng chờ phần mềm; pha cao có thể dài thêm do kéo giãn).
Giới hạn lấy từ UM10204 Rev. 7, **Bảng 11** (đặc tính đường SDA/SCL cho Sm, Fm, Fm+) cho các thông số định thời; tSP lấy từ **Bảng 10**
(đặc tính tầng vào/ra SDA/SCL). Rise/fall time của bus thực không được mô hình hóa trong mô phỏng.

| Thông số | Công thức | Sm: giá trị | Sm: giới hạn UM10204 | Fm: giá trị | Fm: giới hạn UM10204 |
|---|---|---|---|---|---|
| f_SCL | 1 / (5u + (L + c)·T_clk) | 98,81 kHz | ≤ 100 kHz | 381,7 kHz | ≤ 400 kHz |
| tLOW (mọi pha thấp, kể cả trước Sr và trước P) | ≥ 3u + c | ≥ 6,02 µs | ≥ 4,7 µs | ≥ 1,52 µs | ≥ 1,3 µs |
| tHIGH | 2u + L | 4,10 µs | ≥ 4,0 µs | 1,10 µs | ≥ 0,6 µs |
| tHD;STA | 3u | 6,00 µs | ≥ 4,0 µs | 1,50 µs | ≥ 0,6 µs |
| tSU;STA (repeated START) | 3u + L | 6,10 µs | ≥ 4,7 µs | 1,60 µs | ≥ 0,6 µs |
| tSU;STO | 3u + L | 6,10 µs | ≥ 4,0 µs | 1,60 µs | ≥ 0,6 µs |
| tBUF (STOP → START kế tiếp của lõi) | ≥ 3u + 6u | ≥ 18 µs | ≥ 4,7 µs | ≥ 4,5 µs | ≥ 1,3 µs |
| tHD;DAT (lõi phát, trong cùng lệnh) | u + c | 2,02 µs | ≥ 0; ≤ 3,45 µs − tr | 0,52 µs | ≥ 0; ≤ 0,9 µs − tr |
| tSU;DAT | 2u | 4,00 µs | ≥ 0,25 µs | 1,00 µs | ≥ 0,1 µs |
| tVD;DAT, tVD;ACK (lõi phát, trong cùng lệnh) | u + c | 2,02 µs | ≤ 3,45 µs | 0,52 µs | ≤ 0,9 µs |
| tSP (xung nhiễu luôn bị loại) | ≤ (FILTER_LEN − 2)·T_clk | ≤ 50 ns | không yêu cầu | ≤ 50 ns | phải loại xung ≤ 50 ns |

Quy tắc đo (bus monitor, T11):
- Bus monitor/T11 đo tLOW trên **mọi** pha SCL thấp, kể cả pha ngay trước Sr và P.
- tHD;DAT và tVD;DAT/tVD;ACK chỉ được kiểm giới hạn max cho các bit mà pha SCL thấp trước đó **không** bị lõi kéo dài do chờ lệnh,
  tức bit 2–9 của lệnh và bit 1 ngay sau START/Sr trong cùng lệnh. Với bit đầu của lệnh bắt đầu khi SCL đang bị giữ thấp, giá trị là
  khoảng chờ + 1u; giới hạn max không áp dụng (UM10204 Bảng 11, chú thích về kéo giãn tLOW), chỉ kiểm tSU;DAT ≥ 2u.

Lưu ý biên: tHIGH ở Sm có giá trị danh định 2u = 4,0 µs, đúng bằng giới hạn, và chỉ có biên dương nhờ độ trễ L (0,1 µs). Biên này chỉ
đúng trên bus mô phỏng lý tưởng. Trên board, lõi bắt đầu đếm tHIGH khi bộ đệm vào thấy mức cao (ngưỡng có thể thấp hơn 0,7·VDD), nên
tHIGH đo theo UM10204 có thể < 4,0 µs khi tr lớn; khuyến nghị chọn PRER sao cho 2u ≥ 4,0 µs + tr (ví dụ PRER = 249 tại 100 MHz,
≈ 80 kHz, với tr = 1000 ns). tVD;DAT trên board còn cộng thêm thời gian chuyển mức của SDA.

---

## 9. Đồng bộ và lọc glitch đầu vào
- `scl_i` và `sda_i` là tín hiệu bất đồng bộ, mỗi tín hiệu đi qua **2 flip-flop đồng bộ** rồi tới **bộ lọc glitch**.
- Bộ lọc glitch: đầu ra chỉ đổi giá trị khi đầu vào đã đồng bộ giữ **cùng một giá trị trong FILTER_LEN chu kỳ PCLK liên tiếp**.
- Đảm bảo với xung bất đồng bộ độ rộng W: **W ≤ (FILTER_LEN − 2)·T_clk luôn bị loại; W ≥ (FILTER_LEN + 1)·T_clk luôn đi qua**;
  độ rộng ở giữa không xác định (phụ thuộc pha lấy mẫu). Với cấu hình mặc định (100 MHz, FILTER_LEN = 7): mọi xung ≤ 50 ns chắc chắn
  bị loại (biên 1 chu kỳ cho pha lấy mẫu và metastability), mọi xung ≥ 80 ns chắc chắn đi qua — đáp ứng tSP của Fm.
- Giá trị reset của các flip-flop đồng bộ và đầu ra bộ lọc là 1. Bộ phát hiện START/STOP bị **khóa** (không cập nhật BUSY) trong
  `FILTER_LEN + 2` chu kỳ đầu sau khi nhả reset, tức tới khi đầu ra bộ lọc phản ánh bus thực; nhờ đó trạng thái bus dở dang lúc reset
  không sinh START/STOP giả.
- Mọi logic bên trong (FSM, phát hiện START/STOP, kiểm tra phân xử, lấy mẫu dữ liệu) chỉ dùng tín hiệu **sau bộ lọc**.
- Kích thích glitch trong kiểm chứng: độ rộng phải-loại ≤ (FILTER_LEN − 2)·T_clk, độ rộng phải-qua ≥ (FILTER_LEN + 1)·T_clk, cạnh xung không trùng cạnh PCLK.

---

## 10. Phát hiện START/STOP và cờ BUSY
- Bộ phát hiện dùng giá trị sau lọc hiện tại (`scl_f`, `sda_f`) và của chu kỳ trước (`scl_f_q`, `sda_f_q`):
  - START = `scl_f_q & scl_f & sda_f_q & ~sda_f`
  - STOP  = `scl_f_q & scl_f & ~sda_f_q & sda_f`

  SCL phải = 1 cả trước và sau cạnh SDA; cạnh SDA và cạnh SCL trong cùng một chu kỳ **không** được coi là START/STOP.
- `BUSY` đặt khi thấy START, xóa khi thấy STOP hoặc khi EN chuyển 1→0 (mục 7.6). Bộ phát hiện chạy liên tục, cả khi `EN = 0`, và
  nhìn thấy cả START/STOP do lõi này tạo.
- Với mọi lệnh có STO được chấp nhận và kết thúc với AL = 0, **BUSY = 0 tại chu kỳ TIP về 0** (trừ khi master khác tạo START trong
  khoảng tBUF của lõi). BUSY về 0 không muộn hơn L + 2 chu kỳ PCLK sau khi SDA trên bus lên 1 trong lúc SCL = 1. Miễn trừ: lệnh kết
  thúc bằng AL, hủy do EN = 0, reset.
- Sau reset, BUSY = 0; nếu bus đang dở dang (ví dụ slave giữ SDA thấp), BUSY vẫn = 0 vì bộ phát hiện bị khóa trong lúc bộ lọc nạp lại.

---

## 11. Phân xử (arbitration) và mất phân xử
Lõi hướng tới hệ một master, nhưng vẫn phát hiện được mất phân xử để dừng an toàn khi có master khác. Các điều kiện đặt AL:

| Mã | Điều kiện | Thời điểm kiểm tra |
|---|---|---|
| A1 | Lõi thả SDA để phát bit 1 — trong 8 bit dữ liệu của lệnh WR, hoặc bit NACK (bit thứ 9 của lệnh RD với CMD.ACK = 1) — nhưng lấy mẫu được SDA = 0 | Điểm lấy mẫu của bit (mục 8.2) |
| A2 | Khi tạo START/repeated START: SDA không ở mức 1 ngay trước khi lõi kéo SDA xuống | Cuối khoảng tSU;STA |
| A3 | Khi tạo STOP: bộ phát hiện không ghi nhận STOP trên bus trong khoảng tBUF (3u) kể từ khi lõi thả SDA ở bước (4) | Cuối khoảng tBUF (dùng cờ đã-thấy-STOP chốt trong khoảng đó; không lấy mẫu lại SDA) |
| A4 | Lệnh có STA khi `owner = 0` và `BUSY = 1` (bus đang do master khác dùng), hoặc bộ phát hiện thấy START đúng chu kỳ bộ điều khiển bit nhận lệnh START | Tại chu kỳ chấp nhận lệnh (regs) và chu kỳ bit_ctrl nhận lệnh START |
| A5 | Phát hiện STOP trên bus khi `owner = 1` và lõi không đang thực hiện chuỗi STOP của chính mình (từ bước (1) STOP tới khi lệnh kết thúc) | Liên tục |
| A6 | Phát hiện START trên bus không do lõi tạo: khi `owner = 1`, hoặc khi lõi đang ở bước (1)–(3) của START (trước khi kéo SDA xuống) | Liên tục |

- A4 tại chu kỳ chấp nhận: AL = 1, IF = 1 ngay ở cạnh chấp nhận; TIP không lên 1, owner giữ 0, không có hoạt động trên bus.
  Nếu bus chuyển sang bận sau đó (trong bước (1)–(3) START), lệnh kết thúc theo đường AL thông thường (A6).
- START của master khác xuất hiện quá gần thời điểm lõi kéo SDA (trong khoảng L chu kỳ) được coi là START đồng thời và được phân xử
  ở các bit địa chỉ (A1), đúng như UM10204 3.1.8.

Khi mất phân xử:
1. Thả SDA ngay ở cạnh phát hiện; thả SCL cùng cạnh, hoặc một cạnh sau nếu lúc đó lõi đang kéo SDA (giữ tính chất P1).
   `scl_oe = sda_oe = 0` không muộn hơn cạnh đặt AL/IF.
2. Các FSM về IDLE, lệnh hiện tại bị hủy, `owner = 0`.
3. `AL = 1`, `TIP = 0`, `IF = 1` (cùng một chu kỳ). RxACK và RXR giữ nguyên (kể cả khi AL xảy ra ở pha STOP của WR|STO/RD|STO).
4. BUSY không bị lõi thay đổi: nó tiếp tục phản ánh bus thực (thường vẫn = 1 cho tới khi master kia tạo STOP).

Không kiểm tra phân xử ở bit thứ 9 của lệnh WR (slave phát ACK), ở bit thứ 9 của lệnh RD khi lõi gửi ACK (lõi kéo SDA thấp), và trong
8 bit dữ liệu của lệnh RD (slave là bên phát).

Phần mềm xử lý AL: chờ `BUSY = 0` rồi thực hiện lại giao dịch. BUSY về 0 khi master kia tạo STOP; trong kiểm chứng (T12), mô hình
master thứ hai phải kết thúc giao dịch bằng STOP. Nếu bus kẹt và không có STOP, phần mềm có thể xóa EN (BUSY về 0, mục 7.6); khôi phục
slave bị kẹt chỉ làm được ở cấp hệ thống/reset (mục 12).

---

## 12. Reset
- `PRESETn = 0` (bất đồng bộ) đưa toàn bộ IP về trạng thái ban đầu ngay lập tức, kể cả khi đang truyền:
  thanh ghi về giá trị reset (mục 6), FSM về IDLE, `owner = 0`, `scl_oe = sda_oe = 0`, `irq = 0`.
- Cạnh nhả reset được giả định đã đồng bộ với PCLK ở cấp hệ thống.
- **Kết quả mong đợi khi reset giữa giao dịch (T13):** `scl_oe = sda_oe = irq = 0` ngay khi PRESETn = 0; sau khi nhả reset mọi thanh
  ghi, kể cả BUSY = 0, bằng giá trị reset. Nếu slave còn giữ SDA thấp, lệnh STA|WR kế tiếp kết thúc bằng AL (A2). Để giao dịch kế tiếp
  thành công, slave phải được đưa về rảnh ở cấp hệ thống (trong T13, testbench reset/thả mô hình slave trước giao dịch kiểm tra).
- Các assertion về bus tắt khi PRESETn = 0 và trong L chu kỳ sau khi nhả reset.
- Khôi phục slave (ví dụ "bus clear" 9 xung SCL) không thuộc phạm vi IP.

---

## 13. Trình tự lập trình mẫu (phần mềm)
"Chờ" nghĩa là hỏi vòng tới khi `STATUS.TIP = 0` (hoặc chờ `irq` rồi ghi `CMD.IACK = 1`).

**Khởi tạo**
1. `CTRL = 0x00` (EN = 0) — bắt buộc trước khi ghi prescaler.
2. `PRER_LO = PRER[7:0]`, `PRER_HI = PRER[15:8]`.
3. `CTRL = 0x80` (EN = 1) hoặc `0xC0` (EN = 1, IEN = 1).

**Ghi N byte vào thanh ghi `reg` của slave `addr7`**
1. `TXR = {addr7, 0}`; `CMD = STA|WR` (0x90); chờ; nếu `RxACK = 1` → `CMD = STO` (0x40), chờ, báo lỗi.
2. `TXR = reg`; `CMD = WR` (0x10); chờ; kiểm tra RxACK.
3. Với i = 0 … N−1: `TXR = data[i]`; `CMD = WR` (0x10), riêng byte cuối `CMD = WR|STO` (0x50); chờ; kiểm tra RxACK.

**Đọc N byte từ thanh ghi `reg` của slave `addr7` (dùng repeated START)**
1. `TXR = {addr7, 0}`; `CMD = STA|WR` (0x90); chờ; kiểm tra RxACK.
2. `TXR = reg`; `CMD = WR` (0x10); chờ; kiểm tra RxACK.
3. `TXR = {addr7, 1}`; `CMD = STA|WR` (0x90) → repeated START; chờ; kiểm tra RxACK.
4. Với i = 0 … N−1: `CMD = RD` (0x20, gửi ACK), riêng byte cuối `CMD = RD|ACK|STO` (0x68, gửi NACK rồi STOP); chờ; `data[i] = RXR`.

**Xử lý mất phân xử:** khi `AL = 1` → chờ `BUSY = 0` → thực hiện lại từ đầu giao dịch (xem mục 11 nếu bus kẹt).

---

## 14. Giả định
1. PCLK ổn định, mặc định 100 MHz; mọi tính toán định thời trong tài liệu dùng giá trị này trừ khi ghi rõ.
2. Bus I2C có điện trở kéo lên bên ngoài; các thiết bị trên bus đều là open-drain.
3. Slave tuân thủ UM10204: giữ SDA ổn định khi SCL = 1 (trừ START/STOP), nhận ra START/STOP ở bất kỳ thời điểm nào. Slave đổi SDA
   không sớm hơn 2 chu kỳ PCLK sau cạnh xuống SCL (mô hình slave trong testbench phải tuân theo), để lệch 1 chu kỳ giữa hai bộ đồng bộ
   không sinh START/STOP giả; thời gian giữ dữ liệu của slave ngắn hơn 1u; tVD;DAT của slave < 3u.
4. Phần mềm chỉ thay đổi prescaler khi `EN = 0` và chỉ ghi CMD khi `TIP = 0` (vi phạm sẽ bị lõi bỏ qua, không gây hỏng).
5. Trong mô phỏng, bus được mô hình hóa lý tưởng (pull-up tức thời, không có rise/fall time, không có điện dung).

---

## 15. Không hỗ trợ (ngoài phạm vi)
- Chế độ slave; nhiều master với **đồng bộ clock đầy đủ** (lõi chỉ chờ khi SCL bị giữ thấp; không theo dõi việc master khác kéo SCL xuống sớm trong pha cao).
- Các tình huống UM10204 không cho phép phân xử (repeated START/STOP đối đầu bit dữ liệu, repeated START đối đầu STOP) không được phát hiện riêng.
- Hs-mode (3,4 MHz), Fast-mode Plus (1 MHz), Ultra Fast-mode: không thiết kế và không kiểm chứng.
- Địa chỉ 10 bit, general call, software reset, device ID: lõi làm việc theo byte nên phần mềm *có thể* tự tạo các khung này, nhưng chúng **không được kiểm chứng**.
- Bus clear (9 xung SCL), timeout SMBus, PEC, timeout cho clock stretching.
- FIFO, DMA: chỉ có một byte đệm TXR và một byte RXR.
- Các đặc tính điện/tương tự: rise/fall time, điện dung bus, mức ngưỡng VIL/VIH, dòng sink.
- Gán chân, place & route, bitstream, chạy trên board.

---

## 16. Thay đổi

### 16.1 Tinh chỉnh so với register map đề xuất ban đầu
Register map đề xuất trong đề bài được giữ nguyên về địa chỉ và vị trí bit. Các điểm được **bổ sung/làm rõ** như sau:

| Mã | Thay đổi / làm rõ | Lý do |
|---|---|---|
| C1 | PRER chỉ ghi được khi `EN = 0`; ghi khi `EN = 1` bị bỏ qua | Tránh thay đổi định thời giữa giao dịch; hành vi xác định, kiểm chứng được |
| C2 | Giá trị reset prescaler là tham số `PRER_RST`, mặc định 199 (100 kHz tại 100 MHz, làm tròn lên) | Sau reset lõi luôn ở tốc độ hợp lệ của Sm |
| C3 | Quy định rõ tổ hợp lệnh hợp lệ (bảng 7.2); lệnh không hợp lệ bị bỏ qua; **lệnh chỉ-STA không hợp lệ** | Tránh tạo khung vi phạm UM10204 (void message, đọc ngay sau START, truyền khi chưa sở hữu bus) — đảm bảo cả khi ghép nhiều lệnh liên tiếp |
| C4 | Lệnh chỉ được nhận khi `EN = 1` và `TIP = 0` (giá trị trong chu kỳ access); IACK luôn có tác dụng | Không cho phần mềm ghi đè lệnh đang chạy |
| C5 | Bổ sung các điều kiện mất phân xử A2–A6 ngoài điều kiện đọc lại SDA (A1); A1 áp dụng cả cho bit NACK của master | Dừng an toàn trong các tình huống phân xử hợp lệ theo UM10204 3.1.8 và khi bus đang bận |
| C6 | RxACK chỉ cập nhật bởi lệnh WR kết thúc bình thường; RXR chỉ cập nhật bởi lệnh RD kết thúc bình thường | Đúng ý nghĩa "1 = slave NACK"; một quy tắc duy nhất cho mọi trường hợp AL/hủy |
| C7 | AL tự xóa khi lệnh mới được chấp nhận; với AL và IF, đặt thắng khi đặt/xóa cùng chu kỳ | Hành vi xác định, không mất sự kiện |
| C8 | Bit dự trữ đọc 0; `PADDR[1:0]` bỏ qua; địa chỉ không ánh xạ đọc 0 | Giải mã đơn giản, kết quả đọc xác định |
| C9 | Chu kỳ SCL chia 3u thấp / 2u cao, giữ nguyên công thức prescaler; mọi pha thấp (kể cả trước Sr/P) ≥ 3u | Đồng thời thỏa tLOW (Fm) và tHIGH (Sm) |
| C10 | Xóa EN khi đang truyền hoặc đang giữ bus sẽ hủy giao dịch (không đặt IF), thả SDA trước SCL, xóa BUSY | Cơ chế thoát khi slave giữ SCL vô hạn, không để BUSY kẹt |
| C11 | Reset chọn kiểu bất đồng bộ, tích cực thấp (`PRESETn`), áp dụng thống nhất | Theo quy ước APB, trạng thái an toàn ngay cả khi không có PCLK |
| C12 | Bộ lọc glitch mặc định FILTER_LEN = ⌈50 ns·f_clk⌉ + 2 (= 7), đảm bảo loại xung ≤ 50 ns có biên 1 chu kỳ | Đáp ứng tSP của Fm với xung bất đồng bộ |
| C13 | Bộ phát hiện START/STOP bị khóa sau reset tới khi bộ lọc ổn định | Reset giữa giao dịch không sinh BUSY giả |

### 16.2 Lịch sử phiên bản

| Phiên bản | Ngày | Nội dung |
|---|---|---|
| 1.0 | 03/12/2026 | Tạo tài liệu đặc tả (Giai đoạn 1) |
| 1.2 | 04/12/2026 | Sau review RTL đối kháng: A4 xét cả START được phát hiện trong chu kỳ bit_ctrl nhận lệnh (lỗi B10); BUSY không bị START của chính lõi đặt lại sau khi tắt EN — cửa sổ khóa FILTER_LEN + 5 chu kỳ (B11); sự kiện hoàn thành/AL chỉ được ghi nhận khi EN = 1 (B09) |
| 1.1 | 03/12/2026 | Sửa theo review đối kháng 4 góc nhìn (UM10204, nhất quán, kiểm chứng, hiện thực): pha SCL thấp trước Sr/P từ 2u lên 3u (lỗi vi phạm tLOW); bỏ lệnh chỉ-STA; BUSY/owner khi hủy EN; khóa bộ phát hiện sau reset; FILTER_LEN +2; định nghĩa lại A3/A5, thêm A6, A1 cho bit NACK; A4 tại chu kỳ chấp nhận; quy tắc ưu tiên cùng chu kỳ; tính chất P1–P3 ở chân DUT; công thức chu kỳ chính xác `5u + L + c` và tiêu chí T11; hợp đồng mô phỏng netlist; sửa trích dẫn bảng UM10204 (Bảng 11/10); làm tròn lên cho PRER |
