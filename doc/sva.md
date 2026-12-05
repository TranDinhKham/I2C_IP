# Kiểm chứng bằng SystemVerilog Assertions (SVA)

> **Vivado nguồn hiện tại — X009, 04/12/2026:** Đã build đúng RTL SHA256 `f7b87e1f2a0895a5e3f800bac042dbb6dd7804eefcb7e49b5656235f5a25ce74`, mã 0; IP OOC **89 LUT/76 FF**, top routed **93 LUT/85 FF**, WNS **+5,262 ns**, WHS **+0,174 ns**, TNS/THS **0**, DRC/methodology **0**. [Report, artifact và phạm vi timing](../evidence/X009-review.md), [summary/hash](../evidence/X009-summary.json). Kết quả timing vẫn theo XDC hiện tại với I/O false path; chưa có số đo board hoặc XSim sau route.

> **Nguồn X007:** RTL chính đã sửa stretching QDIV1. Các kết quả ở mục 4 dưới đây ghi lịch sử T005/T009; xem [hồ sơ X007](../evidence/X007-review.md) cho lệnh, hash và lượt formal/mô phỏng mới.

## 1. Ý tưởng

Testbench (`tb_i2c_master.sv`) kiểm tra dữ liệu cuối, số lần bắt tay, START/STOP và timing trên bus. Từ T005, mỗi lần đọc thành công còn đối chiếu số byte do slave đếm từ SCL/SDA và bit ACK/NACK cuối do slave lấy mẫu; không chỉ dựa vào `rdata_valid` của DUT.

Assertion kiểm tra **quy tắc** ở **mọi chu kỳ clock** bên trong IP, ví dụ "SDA không bao giờ được đổi khi SCL đang ở mức cao". Một lỗi có thể cho ra kết quả cuối vẫn đúng nhưng vi phạm giao thức. Phép kiểm kết quả cuối có thể bỏ sót lỗi giao thức; assertion bổ sung việc kiểm tra trạng thái nội bộ ở từng chu kỳ. Phép kiểm ACK/NACK trên bus của T005 cung cấp thêm một nguồn đối chiếu độc lập với checker bên trong DUT.

Bộ assertion nằm trong [`rtl/i2c_master_sva.sv`](../rtl/i2c_master_sva.sv) và được gắn vào IP khi định nghĩa macro `I2C_ASSERT`:

```verilog
`ifdef I2C_ASSERT
    i2c_master_sva u_sva ( .clk(clk), .state(state), .scl_oe(scl_oe_r), ... );
`endif
```

Khi tổng hợp lên FPGA, macro này không được định nghĩa, nên checker **không tốn tài nguyên** nào.

Cùng một file assertion được dùng cho 3 việc:

| Công cụ | Cách dùng | Ý nghĩa |
|---|---|---|
| Icarus Verilog | `sim\run_sim.bat` (đã bật sẵn `-DI2C_ASSERT`) | Kiểm tra assertion trong lúc chạy 16 nhóm test |
| Yosys (formal) | `yowasp-yosys -s formal/i2c_formal.ys` | **Chứng minh** các assertion an toàn trong cấu hình QDIV=2 của script, với các đầu vào tự do |
| Vivado xsim | Thêm define `I2C_ASSERT` khi mô phỏng | Chưa chạy XSim trong bộ minh chứng hiện tại |

## 2. Danh sách 15 assertion

