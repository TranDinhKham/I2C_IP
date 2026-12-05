# Kiểm chứng bằng SystemVerilog Assertions (SVA)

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
| Icarus Verilog | `sim\run_sim.bat` (đã bật sẵn `-DI2C_ASSERT`) | Kiểm tra assertion trong lúc chạy 21 nhóm test T1–T21 |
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

Lượt hồi quy cuối X016 (05/12/2026), log trong `evidence/`, xem [chỉ mục minh chứng](../evidence/README.md):

| Testbench | Kết quả |
|---|---|
| `tb_i2c_master`, seed 1 / 42 / 2026 | ALL TESTS PASSED: **2067 / 2060 / 2054 phép kiểm**, 21 nhóm T1–T21, mỗi seed 148 giao dịch; **0 vi phạm assertion** ([seed 1](../evidence/X016-final-20261205-150222-ip-seed-1.log)) |
| `tb_basys3_top` (Icarus) | BOARD TEST PASSED: **10 phép kiểm**, 4 nhóm B1–B4; **0 vi phạm assertion** ([log](../evidence/X016-final-20261205-150222-board.log)) |
| `tb_board_xsim` (Vivado XSim) | 17 phép kiểm, 3 giao dịch PASS; SVA 0 |
| Probe tham số, clock stretching, reset | PASS, SVA 0 |

Đây là số phép kiểm, không phải số giao dịch. Testbench dùng `$fatal(1, ...)` khi có lỗi hoặc timeout và `run_sim.bat` trả 1 khi mô phỏng lỗi; dù vậy không kết luận PASS chỉ từ mã thoát mà phải thấy dòng `ALL TESTS PASSED` / `BOARD TEST PASSED`.

**Lịch sử số phép kiểm:** bản đầu có 146 phép kiểm IP; sau khi thêm kiểm số byte/NACK cho các lần đọc là 214; sau T16 (ghi rồi đọc lại 255 byte) là 733; sau T17–T21 và monitor timing M1 là con số ở bảng trên. Log của các mốc cũ không nằm trong gói nộp.

### 4.2 Chứng minh hình thức (Yosys, SAT k-induction)

Trong cấu hình QDIV=2 của script và với reset ở bước đầu, Yosys để **tự do** các ngõ vào còn lại: `start`, `rw`, địa chỉ, `nbytes`, `wdata`, `rst_n`, và cả SCL/SDA từ phía slave (ACK/NACK bất kỳ, clock stretching bất kỳ). Sau đó nó chứng minh 15 assertion **luôn đúng ở mọi trạng thái đạt được**.

| Cấu hình | Kết quả (lượt X016) |
|---|---|
| QDIV = 1 (`SYS_CLK_HZ = 4`, `I2C_HZ = 1`) | Induction step proven: **SUCCESS** ở độ dài 23 ([log](../evidence/X016-final-20261205-150222-formal-q1.log)) |
| QDIV = 2 (`SYS_CLK_HZ = 8`, `I2C_HZ = 1`), cấu hình trong `i2c_formal.ys` | Induction step proven: **SUCCESS** ở độ dài 30 ([log](../evidence/X016-final-20261205-150222-formal-q2.log)) |
| QDIV = 250 (100 MHz / 100 kHz) | Lượt thử trên phiên bản RTL trước: base case tới 40 chu kỳ, induction chưa xong trong 40 bước. Chưa chạy lại |

**Phạm vi:** chứng minh ở QDIV nhỏ chỉ áp dụng cho đúng mô hình tham số đã chạy. QDIV thay đổi tương tác divider, tick và độ trễ đồng bộ; lần sửa RTL ngày 04/12/2026 đã phát hiện một lỗi clock stretching ở QDIV1 mà bộ A1–A15 không bắt. Không dùng cấu trúc FSM giống nhau để suy ra proof cho QDIV250. Lượt QDIV250 chỉ chưa hoàn tất quy nạp trong giới hạn đã đặt, không phải một phản ví dụ chức năng.

## 5. Kiểm tra lại chính các assertion (cài lỗi)

Cố tình cài lỗi vào bản sao RTL rồi xem assertion có bắt được không. Bảng dưới là các lần thử trên phiên bản RTL trước (146 và 733 phép kiểm); bản RTL lỗi và log của các lần thử này không nằm trong gói nộp. Minh chứng cài lỗi của bản hiện tại là các negative control `X016-final-…-negative-*` và các mutant `C003-mutants-*`, mô tả trong [chỉ mục minh chứng](../evidence/README.md).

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

### 5.1 Ví dụ ACK byte cuối

Lỗi có điều kiện ở bản sao chỉ sửa một dòng: `sda_oe_r <= (addr_r == 7'h54 && reg_r == 8'h10) ? 1'b1 : ~last_byte;`, chỉ kích hoạt ở T9.

- Testbench cũ (146 phép kiểm): mọi kiểm chức năng vẫn qua, chỉ có A13 và phép kiểm tổng SVA làm kết quả FAILED 1/146.
- Testbench mới (733 phép kiểm): phép kiểm `T9: master phai NACK byte cuoi` báo lỗi ngay, cộng tổng SVA thành FAILED 2/733, `vvp` trả 1.

Ví dụ này là lý do testbench được bổ sung phép kiểm trực tiếp, không chỉ dựa vào assertion.

## 6. Giới hạn

- Assertion chỉ kiểm tra những gì nó mô tả. Các thông số thời gian (tLOW, tHIGH, …) vẫn do monitor trong testbench đo.
- Chứng minh hình thức chỉ xét thuộc tính an toàn (safety: "điều xấu không bao giờ xảy ra"). Chưa có thuộc tính liveness ("giao dịch chắc chắn sẽ kết thúc"). Liveness cũng không đúng tuyệt đối, vì slave có thể giữ SCL mãi mãi.
- Chứng minh dùng QDIV nhỏ (xem mục 4.2).


## 7. Kiểm chứng bổ sung T17–T20

Phần này phân biệt hồi quy nguồn chính, negative control trên bản sao và chứng minh 15 thuộc tính. T17 kiểm ma trận dữ liệu/độ dài; T18 NACK byte thanh ghi; T19 NACK địa chỉ đọc sau repeated START; T20 SCL thấp hữu hạn trước START. `check` nhận `logic` và chỉ đạt khi `cond === 1'b1`; tín hiệu NACK trong task cũng giữ bốn trạng thái, mô hình slave lấy trực tiếp SDA thay vì biến X/Z thành 1. Probe dữ liệu dùng case equality so với dữ liệu kỳ vọng đã biết. Negative controls đảo bit rdata, ép X và ép Z phải trả mã khác 0; SVA bằng 0 ở các bản lỗi dữ liệu không có nghĩa scoreboard đạt.

A1–A15 kiểm safety về trạng thái, driver, bắt tay và thứ tự; không so rdata với payload slave, không đo timing analog, không chứng minh giao dịch kết thúc khi slave giữ SCL vô hạn. Probe stretching mới kích hoạt từ cạnh bus, không dựa vào state/phase của DUT để tự chứng minh cùng một cách viết logic. Mỗi lần giữ SCL có cửa sổ quan sát 2 ms sau `10*QDIV+10` chu kỳ ổn định; tổng thời gian giữ lớn hơn 2 ms. Sau khi thả phải phục hồi đúng hai byte, NACK cuối và STOP. Đây là phép thử hữu hạn, không phải proof liveness.
