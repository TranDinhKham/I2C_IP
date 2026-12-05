# 02 — Kiến trúc lõi IP I2C Master

Tài liệu này mô tả kiến trúc hiện thực đặc tả `01_spec.md` (v1.2): sơ đồ khối, giao diện giữa các module, các FSM,
các hằng số định thời đã chốt (L, c) và dạng sóng dự kiến. Mọi con số chu kỳ trong tài liệu đều đã được kiểm tra bằng
unit test trong `tb/unit/` (xem mục 9).

---

## 1. Sơ đồ khối

```mermaid
flowchart LR
    CPU["CPU / APB master"] -- "PSEL, PENABLE, PWRITE,<br/>PADDR[4:0], PWDATA[7:0]" --> REGS
    REGS -- "PRDATA[7:0], PREADY=1, PSLVERR=0" --> CPU
    REGS -- irq --> CPU

    subgraph TOP["i2c_master_top (một miền clock PCLK, reset PRESETn bất đồng bộ)"]
        REGS["i2c_regs_apb<br/>PRER, CTRL, TXR/RXR, CMD/STATUS<br/>kiểm tra lệnh, IF/AL/TIP, irq"]
        BYTE["i2c_byte_ctrl<br/>FSM cấp byte<br/>thanh ghi dịch 8 bit, đếm bit, ACK"]
        BIT["i2c_bit_ctrl<br/>FSM cấp bit, bộ định thời u<br/>START/STOP/bit, stretching<br/>phân xử A1–A6, phát hiện S/P, BUSY, owner"]
        FLT["i2c_sync_filter<br/>2FF + lọc glitch<br/>cờ settled"]
        REGS -- "go, sta/sto/rd/wr/ack, txd" --> BYTE
        BYTE -- "done, rxack, rxd" --> REGS
        REGS -- "ctrl_en, prer[15:0]" --> BYTE
        REGS -- "ctrl_en, prer[15:0]" --> BIT
        BYTE -- "bit_valid, bit_cmd, din, chk" --> BIT
        BIT -- "bit_done, dout, al" --> BYTE
        BIT -- "al_evt, busy, owner" --> REGS
        FLT -- "scl_f, sda_f, settled" --> BIT
    end

    BIT -- "scl_oe, sda_oe" --> PAD["i2c_master_pad_wrapper<br/>(tri-state, chỉ minh họa)"]
    PAD -- "scl_i, sda_i" --> FLT
    PAD <--> BUS[("Bus I2C<br/>SCL, SDA + pull-up")]
```

Nguyên tắc:
- **Một miền clock** (PCLK) cho mọi flip-flop. SCL/SDA chỉ là dữ liệu đi qua bộ đồng bộ 2FF; không có `always @(posedge scl)` nào trong RTL.
- **Reset bất đồng bộ tích cực thấp** (`PRESETn`) cho mọi flip-flop; flop của bộ đồng bộ/lọc reset về 1 (mức rảnh của bus).
- Đầu ra `scl_oe`, `sda_oe` là **đầu ra trực tiếp của flip-flop** trong `i2c_bit_ctrl`.
- Không có `inout` trong lõi; tri-state chỉ ở `i2c_master_pad_wrapper`.

---

## 2. Danh sách file RTL

| File | Module | Vai trò |
|---|---|---|
| `rtl/i2c_pkg.sv` | `i2c_pkg` | Kiểu `bit_cmd_e` (BC_NOP, BC_START, BC_STOP, BC_BIT) dùng chung cho byte_ctrl/bit_ctrl |
| `rtl/i2c_sync_filter.sv` | `i2c_sync_filter` | Đồng bộ 2FF + lọc glitch cho SCL và SDA; cờ `settled` |
| `rtl/i2c_bit_ctrl.sv` | `i2c_bit_ctrl` | FSM cấp bit, bộ định thời, phát hiện START/STOP, BUSY, owner, phân xử |
| `rtl/i2c_byte_ctrl.sv` | `i2c_byte_ctrl` | FSM cấp byte, thanh ghi dịch, đếm bit, ACK/NACK |
| `rtl/i2c_regs_apb.sv` | `i2c_regs_apb` | APB3 slave, thanh ghi, kiểm tra lệnh, cờ trạng thái, ngắt |
| `rtl/i2c_master_top.sv` | `i2c_master_top` | Nối các module, tham số, kiểm tra tham số lúc elaboration |
| `rtl/i2c_master_pad_wrapper.sv` | `i2c_master_pad_wrapper` | Wrapper tri-state minh họa (`inout scl, sda`) |