| # | Thuộc tính | Lỗi mà nó bắt |
|---|---|---|
| A1 | `state` luôn là mã trạng thái hợp lệ | FSM nhảy vào trạng thái không tồn tại |
| A2 | `busy == (state != IDLE)` | Báo bận sai |
| A3 | Ở IDLE, master thả cả SCL và SDA | Bus bị giữ khi rảnh |
| A4 | Đang giao dịch thì `byte_cnt != 0` | Lỗi khi `nbytes = 0` |
| A5 | **SDA chỉ đổi khi SCL thấp, trừ START/STOP** | Vi phạm quy tắc cơ bản nhất của I2C |
| A6 | START: SDA kéo xuống khi SCL đang ở mức 1 | START sai thứ tự |
| A7 | STOP: SDA được thả khi SCL đang ở mức 1 | STOP sai thứ tự |
| A8 | `done` là xung 1 chu kỳ, chỉ xuất hiện ngay sau STOP | `done` kéo dài hoặc sai thời điểm |
| A9 | Đang giao dịch thì địa chỉ, `rw`, thanh ghi không đổi | `start` lúc đang bận làm hỏng giao dịch |
| A10 | NACK ở byte địa chỉ thì về STOP; ACK thì đi tiếp WRITE/READ | Xử lý ACK/NACK sai |
| A11 | NACK ở byte ghi thì master dừng (STOP) | Master phớt lờ NACK, ghi tiếp |
| A12 | `rdata_valid` chỉ bật khi vừa đọc xong 8 bit | Báo dữ liệu sai thời điểm |
| A13 | Khi đọc: còn byte thì ACK, byte cuối thì NACK | Slave không biết lúc nào dừng gửi |
| A14 | `wdata_taken` chỉ bật lúc bắt đầu giao dịch hoặc bắt đầu một byte ghi | Lấy thừa hoặc thiếu dữ liệu ghi |
| A15 | Repeated START chỉ xảy ra sau byte thanh ghi của giao dịch đọc | Sr sai thời điểm |

## 3. Vì sao dùng immediate assertion

SVA có hai loại:

- **Concurrent assertion** (`assert property`): viết ngắn gọn bằng các toán tử như `|->`, `|=>`, `##1`, `$past`. Tuy nhiên Icarus và Yosys bản mã nguồn mở **chưa hỗ trợ** loại này. Đã thử thực tế, cả hai đều báo lỗi cú pháp.
- **Immediate assertion** (`assert (expr) else ...`) đặt trong `always @(posedge clk)`: cả 3 công cụ đều chạy được.

Vì vậy checker dùng immediate assertion. Giá trị ở chu kỳ trước được lưu bằng thanh ghi `*_q`, thay cho `$past()`. Hai cách viết có ý nghĩa như nhau.

Ví dụ A8, viết bằng concurrent assertion (chạy được trên Vivado/Questa):

```systemverilog
property p_done_after_stop;
    @(posedge clk) disable iff (!rst_n)
    done |-> $past(state) == S_STOP && state == S_IDLE ##1 !done;
endproperty
A8: assert property (p_done_after_stop);
```

Cách viết trong `i2c_master_sva.sv`:

```systemverilog
always @(posedge clk)
    if (rst_n && past_valid)
        assert (!done || (!done_q && state_q == S_STOP && state == S_IDLE))
        else $error("A8: ...");
```

## 4. Kết quả

### 4.1 Mô phỏng

> Bảng dưới là mốc lịch sử T005 (nguồn trước X007). Kết quả hiện tại X016: SVA 0 vi phạm trong mọi lượt nguồn đúng (IP ba seed, board Icarus, board XSim, probe); formal QDIV1/2 SUCCESS ở độ dài 23/30 ([Q1](../evidence/X016-final-20261204-234347-formal-q1.log), [Q2](../evidence/X016-final-20261204-234347-formal-q2.log)). Chi tiết ở [báo cáo](bao_cao_do_an.md) mục 5.4.

| Testbench | Kết quả |
|---|---|
| `tb_i2c_master` | ALL TESTS PASSED (**733 phép kiểm**, 16 nhóm T1–T16), **0 lần vi phạm assertion** — [log T005](../evidence/T005-ip.log) |
| `tb_basys3_top` | BOARD TEST PASSED (**10 phép kiểm**, 4 nhóm B1–B4), **0 lần vi phạm assertion** — [log T005](../evidence/T005-board.log) |

Baseline trước T005 là 146 phép kiểm IP và 10 phép kiểm board, được chạy lại trong [log IP T001](../evidence/T001-ip-baseline.log) và [log board T001](../evidence/T001-board-baseline.log). Sau bước thêm kiểm số byte/NACK cho các lần đọc tới ba slave, IP đạt 214 phép kiểm ([log bước 1](../evidence/T005-step1-read-checks.log)); sau T16 đạt 733 phép kiểm. Đây là số phép kiểm, không phải số giao dịch.

