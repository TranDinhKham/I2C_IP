# I2C Master — đồ án môn học

Lõi I2C master viết bằng Verilog, đọc/ghi **một thanh ghi** của slave (cảm biến, EEPROM…), kiểm chứng bằng testbench
SystemVerilog tự kiểm tra (self-checking).

## 1. Thiết kế làm được gì

| Giao dịch | Khung trên bus |
|---|---|
| Ghi | `S` · `addr+W` · A · `reg` · A · `data` · A · `P` |
| Đọc | `S` · `addr+W` · A · `reg` · A · `Sr` · `addr+R` · A · `data` · NACK · `P` |

`S` = START, `Sr` = repeated START, `P` = STOP, A = ACK của slave. Slave không trả lời → cờ `nack = 1`.

**4 cải tiến so với bản I2C cơ bản (chỉ ghi, tốc độ cố định):**
1. **Đọc được thanh ghi** nhờ repeated START, nên đọc được cảm biến thật.
2. **Clock stretching:** khi thả SCL, master chờ SCL lên 1 thật rồi mới đếm tiếp. Slave chậm có thể giữ SCL để "xin chờ".
3. **Đồng bộ 2 flip-flop** cho SCL/SDA đầu vào, chống metastability.
4. **Tốc độ chọn bằng parameter** (`CLK_FREQ`, `I2C_FREQ`) thay vì số cố định.

## 2. Thư mục

```
rtl/i2c_master.v        thiết kế (1 file, 1 FSM)
tb/tb_i2c_master.sv     testbench: transaction class, scoreboard, 6 test
tb/i2c_slave_model.v    slave giả lập (EEPROM 256 byte, địa chỉ 0x50, có clock stretching)
tb/i2c_monitor.v        monitor đo định thời bus, so với chuẩn UM10204
sim/run.sh              chạy mô phỏng (Icarus Verilog)
syn/run_syn.sh          tổng hợp bằng Yosys, đếm tài nguyên
```

## 3. Giao diện

| Chân | Hướng | Ý nghĩa |
|---|---|---|
| `clk`, `rst_n` | in | clock hệ thống 100 MHz, reset bất đồng bộ tích cực thấp |
| `start` | in | xung 1 chu kỳ: bắt đầu giao dịch |
| `rw` | in | 0 = ghi, 1 = đọc |
| `dev_addr[6:0]` | in | địa chỉ 7 bit của slave |
| `reg_addr[7:0]` | in | địa chỉ thanh ghi trong slave |
| `wdata[7:0]` | in | dữ liệu cần ghi |
| `rdata[7:0]` | out | dữ liệu đọc được |
| `busy` | out | 1 khi đang chạy giao dịch |
| `done` | out | xung 1 chu kỳ khi giao dịch xong |
| `nack` | out | 1 = slave không trả lời (xem cùng `done`) |
| `scl`, `sda` | inout | bus I2C open-drain, cần điện trở kéo lên |

**Open-drain:** master chỉ **kéo xuống 0** hoặc **thả ra (Z)**, không bao giờ tự lái mức 1:
```verilog
assign sda = sda_low ? 1'b0 : 1'bz;
```

## 4. Cách tạo SCL: mỗi bit chia 4 pha

Mỗi pha dài `QUARTER = CLK_FREQ / (4·I2C_FREQ)` chu kỳ clock (100 MHz / 400 kHz = **250 clock**).

```
          ph0       ph1       ph2       ph3
SCL   ____________/‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾\__________
SDA   X=========================================
      ^ đổi SDA            ^ lấy mẫu SDA
        (SCL đang thấp)      (giữa pha SCL cao)
```

| Pha | SCL | Việc làm |
|---|---|---|
| ph0 | thấp | đặt bit mới lên SDA. **Luật vàng: SDA chỉ được đổi khi SCL thấp** |
| ph1 | thả | chờ SCL lên 1 thật (**clock stretching**) rồi đếm |
| ph2 | cao | SDA đã được lấy mẫu ở cuối ph1 |
| ph3 | thấp | kéo SCL xuống |

**START** (6 pha): thả SDA → thả SCL → giữ cả hai mức cao → **SDA xuống khi SCL cao** → giữ → SCL xuống.
**STOP** (4 pha): SDA xuống (SCL thấp) → thả SCL → giữ → **SDA lên khi SCL cao**.
Đổi SDA lúc SCL đang cao chỉ xảy ra ở START và STOP.

## 5. FSM

```
         start
 IDLE ─────────► START ─► ADDR_W ─► REG ─┬─ rw=0 ─► WDATA ───────────────────────┐
  ▲                                      └─ rw=1 ─► RSTART ─► ADDR_R ─► RDATA ───┤
  │                                                                              ▼
  └──────────────────────────────── STOP ◄─── (xong, hoặc gặp NACK ở bất kỳ byte nào)
```

- Mỗi trạng thái byte (ADDR_W, REG, WDATA, ADDR_R, RDATA) gồm 9 bit: 8 bit dữ liệu (MSB trước) + 1 bit ACK.
- Gửi byte: bit thứ 9 master thả SDA để slave trả ACK. Nếu SDA = 1 (NACK) thì đi thẳng tới STOP và báo `nack`.
- RDATA: master nhận 8 bit rồi gửi **NACK** để báo "đọc đủ rồi".

## 6. Kiểm chứng

```
  transaction class ─► testbench ─► i2c_master ═══ bus I2C (pull-up) ═══ slave giả lập
  (random reg/data)        ▲                            ║
                           └── scoreboard ◄── so với bộ nhớ tham chiếu     monitor định thời
```