Ghi chú công cụ: tham chiếu package dùng dạng `i2c_pkg::BC_START` (không dùng `import` ở header module) vì Yosys 0.71 không hỗ trợ cú pháp `module m import pkg::*; (...)`.

---

## 3. Giao diện giữa các module

### 3.1 `i2c_regs_apb` → `i2c_byte_ctrl` / `i2c_bit_ctrl`

| Tín hiệu | Độ rộng | Ý nghĩa |
|---|---|---|
| `ctrl_en` | 1 | CTRL.EN; 0 = hủy/tắt (cả byte_ctrl và bit_ctrl) |
| `prer` | 16 | Prescaler; chỉ đổi được khi EN = 0 nên ổn định trong lúc truyền |
| `go` | 1 | Xung 1 chu kỳ: lệnh vừa được chấp nhận (không phát khi A4 tại chấp nhận) |
| `cmd_sta/sto/rd/wr/ack` | 1 | Các bit lệnh, chốt tại cạnh chấp nhận |
| `cmd_txd` | 8 | Bản sao TXR chốt tại cạnh chấp nhận |

### 3.2 `i2c_byte_ctrl` → `i2c_regs_apb`

| Tín hiệu | Ý nghĩa |
|---|---|
| `done` | Xung 1 chu kỳ: lệnh kết thúc **bình thường** (không phát khi AL hoặc hủy EN) |
| `rxack` | ACK lấy mẫu ở bit 9 của lệnh WR gần nhất (regs chỉ chép khi `done & cmd_wr`) |
| `rxd` | Byte nhận (regs chỉ chép khi `done & cmd_rd`) |

### 3.3 `i2c_byte_ctrl` ↔ `i2c_bit_ctrl`

| Tín hiệu | Hướng | Ý nghĩa |
|---|---|---|
| `bit_valid` | byte→bit | Xung 1 chu kỳ yêu cầu lệnh cấp bit (chỉ phát khi bit_ctrl đang IDLE) |
| `bit_cmd` | byte→bit | `BC_START`, `BC_STOP`, `BC_BIT` |
| `bit_din` | byte→bit | Giá trị bit cần phát (1 = thả SDA; cũng là cách đọc một bit) |
| `bit_chk` | byte→bit | Bật kiểm tra A1 cho bit này (8 bit dữ liệu của WR, bit 9 của RD) |
| `bit_done` | bit→byte | Xung 1 chu kỳ: lệnh cấp bit xong bình thường |
| `bit_dout` | bit→byte | Giá trị SDA lấy mẫu ở bit vừa xong |
| `bit_al` | bit→byte, regs | Xung 1 chu kỳ: mất phân xử (A1–A3, A4 muộn, A5, A6) |

### 3.4 `i2c_bit_ctrl` → `i2c_regs_apb`
`busy` (STATUS.BUSY), `owner` (dùng để kiểm tra tổ hợp lệnh và A4).

### 3.5 `i2c_sync_filter` → `i2c_bit_ctrl`
`scl_f`, `sda_f` (sau lọc), `settled` (= `det_en` của bit_ctrl: mở khóa bộ phát hiện START/STOP sau reset).

---

## 4. `i2c_sync_filter`

```
scl_i ─►[FF]─►[FF]─► sync ─►┌──────────────────────────┐
                            │ so sánh sync với filt:   │
                            │  bằng   → cnt = 0        │──► filt (scl_f)
                            │  khác   → cnt++          │
                            │  cnt = FILTER_LEN-1 và   │
                            │  vẫn khác → filt = sync  │
                            └──────────────────────────┘
(tương tự cho sda_i)          bộ đếm settle: 0 … FILTER_LEN+2 ─► settled
```

- Đầu ra chỉ đổi khi `sync` khác `filt` trong **FILTER_LEN chu kỳ liên tiếp**. Trễ từ cạnh vào tới cạnh ra = **2 + FILTER_LEN** chu kỳ (đo được 9 với FILTER_LEN = 7).
- `settled` lên 1 sau đúng `FILTER_LEN + 2` chu kỳ kể từ khi nhả reset (đo được trong unit test), lúc đó `filt` đã phản ánh mức bus thật.
- Bộ đếm rộng `$clog2(FILTER_LEN)` bit.