T16 ghi rồi đọc lại 255 byte từ EEPROM 0x00 bằng mẫu `i ^ 8'h5A`. Test kiểm toàn bộ bộ nhớ đã ghi và toàn bộ dữ liệu đọc, đủ 255 lần `wdata_taken`, 255 lần `rdata_valid`, 255 byte do slave đếm khi đọc, cùng NACK cuối. Khi ghi, slave nhận 256 byte gồm một byte con trỏ và 255 byte dữ liệu; byte 0xFF được so với giá trị ngay trước T16 để tránh phụ thuộc địa chỉ ngẫu nhiên của T13; trong lần chạy đã lưu, giá trị đó giữ nguyên 0x00. Byte đầu/cuối là 0x5A/0xA4. Log IP T005 ghi đủ các số này; watchdog IP được nâng từ 100 ms lên 300 ms.

Hai lần chạy đúng đều trả mã 0. Testbench dùng `$fatal(1, ...)` khi có lỗi hoặc timeout; `run_sim.bat` kiểm mã trả về của `vvp` và trả 1 khi mô phỏng lỗi. Mã thoát thực đo và các lần cài lỗi nằm trong [validation log](../evidence/T005-validation.log); không suy luận PASS chỉ từ mã thoát.

### 4.2 Chứng minh hình thức (Yosys, SAT k-induction)

Trong cấu hình QDIV=2 của script và với reset ở bước đầu, Yosys để **tự do** các ngõ vào còn lại: `start`, `rw`, địa chỉ, `nbytes`, `wdata`, `rst_n`, và cả SCL/SDA từ phía slave (ACK/NACK bất kỳ, clock stretching bất kỳ). Sau đó nó chứng minh 15 assertion **luôn đúng ở mọi trạng thái đạt được**.

| Cấu hình | Kết quả |
|---|---|
| QDIV = 1 (`SYS_CLK_HZ = 4`, `I2C_HZ = 1`) | Số liệu lịch sử, chưa lặp lại ở T009/X004: induction **SUCCESS** (độ dài 13), khoảng 3 giây |
| QDIV = 2 (`SYS_CLK_HZ = 8`, `I2C_HZ = 1`), dùng trong `i2c_formal.ys` | T009 đã chạy lại: Induction step proven: **SUCCESS** (độ dài 20), mã thoát 0 — [log](../evidence/T009-formal.log), [Yosys 0.71](../evidence/T009-yosys-version.log) |
| QDIV = 250 (100 MHz / 100 kHz) | Số liệu lịch sử, chưa lặp lại ở T009/X004: base case tới 40 chu kỳ, induction chưa xong trong 40 bước |

**Phạm vi:** chứng minh ở QDIV nhỏ chỉ áp dụng cho đúng mô hình tham số đã chạy. QDIV thay đổi tương tác divider, tick và độ trễ đồng bộ; X007 phát hiện chính một lỗi stretching QDIV1 mà bộ A1–A15 không bắt. Không dùng cấu trúc FSM giống nhau để suy ra proof cho QDIV250. Lượt QDIV250 lịch sử chỉ chưa hoàn tất quy nạp trong giới hạn đã đặt, không phải một phản ví dụ chức năng.

## 5. Kiểm tra lại chính các assertion (cài lỗi)

Cố tình cài lỗi vào bản sao RTL rồi xem assertion có bắt được không. Cột mô phỏng và cột formal là hai loại bằng chứng riêng; hai biến thể ACK byte cuối của T005 mới được chạy bằng Icarus, chưa có log formal trên RTL lỗi:

| Lỗi cài vào | Mô phỏng: assertion báo | Mô phỏng: testbench | Formal (Yosys) |
|---|---|---|---|
| Đảo thứ tự START (kéo SCL trước SDA) | A5, A6 | FAILED 129/146 | Tìm ra phản ví dụ ở bước 6 |
| Bỏ qua NACK của byte ghi | A11 | FAILED 2/146 | Tìm ra phản ví dụ (cần khoảng 80 bước, khoảng 3 phút) |
| Luôn NACK khi đọc | A13 | FAILED 36/146 | – |
| Bỏ xử lý `nbytes = 0` | A4 | FAILED 2/146 | – |
| **`done` kéo dài nhiều chu kỳ** | **A8** | **Chỉ fail nhờ assertion**, các kiểm tra chức năng đều qua | – |
| ACK cả byte cuối, chỉ tại lần đọc EEPROM 0x54 / thanh ghi 0x10 (T9) | A13: 1 vi phạm | Cũ: FAILED 1/146, chỉ do tổng SVA; mới: FAILED 2/733, thêm lỗi trực tiếp `T9: master phai NACK byte cuoi` | Chưa chạy formal cho biến thể lỗi này; mô phỏng xem 5.1 |
| Luôn ACK cả byte cuối, áp dụng mọi lần đọc | A13 | Bản mới trả mã 1, FAILED 109/733; lỗi đầu tiên ở T2, T9 có cả lỗi NACK cuối lẫn lỗi dữ liệu | Chưa chạy formal cho biến thể lỗi này; mô phỏng xem 5.1 |

Dòng lỗi `done` kéo dài cho thấy giá trị của assertion. Lỗi `done` không làm sai dữ liệu nên testbench chức năng không phát hiện được, nhưng một khối điều khiển dùng `done` để đếm số giao dịch sẽ đếm sai. Chỉ A8 bắt được lỗi này.

### 5.1 Minh chứng trước/sau cho ACK byte cuối (T005)

Các hàng cài lỗi có số 146 ở phía trên là kết quả cũ, chưa chạy lại các biến thể đó trong T005. Hai biến thể ACK byte cuối bên dưới đã được chạy trong T005; toàn bộ bản lỗi nằm trong `evidence/fault/`, RTL nguồn được giữ nguyên.

- [Bản cũ + lỗi chỉ tại T9](../evidence/T005-fault-t9-old.log): không có lỗi kiểm chức năng ở T9; toàn bộ dữ liệu và các kiểm chức năng cũ vẫn qua, chỉ có A13 và phép kiểm tổng vi phạm SVA làm tổng kết FAILED 1/146. `vvp` vẫn trả 0 vì bản cũ kết thúc bằng `$finish`.
- [Bản mới + cùng lỗi chỉ tại T9](../evidence/T005-fault-t9-new.log): slave đã gửi đúng 8 byte nhưng lấy mẫu `master_ack=0` ở byte cuối. Phép kiểm mới báo ngay `T9: master phai NACK byte cuoi`; cộng với tổng SVA thành FAILED 2/733. `vvp` trả 1.
- Lỗi có điều kiện ở bản sao chỉ sửa một dòng: `sda_oe_r <= (addr_r == 7'h54 && reg_r == 8'h10) ? 1'b1 : ~last_byte;`. Điều kiện này chỉ kích hoạt T9 trong chuỗi kích thích đã chạy, để tránh lỗi dây chuyền từ các ca trước. T10/T11/T13 và T16 không có lỗi chức năng trong lần thử này.
- Khi đổi đúng một dòng thành `sda_oe_r <= 1'b1;` cho mọi lần đọc, các ca trước làm hỏng bus và dữ liệu của các ca sau. [Bản cũ, lỗi toàn cục](../evidence/T005-fault-ack-last-old.log) vì vậy có cả lỗi dữ liệu ở T9; không thể dùng lần chạy này để nói T9 cũ vẫn đạt. [Bản mới, lỗi toàn cục](../evidence/T005-fault-ack-last.log) vẫn có lỗi trực tiếp tại phép kiểm NACK mới và `VVP_EXIT=1`.

Đã thử cả nhánh lỗi của batch runner bằng một cây nguồn sao chép tối thiểu có RTL lỗi: [runner IP](../evidence/T005-runner-fail-ip.log), [runner board](../evidence/T005-runner-fail-board.log). Cả hai in `MO PHONG FAILED`, trả mã 1. Các bản sao rút ngắn timeout cũng trả 1 ở [watchdog IP](../evidence/T005-ip-timeout.log), [watchdog board](../evidence/T005-board-timeout.log), và [chờ LED done](../evidence/T005-board-wait-timeout.log). Đây là lỗi chủ ý dùng để kiểm cơ chế báo lỗi; không phải kết quả hồi quy của RTL đúng.