| Test | Nội dung | Kiểm tra |
|---|---|---|
| T1 | Reset | bus rảnh, các ngõ ra = 0 |
| T2 | Ghi 20 byte ngẫu nhiên | bộ nhớ slave đúng giá trị đã ghi |
| T3 | Đọc lại 20 byte đó | `rdata` khớp |
| T4 | 60 giao dịch đọc/ghi trộn ngẫu nhiên | khớp mô hình tham chiếu |
| T5 | Gửi sai địa chỉ slave (test âm) | phải ra `nack = 1`, bộ nhớ không đổi |
| T6 | Slave kéo giãn SCL 20 µs sau mỗi byte | 10 ghi + 10 đọc vẫn đúng |

**Kết quả** (Icarus Verilog, seed 1 và 2–6):

| Lần chạy | Kết quả |
|---|---|
| 100 kHz | **125/125 check PASS**, 0 lỗi định thời |
| 380 kHz | **125/125 check PASS**, 0 lỗi định thời |

**Định thời đo trên bus** (giá trị nhỏ nhất đo được so với mức tối thiểu của UM10204, Bảng 11):

| Thông số | 100 kHz: đo | chuẩn Sm | 380 kHz: đo | chuẩn Fm |
|---|---|---|---|---|
| tLOW | 5,00 µs | ≥ 4,7 | 1,32 µs | ≥ 1,3 |
| tHIGH | 5,02 µs | ≥ 4,0 | 1,34 µs | ≥ 0,6 |
| tSU;STA | 5,02 µs | ≥ 4,7 | 1,34 µs | ≥ 0,6 |
| tHD;STA | 5,00 µs | ≥ 4,0 | 1,32 µs | ≥ 0,6 |
| tSU;STO | 5,02 µs | ≥ 4,0 | 1,34 µs | ≥ 0,6 |
| tBUF | 10,03 µs | ≥ 4,7 | 2,67 µs | ≥ 1,3 |
| f_SCL | 99,80 kHz | ≤ 100 | 375,94 kHz | ≤ 400 |

**Chèn bug để chứng minh testbench bắt được lỗi:**

| Bug cố ý | Testbench báo |
|---|---|
| `BUG_LSB_FIRST`: gửi bit thấp trước | FAIL ở T2–T6 (slave không nhận ra địa chỉ) |
| `BUG_NO_STRETCH`: bỏ chờ SCL | T1–T5 PASS, **chỉ T6 FAIL**, đúng test nhắm vào tính năng đó |

## 7. Tài nguyên

Yosys `synth_xilinx` (Artix-7): **84 FF, 80 LUT, 6 CARRY4**. Đây là số của Yosys, chưa chạy Vivado.

## 8. Cách chạy

```bash
sim/run.sh           # 100 kHz
sim/run.sh fast      # 380 kHz
sim/run.sh bug1      # chèn bug LSB-first  -> phải FAIL
sim/run.sh bug2      # chèn bug bỏ stretch -> phải FAIL
sim/run.sh all       # chạy cả 4, in bảng tổng kết
PLUSARGS="+SEED=7 +VCD" sim/run.sh   # đổi seed, xuất sim/out/wave.vcd để xem bằng GTKWave
syn/run_syn.sh       # tổng hợp, đếm tài nguyên
```

## 9. Giới hạn

- Mỗi giao dịch chỉ 1 byte dữ liệu; chưa hỗ trợ đọc/ghi nhiều byte liên tiếp.
- Chỉ có một master trên bus: không có phân xử (arbitration), không có địa chỉ 10 bit.
- **Không chạy đúng 400 kHz:** SCL có duty 50% nên tLOW = nửa chu kỳ. Ở 400 kHz, tLOW = 1,25 µs, nhỏ hơn mức tối thiểu
  1,3 µs của Fast-mode. Giới hạn là f ≤ 1/(2·1,3 µs) ≈ 384 kHz, nên chọn 380 kHz.
- Clock stretching không có timeout: slave giữ SCL mãi thì master chờ mãi (chỉ thoát bằng reset).

## 10. Câu hỏi hay gặp

**Vì sao I2C dùng open-drain?** Nhiều thiết bị chung một dây. Nếu một bên lái 1 và một bên lái 0 thì chập mạch. Với
open-drain, ai cũng chỉ kéo xuống 0, nên "đụng nhau" không gây hại và slave có thể kéo SCL để giãn clock.

**Vì sao SDA chỉ được đổi khi SCL thấp?** SDA đổi khi SCL cao là tín hiệu đặc biệt: xuống = START, lên = STOP. Đổi dữ liệu
lúc SCL cao sẽ bị slave hiểu nhầm.

**Vì sao lấy mẫu SDA ở giữa pha SCL cao?** Đó là lúc tín hiệu ổn định nhất, xa các thời điểm SDA được phép thay đổi.

**Repeated START dùng làm gì?** Để đổi chiều từ ghi (gửi địa chỉ thanh ghi) sang đọc mà không nhả bus. Master khác không
chen vào giữa được.

**Vì sao cần 2 flip-flop đồng bộ?** SCL/SDA đến từ bên ngoài, không đồng bộ với `clk`. Lấy mẫu trực tiếp có thể rơi vào
metastability; qua 2 FF thì xác suất lỗi gần như bằng 0.

**Làm sao biết testbench không PASS giả?** Cố ý chèn bug (mục 6): testbench báo FAIL, và báo đúng ở test nhắm vào tính năng
bị hỏng.

**Vì sao đọc xong master gửi NACK?** Để báo cho slave biết "đủ rồi". Slave thả SDA, master mới tạo được STOP.