---

## 5. `i2c_bit_ctrl`

### 5.1 Bộ định thời
- `u = prescale + 1` chu kỳ. Bộ định thời 18 bit nạp `N·u − 1` khi vào một trạng thái có thời lượng `N·u` và đếm xuống; rời trạng thái khi bằng 0. Giá trị nạp: `u1m1 = P`, `u2m1 = 2P+1`, `u3m1 = 3P+2` (tối đa 196 607 < 2¹⁸ với P = 65 535).
- Các trạng thái "chờ SCL cao" không dùng bộ định thời: chúng chờ `scl_f = 1` (hỗ trợ clock stretching vô hạn).

### 5.2 FSM cấp bit

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> STA_HOLD: BC_START (không A4)
    IDLE --> STO_HOLD: BC_STOP
    IDLE --> BIT_HOLD: BC_BIT
    IDLE --> IDLE: BC_START và (busy | sta_det) & !owner → al (A4)

    STA_HOLD --> STA_REL_SDA: 1u, thả SDA
    STA_REL_SDA --> STA_WAIT_SCL: 2u, thả SCL
    STA_WAIT_SCL --> STA_SETUP: scl_f = 1
    STA_SETUP --> STA_HOLD_STA: 3u, SDA=1 → kéo SDA (START)
    STA_SETUP --> IDLE: 3u, SDA=0 → al (A2)
    STA_HOLD_STA --> IDLE: 3u, kéo SCL, owner=1, done

    STO_HOLD --> STO_LOW_SDA: 1u, kéo SDA
    STO_LOW_SDA --> STO_WAIT_SCL: 2u, thả SCL
    STO_WAIT_SCL --> STO_SETUP: scl_f = 1
    STO_SETUP --> STO_BUF: 3u, thả SDA (STOP)
    STO_BUF --> IDLE: 3u, đã thấy STOP → done
    STO_BUF --> IDLE: 3u, chưa thấy STOP → al (A3)

    BIT_HOLD --> BIT_SETUP: 1u, SDA = din
    BIT_SETUP --> BIT_WAIT_SCL: 2u, thả SCL
    BIT_WAIT_SCL --> BIT_HIGH1: scl_f = 1
    BIT_HIGH1 --> BIT_HIGH2: 1u, lấy mẫu SDA
    BIT_HIGH1 --> IDLE: 1u, chk & din & !SDA → al (A1)
    BIT_HIGH2 --> IDLE: 1u, kéo SCL, done