Có thể chạy lại nhóm kiểm mã thoát từ thư mục gốc IP bằng PowerShell:

```powershell
.\evidence\fault\T005-check-exits.ps1
```

Script tạo/chạy các bản sao trong `evidence/fault/`; các testbench vẫn ghi VCD vào `sim/sim_out/`, nên không chạy song song với lượt khác. Các tệp nguồn, bản sao dùng để thử batch runner, log lệnh biên dịch và mã thoát được giữ lại để đối chiếu.

## 6. Giới hạn

- Assertion chỉ kiểm tra những gì nó mô tả. Các thông số thời gian (tLOW, tHIGH, …) vẫn do monitor trong testbench đo.
- Chứng minh hình thức chỉ xét thuộc tính an toàn (safety: "điều xấu không bao giờ xảy ra"). Chưa có thuộc tính liveness ("giao dịch chắc chắn sẽ kết thúc"). Liveness cũng không đúng tuyệt đối, vì slave có thể giữ SCL mãi mãi.
- Chứng minh dùng QDIV nhỏ (xem mục 4.2).


**Kết quả X007 (mốc lịch sử cùng RTL, trước M1/M2):** [seed 1](../evidence/X007-current-20261204-133723-ip-seed-1.log) T1–T20 đạt 2054 phép kiểm/146 giao dịch/34 ô ma trận; [seed 42](../evidence/X007-current-20261204-133723-ip-seed-42.log) và [seed 2026](../evidence/X007-current-20261204-133723-ip-seed-2026.log) T1–T16 đạt 742/736 phép kiểm, mỗi lượt 75 giao dịch. [Board](../evidence/X007-current-20261204-133723-board.log) đạt 10 phép kiểm. Các lượt đúng đều SVA 0, mã 0; [formal QDIV1](../evidence/X007-current-20261204-133723-formal-q1.log)/[QDIV2](../evidence/X007-current-20261204-133723-formal-q2.log) chứng minh 15 safety assertion ở induction length 23/30, mã 0. [Hồ sơ X007](../evidence/X007-review.md) tách probe/negative controls và phiên bản nguồn; task chờ review; [Vivado X009 trên cùng hash RTL đã đạt](../evidence/X009-review.md).

## 7. Kiểm chứng bổ sung X007

[Hồ sơ X007](../evidence/X007-review.md) phân biệt hồi quy nguồn chính, negative controls trên bản sao và proof 15 thuộc tính. T17 kiểm ma trận dữ liệu/độ dài; T18 NACK byte thanh ghi; T19 NACK địa chỉ đọc sau repeated START; T20 SCL thấp hữu hạn trước START. `check` nhận `logic` và chỉ đạt khi `cond === 1'b1`; tín hiệu NACK trong task cũng giữ bốn trạng thái, mô hình slave lấy trực tiếp SDA thay vì biến X/Z thành 1. Probe dữ liệu dùng case equality so với dữ liệu kỳ vọng đã biết. Negative controls đảo bit rdata, ép X và ép Z phải trả mã khác 0; SVA bằng 0 ở các bản lỗi dữ liệu không có nghĩa scoreboard đạt.

A1–A15 kiểm safety về trạng thái, driver, bắt tay và thứ tự; không so rdata với payload slave, không đo timing analog, không chứng minh giao dịch kết thúc khi slave giữ SCL vô hạn. Probe stretching mới kích hoạt từ cạnh bus, không dựa vào state/phase của DUT để tự chứng minh cùng một cách viết logic. Mỗi lần giữ SCL có cửa sổ quan sát 2 ms sau `10*QDIV+10` chu kỳ ổn định; tổng thời gian giữ lớn hơn 2 ms. Sau khi thả phải phục hồi đúng hai byte, NACK cuối và STOP. Đây là phép thử hữu hạn, không phải proof liveness.