```

Mọi trạng thái còn có cung về IDLE khi `al` (A5, A6) hoặc `ena = 0` (không vẽ để sơ đồ gọn). Mã hóa 4 bit, 16 trạng thái, nhánh `default` đưa về IDLE và thả bus.
IDLE chỉ nhận lệnh khi `cmd_valid & !al`: lệnh tới đúng chu kỳ có xung `al` bị bỏ, vì `i2c_byte_ctrl` cũng hủy trong chu kỳ đó (sửa lỗi B08, xem `04_bug_log.md`).

| Trạng thái | Mã | Thời lượng | scl_oe | sda_oe | Kiểm tra / hành động khi rời |
|---|---|---|---|---|---|
| IDLE | 0 | — | giữ (owner=1) / 0 (owner=0) | giữ / 0 | nhận lệnh; A4 |
| STA_HOLD | 1 | 1u | giữ | giữ | thả SDA |
| STA_REL_SDA | 2 | 2u | giữ | 0 | thả SCL |
| STA_WAIT_SCL | 3 | tới khi scl_f=1 | 0 | 0 | nạp 3u |
| STA_SETUP | 4 | 3u (tSU;STA) | 0 | 0 | A2; kéo SDA |
| STA_HOLD_STA | 5 | 3u (tHD;STA) | 0 | 1 | kéo SCL, owner=1, done |
| STO_HOLD | 6 | 1u | giữ | giữ | kéo SDA |
| STO_LOW_SDA | 7 | 2u | 1 | 1 | thả SCL |
| STO_WAIT_SCL | 8 | tới khi scl_f=1 | 0 | 1 | nạp 3u |
| STO_SETUP | 9 | 3u (tSU;STO) | 0 | 1 | thả SDA |
| STO_BUF | 10 | 3u (tBUF) | 0 | 0 | owner=0 khi thấy STOP; A3; done |
| BIT_HOLD | 11 | 1u (tHD;DAT) | 1 | giữ | SDA = din |
| BIT_SETUP | 12 | 2u (tSU;DAT) | 1 | ~din | thả SCL |
| BIT_WAIT_SCL | 13 | tới khi scl_f=1 | 0 | ~din | nạp 1u |
| BIT_HIGH1 | 14 | 1u | 0 | ~din | lấy mẫu dout; A1 |
| BIT_HIGH2 | 15 | 1u | 0 | ~din | kéo SCL, done |

### 5.3 Phát hiện START/STOP, BUSY, owner
- `scl_d`, `sda_d`: giá trị sau lọc của chu kỳ trước. `sta_det = det_en_d & scl_f & scl_d & sda_d & ~sda_f`; `sto_det = det_en_d & scl_f & scl_d & ~sda_d & sda_f` (`det_en_d` = `settled` trễ 1 chu kỳ).
- `busy`: xóa bởi `ena_fall` (EN 1→0, ưu tiên cao nhất); nếu không thì đặt bởi `sta_det`, xóa bởi `sto_det`.
- `mute_q`: khi EN 1→0 trong lúc lõi sở hữu bus hoặc FSM ≠ IDLE, bộ phát hiện bị khóa `DET_MUTE = FILTER_LEN + 5` chu kỳ (≥ L)
  để START/STOP của chính lõi còn trong bộ lọc không đặt lại BUSY (sửa lỗi B11). `sta_det`/`sto_det` = 0 khi `mute_q ≠ 0`.
- `owner`: đặt ở cuối STA_HOLD_STA; xóa khi `sto_det` trong STO_BUF, khi `al`, khi `ena = 0`, reset.

### 5.4 Phân xử

| Mã | Nơi phát hiện | Điều kiện trong RTL |
|---|---|---|
| A1 | BIT_HIGH1, cuối 1u | `chk_q & din_q & ~sda_f` |
| A2 | STA_SETUP, cuối 3u | `~sda_f` |
| A3 | STO_BUF, cuối 3u | `owner & ~sto_det` (STOP của chính lõi chưa được thấy) |
| A4 | regs (tại chấp nhận) + bit_ctrl IDLE khi nhận BC_START | regs: `sta & ~owner & busy`; bit_ctrl: `(busy \| sta_det) & ~owner` (B10) |
| A5 | mọi trạng thái | `sto_det & owner & ~in_stop` |
| A6 | mọi trạng thái | `sta_det & (owner \| sta_prep) & (state ≠ STA_HOLD_STA)` |

Khi `al` hoặc `ena = 0`: `state → IDLE`, `owner → 0`, `sda_oe → 0`; `scl_oe → 0` cùng cạnh nếu SDA không bị kéo, ngược lại giữ thêm một cạnh rồi IDLE (owner=0) thả SCL. Nhờ vậy `scl_oe` và `sda_oe` không bao giờ đổi trên cùng một cạnh (tính chất P1).

Các cửa sổ loại trừ dựa trên điều kiện `3u > L`: STOP/START của chính lõi xuất hiện ở bộ phát hiện sau L chu kỳ, luôn rơi trong STO_BUF/STA_HOLD_STA (3u). Với PRER ≥ FILTER_LEN + 2 thì `3u ≥ 3·(FILTER_LEN+3) > L`.

---

## 6. `i2c_byte_ctrl`

```mermaid
stateDiagram-v2
    [*] --> B_IDLE
    B_IDLE --> B_START: go & sta / BC_START
    B_IDLE --> B_WRITE: go & wr / BC_BIT(txd[7])
    B_IDLE --> B_READ: go & rd / BC_BIT(1)
    B_IDLE --> B_STOP: go & sto / BC_STOP
    B_START --> B_WRITE: bit_done / BC_BIT(sr[7])
    B_WRITE --> B_WRITE: bit_done & cnt≠0 / BC_BIT(sr[6]), dịch
    B_WRITE --> B_ACK: bit_done & cnt=0 / BC_BIT(1) (đọc ACK)
    B_READ --> B_READ: bit_done & cnt≠0 / dịch vào dout, BC_BIT(1)
    B_READ --> B_ACK: bit_done & cnt=0 / BC_BIT(ack), chk=1
    B_ACK --> B_STOP: bit_done & sto / BC_STOP
    B_ACK --> B_IDLE: bit_done & !sto / done
    B_STOP --> B_IDLE: bit_done / done
```

Mọi trạng thái về `B_IDLE` khi `bit_al` hoặc `ena = 0` (không phát `done`). Các nhánh phòng thủ (ví dụ B_START với rd hoặc chỉ sto) tồn tại trong RTL nhưng không đến được vì regs đã chặn tổ hợp lệnh không hợp lệ.

| Lệnh CMD | Chuỗi lệnh cấp bit |
|---|---|
| STA\|WR | START, 8×BIT(d, chk=1), BIT(1, chk=0) |
| STA\|WR\|STO | START, 8×BIT(d, chk=1), BIT(1), STOP |
| WR | 8×BIT(d, chk=1), BIT(1) |
| WR\|STO | 8×BIT(d, chk=1), BIT(1), STOP |
| RD | 8×BIT(1, chk=0), BIT(ack, chk=1) |
| RD\|STO | 8×BIT(1, chk=0), BIT(ack, chk=1), STOP |
| STO | STOP |

---

## 7. `i2c_regs_apb`

- Giải mã `aidx = PADDR[4:2]`; `wr_en = PSEL & PENABLE & PWRITE`.
- Tổ hợp hợp lệ: `valid = (wr & ~rd & (sta | owner)) | (rd & ~wr & ~sta & owner) | (sto & ~sta & ~rd & ~wr & owner)`.
- `accept = wr_en & (aidx==CMD) & (sta|sto|rd|wr) & ctrl_en & ~tip & valid`; `a4_lost = accept & sta & ~owner & busy`; `start_go = accept & ~a4_lost`.
- Cập nhật cờ (tại cạnh lên PCLK):

| Thanh ghi | Phương trình |
|---|---|
| `tip` | `start_go ? 1 : (done \| al_evt \| ~ctrl_en) ? 0 : tip` |
| `al` | `(al_c \| a4_lost) ? 1 : accept ? 0 : al` |
| `if` | `(done_c \| al_c \| a4_lost) ? 1 : iack ? 0 : if` |
| `rxack` | `(done_c & cmd_wr) ? rxack_in : rxack` |
| `rxr` | `(done_c & cmd_rd) ? rxd_in : rxr` |

với `done_c = done & ctrl_en`, `al_c = al_evt & ctrl_en`: sự kiện tới sau cạnh xóa EN thuộc về lệnh đã bị hủy (sửa lỗi B09).
| `prer` | ghi khi `~ctrl_en` |
| `cmd_*`, `cmd_txd`, `go` | chốt khi `start_go` |

- `PRDATA` là mux tổ hợp, bằng 0 khi không đọc; `irq = if & ien`.

---

## 8. Độ trễ và hằng số định thời đã chốt

Ký hiệu: E = cạnh PCLK kết thúc chu kỳ access APB; X = cạnh mà bit_ctrl phát `done`/`al`.

| Sự kiện | Độ trễ |
|---|---|
| CMD được chấp nhận → TIP = 1 | tại E |
| → byte_ctrl rời IDLE, phát `bit_valid` | E+1 |
| → bit_ctrl vào trạng thái đầu tiên (STA_HOLD / BIT_HOLD / STO_HOLD) | E+2 |
| bit_ctrl xong một bit (`done`, kéo SCL) → bit_ctrl bắt đầu bit kế | X+2 → **c = 2** |
| bit_ctrl xong bit cuối → byte_ctrl `done` → TIP=0, IF=1, RxACK/RXR | X+1 → X+2 |
| bit_ctrl `al` (thả SDA) → STATUS.AL=1, IF=1, TIP=0 | X → X+1 |
| CTRL.EN ghi 0 tại E → sda_oe=0, owner=0, BUSY=0, TIP=0 | E+1 (scl_oe: E+1 hoặc E+2) |
| SCL trên bus lên 1 tại Y → FSM bắt đầu đếm pha cao | Y+L, **L = FILTER_LEN + 3 = 10** |
| Cạnh SDA trên bus (START/STOP) → BUSY cập nhật | L chu kỳ |
| Nhả reset → bộ phát hiện START/STOP hoạt động | FILTER_LEN + 3 chu kỳ |

Từ đó, ở cấu hình mặc định (u tính bằng chu kỳ PCLK):

| Thông số | Công thức (chu kỳ) | PRER = 199 (u = 200) | PRER = 49 (u = 50) |
|---|---|---|---|
| Chu kỳ SCL trong một lệnh | 5u + L + c | 1012 (10,12 µs → 98,81 kHz) | 262 (2,62 µs → 381,7 kHz) |
| tLOW (trong lệnh, trước Sr, trước P) | 3u + c | 602 | 152 |
| tHIGH | 2u + L | 410 | 110 |
| tHD;DAT = tVD;DAT | u + c | 202 | 52 |
| tSU;DAT | 2u | 400 | 100 |
| tSU;STA (Sr), tSU;STO | 3u + L | 610 | 160 |
| tHD;STA | 3u | 600 | 150 |
| STOP → lệnh xong (tBUF tối thiểu của lõi) | 3u | 600 | 150 |
| CMD STA từ IDLE → SDA xuống (START) | 2 + 6u + 1 | 1203 | 303 |

---

## 9. Kiểm chứng kiến trúc ở mức unit test (Giai đoạn 3)

| Unit test | Đã kiểm | Kết quả (Icarus 14, log trong `sim/out/unit/`) |
|---|---|---|
| `tb_i2c_sync_filter` | reset, loại/qua xung 1…9 chu kỳ, 50/55/80 ns, trễ 9 chu kỳ, `settled` | xem `05_results.md` |
| `tb_i2c_bit_ctrl` | tHD;STA, tLOW = 3u+K, tHIGH = 2u+L, tHD;DAT, tSU;DAT, tSU;STA, tSU;STO, tBUF, stretching, A1–A6, hủy EN, reset khi SDA thấp | xem `05_results.md` |
| `tb_i2c_byte_ctrl` | chuỗi bit của mọi loại lệnh, c = 2, ACK/NACK, AL ở bit dữ liệu và bit NACK, hủy EN | xem `05_results.md` |
| `tb_i2c_regs_apb` | reset, RW, khóa PRER, ma trận 60 tổ hợp lệnh, A4, ưu tiên cùng chu kỳ, irq | xem `05_results.md` |
| `tb_i2c_master_top` | trình tự lập trình mục 13 với slave EEPROM, wrapper tri-state, NACK địa chỉ | xem `05_results.md` |
| `tb/unit/review/*` | 8 kịch bản quét thời điểm tái hiện lỗi B08–B11 (từ review RTL) | xem `05_results.md` |

---

## 10. Dạng sóng dự kiến (WaveDrom)

Mỗi ô (slot) tương ứng một nửa bit: ô chẵn là pha SCL thấp (SDA được phép đổi), ô lẻ là pha SCL cao. Thời lượng thật:
pha thấp 3u + c, pha cao 2u + L (mục 8).

### 10.1 Giao dịch ghi 1 byte: `S | 0x50+W | A | 0xA5 | A | P`
Phần mềm: `TXR=0xA0; CMD=STA|WR (0x90)` → chờ TIP=0 → `TXR=0xA5; CMD=WR|STO (0x50)` → chờ TIP=0.

```json
{ "signal": [
  { "name": "SCL", "wave": "11010101010101010101010101010101010101011" },
  { "name": "SDA", "wave": "10=.=.=.=.=.=.=.=.=.=.=.=.=.=.=.=.=.=.001",
    "data": ["A6=1","A5=0","A4=1","A3=0","A2=0","A1=0","A0=0","W=0","ACK","D7=1","D6=0","D5=1","D4=0","D3=0","D2=1","D1=0","D0=1","ACK"] },
  { "name": "lái SDA", "wave": "x2.......................................",
    "data": ["master (A6..W, D7..D0, S, P); slave kéo SDA ở 2 bit ACK"] },
  { "name": "lệnh", "wave": "3.................4......................",
    "data": ["CMD = STA|WR (TXR = 0xA0)", "CMD = WR|STO (TXR = 0xA5)"] },
  { "name": "TIP", "wave": "1................01.....................0" },
  { "name": "IF",  "wave": "0................10.....................1" }
],
  "head": { "text": "Ghi 1 byte: START, địa chỉ 0x50 + W, dữ liệu 0xA5, STOP" },
  "foot": { "text": "Mỗi ô = nửa bit; pha thấp 3u+c, pha cao 2u+L. Phần mềm xóa IF bằng IACK giữa hai lệnh." }
}
```

### 10.2 Giao dịch đọc 1 byte (current-address read): `S | 0x50+R | A | D | NACK | P`
Phần mềm: `TXR=0xA1; CMD=STA|WR (0x90)` → chờ → `CMD=RD|ACK|STO (0x68)` → chờ → đọc RXR.

```json
{ "signal": [
  { "name": "SCL", "wave": "11010101010101010101010101010101010101011" },
  { "name": "SDA", "wave": "10=.=.=.=.=.=.=.=.=.=.=.=.=.=.=.=.=.=.001",
    "data": ["A6=1","A5=0","A4=1","A3=0","A2=0","A1=0","A0=0","R=1","ACK","D7","D6","D5","D4","D3","D2","D1","D0","NACK"] },
  { "name": "lái SDA", "wave": "x2.................3................2....",
    "data": ["master: S + địa chỉ, slave ACK", "slave: 8 bit dữ liệu", "master: NACK, P"] },
  { "name": "lệnh", "wave": "3.................4......................",
    "data": ["CMD = STA|WR (TXR = 0xA1)", "CMD = RD|ACK|STO (0x68)"] },
  { "name": "TIP", "wave": "1................01.....................0" },
  { "name": "RXR", "wave": "x......................................=.",
    "data": ["D"] }
],
  "head": { "text": "Đọc 1 byte: START, địa chỉ 0x50 + R, slave gửi D, master NACK, STOP" }
}
```

Đọc theo thanh ghi (random read) dùng repeated START: `S | 0x50+W | A | ptr | A | Sr | 0x50+R | A | D0 | A | … | Dn | NACK | P`
(trình tự phần mềm ở mục 13 của đặc tả).

### 10.3 Chi tiết một bit và repeated START (đơn vị u)
Mỗi ô = 1u (bỏ qua c và L để dễ đọc).

```json
{ "signal": [
  { "name": "SCL", "wave": "0..1.0..1.0..1..0", "node": "a..b.c..d.e..f..g" },
  { "name": "SDA", "wave": "x=..x.1...1..0..x", "data": ["bit"], "node": ".h...........i..." },
  { "name": "pha", "wave": "2..3.4..5.6..7..8",
    "data": ["hold 1u + setup 2u", "cao 2u", "STA_HOLD 1u + REL_SDA 2u", "SETUP 3u (tSU;STA)", "STA_HOLD_STA 3u (tHD;STA)", "", "bit kế"] }
],
  "edge": ["a~b tLOW = 3u", "b~c tHIGH = 2u", "c~d tLOW = 3u (trước Sr)", "d~i tSU;STA = 3u", "i~f tHD;STA = 3u"],
  "head": { "text": "Bit dữ liệu (3u thấp / 2u cao) rồi repeated START" }
}
```

---

## 11. Lựa chọn thiết kế và lý do

| Lựa chọn | Lý do |
|---|---|
| Chia SCL 3u thấp / 2u cao | Thỏa tLOW (Fm) và tHIGH (Sm) với cùng công thức prescaler `f_clk/(5·f_SCL) − 1` |
| Đếm pha cao từ khi *thấy* SCL cao | Hỗ trợ clock stretching không giới hạn; tần số thực luôn ≤ danh định |
| Bộ định thời nạp N·u − 1 thay vì đếm tick | Một bộ đếm 18 bit duy nhất, không cần bộ đếm số "tick" riêng |
| Kiểm tra tổ hợp lệnh ở regs | Lệnh không hợp lệ không bao giờ tới byte_ctrl; FSM byte đơn giản |
| A4 xét tại chấp nhận (regs) + dự phòng ở bit_ctrl | TIP không lên 1 với lệnh A4; vẫn bắt được trường hợp BUSY lên ngay sau chấp nhận |
| owner nằm ở bit_ctrl | bit_ctrl là nơi biết chính xác thời điểm START/STOP của lõi hoàn tất và thời điểm thấy STOP trên bus |
| Thả SDA trước, SCL sau khi hủy/AL | Không tạo START/STOP giả; giữ tính chất P1 cho assertion |
| Khóa bộ phát hiện bằng `settled` | Reset giữa giao dịch không sinh BUSY giả |
| `done` chỉ cho kết thúc bình thường; AL là đường riêng | RxACK/RXR chỉ cập nhật khi lệnh thành công (spec C6) |
