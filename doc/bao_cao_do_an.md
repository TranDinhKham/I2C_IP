# THIẾT KẾ VÀ KIỂM CHỨNG LÕI IP I2C MASTER TRÊN FPGA SỬ DỤNG VERILOG/SYSTEMVERILOG

> **Trạng thái nguồn cuối — 05/12/2026:** RTL SHA256 `f7b87e1f2a0895a5e3f800bac042dbb6dd7804eefcb7e49b5656235f5a25ce74`. Kiểm chứng cuối **X016** (review chéo đạt, C003): ba seed T1–T21 đạt 2067/2060/2054 phép kiểm, mỗi seed 148 giao dịch; timing bus đủ 11 phép kiểm; 16 negative control; board Icarus 10 và board XSim 17 phép kiểm; formal QDIV1/2 đạt; SVA 0 ([mục 5](#5-kiểm-chứng)). Vivado **X009** trên cùng RTL: IP OOC **89 LUT/76 FF**, top routed **93 LUT/85 FF**, WNS **+5,262 ns**, WHS **+0,174 ns**, DRC/methodology **0** ([mục 6](#6-tổng-hợp-và-timing)). Chưa có mô phỏng SDF sau route hoàn tất và không đo trên board thật.

> **Hai lõi:** lõi A (chương 3–6, Ngô Việt Hoàng) là lõi chính. Lõi B là lõi mở rộng APB3 của Trần Đình Khâm, trình bày ở [chương 7](#7-lõi-mở-rộng-apb3-phần-của-trần-đình-khâm). Nhóm đã chạy lại lõi B: T01–T19 đạt 19/19 trên RTL và netlist. Vivado OOC sau route cho 261 LUT / 135 FF, WNS +3,430 ns ở 100 MHz ([minh chứng](../loi_B_kiem_tra/README.md)).

**Môn:** Thiết kế vi mạch số và lõi IP  
**Nhóm 11:** Ngô Việt Hoàng – 23200086; Trần Đình Khâm – 23200044  
**Giảng viên hướng dẫn:** Bùi An Đông  
**Học kỳ:** HK1, năm học 2025–2026  
**Trường:** Trường Đại học Khoa học Tự nhiên, ĐHQG-HCM  
**Ngày cập nhật:** 05/12/2026  
**Trạng thái:** bản nộp.

> **Lịch sử phiên bản:** X007 (04/12) sửa `qtick` để FSM chờ SCL thấp cả khi QDIV=1 và thêm kiểm tham số (hồ sơ X007). X016 (04/12) bổ sung monitor timing dữ liệu M1 và ca T21, không đổi RTL ([hồ sơ X016](../evidence/X016-final-20261205-150222-summary.json)). Các số T001/T005/T009, hình T003/X004 và build T004 là mốc lịch sử của nguồn trước X007, chỉ được nhắc kèm nhãn "lịch sử".

## 1. Giới thiệu

### 1.1 Mục tiêu

Đề tài thiết kế một lõi IP I2C Master bằng Verilog, có thể tái sử dụng trong một hệ thống FPGA. Lõi nhận lệnh từ logic hệ thống, tạo giao dịch trên SCL/SDA và trả dữ liệu cùng trạng thái hoàn tất/lỗi. Phần kiểm chứng cần thể hiện được cả giao dịch thành công lẫn phản ứng trước NACK, clock stretching, yêu cầu khi bận và reset giữa giao dịch.

Phạm vi triển khai hiện tại là single master, địa chỉ 7 bit, Standard-mode mục tiêu 100 kHz với clock hệ thống 100 MHz. IP hỗ trợ ghi/đọc 1–255 byte, truy cập một byte địa chỉ thanh ghi, repeated START và clock stretching. Bản top Basys 3 giữ giao dịch trực tiếp một byte để làm demo hồi quy. Lõi A chưa tích hợp APB/AXI, địa chỉ 10 bit, arbitration hoặc bus recovery. Các hướng APB3, Fast-mode và phát hiện mất phân xử được lõi B hiện thực ([chương 7](#7-lõi-mở-rộng-apb3-phần-của-trần-đình-khâm)). Căn cứ: [đặc tả](spec.md), [RTL](../rtl/i2c_master.v), [top demo](../fpga/basys3_top.v).

### 1.2 Điều kiện thực hiện và mức minh chứng

Nhóm chưa có board Basys 3 để đo thực tế. Do đó báo cáo trình bày kết quả mô phỏng tự kiểm tra, assertion, các thử nghiệm cài lỗi, mô phỏng mức board và báo cáo tổng hợp. X009 đã chạy Vivado 2023.2 trên laptop cho đúng RTL hiện tại, hoàn tất place & route và tạo bitstream cho xc7a35tcpg236-1; [log build](../evidence/X009-summary.json) và các report cùng lượt đã được lưu. Chưa nạp hoặc đo trên board thật. Phạm vi đã được chốt là nghiên cứu lý thuyết dựa trên mô phỏng, formal và tổng hợp; mô phỏng mức board được chấp nhận cho phần trình diễn. Bitstream và report Vivado được chuẩn bị làm minh chứng build/timing tĩnh. Không có yêu cầu demo hoặc số đo phần cứng trong phạm vi hiện tại.

| Công cụ / phương pháp | Vai trò và căn cứ |
|---|---|
| Icarus Verilog 12.0 (devel) | Biên dịch/chạy testbench IP, board và các probe; phiên bản trong [log X016](../evidence/X016-final-20261205-150222-icarus-version.log) |
| GTKWave | Dùng để mở VCD khi trình bày; hai save file T003 đã tạo, chưa kiểm trong GUI ở phiên này |
| Python và Pillow | Tạo hai PNG từ VCD, giải mã byte/ACK từ cạnh bus; [script](../sim/plot_vcd.py), kiểm tra T003 |
| Yosys qua yowasp-yosys | Tổng hợp và formal; [phiên bản trong X016](../evidence/X016-final-20261205-150222-yosys-version.log), formal QDIV1/2 đạt ([Q1](../evidence/X016-final-20261205-150222-formal-q1.log), [Q2](../evidence/X016-final-20261205-150222-formal-q2.log)) |
| Vivado 2023.2, Build 4029153 | X009 tổng hợp lõi OOC, triển khai top đến bitstream trên RTL hiện tại; [log](../evidence/X009-summary.json), [tóm tắt số liệu](../evidence/X009-summary.json). Vivado XSim chạy mô phỏng RTL mức board ([X016](../evidence/X016-xsim-20261205_150223-summary.json)) |

Không dùng PASS mô phỏng để khẳng định đã nạp hoặc chạy trên board thật. Các nhóm test, phép kiểm, giao dịch và assertion là những đại lượng khác nhau. Mọi kết quả hiện tại lấy từ lượt X016 trên RTL `f7b87e1f…` (mục 5) và build X009 trên cùng RTL (mục 6).

### 1.3 Phân công

| Thành viên | Phần việc chính |
|---|---|
| Ngô Việt Hoàng – 23200086 | Lõi A: đặc tả, RTL Verilog, testbench T1–T21, assertion và formal, tổng hợp Vivado, top Basys 3 và mô phỏng mức board (chương 3–6). Kiểm tra chéo lõi B (mục 7.5–7.6) |
| Trần Đình Khâm – 23200044 | Lõi B: đặc tả, RTL SystemVerilog giao tiếp APB3, môi trường kiểm chứng có coverage, bug log (chương 7, thư mục `loi_B/`) |
| Cả nhóm | So sánh hai lõi, báo cáo chung |

## 2. Tóm tắt giao thức I2C

I2C dùng SCL và SDA theo kiểu open-drain, cần pull-up. SDA giữ ổn định khi SCL cao, trừ START/STOP. Mỗi byte có tám bit, MSB trước, rồi một bit ACK/NACK. Khi đọc, controller ACK các byte còn tiếp và NACK byte cuối. Target có thể giữ SCL thấp để kéo dài giao dịch. Standard-mode có tần số SCL tối đa 100 kHz. Tham khảo [NXP UM10204, Rev. 7.0](https://www.nxp.com/docs/en/user-guide/UM10204.pdf), §3.1 và bảng timing.

Trong mã dự án giữ tên `master/slave`; bản UM10204 này dùng `controller/target`. Các sơ đồ dưới mô tả chính cách triển khai của IP trong [đặc tả dự án](spec.md).

| Chế độ của IP | Chuỗi giao dịch được triển khai |
|---|---|
| Ghi trực tiếp | START → ADDR+W → ACK → dữ liệu/ACK → STOP |
| Đọc trực tiếp | START → ADDR+R → ACK → dữ liệu; master NACK byte cuối → STOP |
| Ghi có địa chỉ thanh ghi | START → ADDR+W → ACK → REG → ACK → dữ liệu/ACK → STOP |
| Đọc có địa chỉ thanh ghi | START → ADDR+W → ACK → REG → ACK → Sr → ADDR+R → ACK → dữ liệu; NACK cuối → STOP |

Một NACK do master chủ động kết thúc đọc là hành vi bình thường. `ack_err` của IP dùng để báo slave từ chối byte địa chỉ hoặc byte ghi; cần phân biệt hai trường hợp khi đọc dạng sóng.

## 3. Thiết kế lõi IP

### 3.1 Giao diện

Bảng dưới được đối chiếu trực tiếp với khai báo module [i2c_master.v](../rtl/i2c_master.v).

| Cổng | Hướng | Độ rộng | Chức năng |
|---|---|---:|---|
| `clk` | vào | 1 | Clock hệ thống, cấu hình hiện tại 100 MHz |
| `rst_n` | vào | 1 | Reset bất đồng bộ tích cực thấp |
| `start` | vào | 1 | Yêu cầu bắt đầu, chỉ được nhận trong IDLE |
| `rw` | vào | 1 | 0 ghi, 1 đọc |
| `slave_addr` | vào | 7 | Địa chỉ slave |
| `use_reg` | vào | 1 | Có gửi byte địa chỉ thanh ghi hay không |
| `reg_addr` | vào | 8 | Byte địa chỉ thanh ghi |
| `nbytes` | vào | 8 | Số byte dữ liệu; 0 được chuẩn hóa thành 1 |
| `wdata` | vào | 8 | Byte ghi cấp từ logic hệ thống |
| `wdata_taken` | ra | 1 | Xung báo đã chốt byte ghi, bên cấp chuẩn bị byte tiếp |
| `rdata` | ra | 8 | Byte đọc gần nhất |
| `rdata_valid` | ra | 1 | Xung một chu kỳ báo byte đọc mới |
| `busy` | ra | 1 | FSM đang khác IDLE |
| `done` | ra | 1 | Xung một chu kỳ khi kết thúc giao dịch qua STOP |
| `ack_err` | ra | 1 | Slave NACK; giữ đến lệnh mới hoặc reset |
| `scl_i`, `sda_i` | vào | 1 mỗi cổng | Mức đọc lại từ bus |
| `scl_oe`, `sda_oe` | ra | 1 mỗi cổng | 1 kéo thấp, 0 thả đường dây |

Phần ba trạng thái nằm ở top: `assign i2c_sda = sda_oe ? 1'b0 : 1'bz;`, tương tự cho SCL. Lõi không chủ động lái mức 1 lên bus.

### 3.2 Kiến trúc dữ liệu và điều khiển

```mermaid
flowchart LR
    CMD["Lệnh: start, địa chỉ, rw, reg, nbytes"] --> LATCH["Chốt tham số và đếm byte"]
    DATA["wdata"] --> BUF["Buffer ghi 1 byte"]
    BUF --> SHIFT["Thanh ghi dịch 8 bit"]
    LATCH --> FSM["FSM 10 trạng thái"]
    DIV["Bộ chia QDIV, 4 pha"] --> FSM
    FSM --> SHIFT
    SHIFT --> RD["rdata / rdata_valid"]
    FSM --> OE["scl_oe / sda_oe"]
    PIN["SCL/SDA đọc lại"] --> SYNC["Đồng bộ 2 FF"]
    SYNC --> FSM
    SYNC --> STRETCH["Phát hiện SCL bị giữ thấp"]
    STRETCH --> DIV
```

Tại IDLE, một lệnh hợp lệ chốt `slave_addr`, `rw`, `reg_addr`, `use_reg`, số byte và byte ghi đầu tiên nếu đang ghi. Khi đã bận, phần nhận lệnh không được thực hiện nên thay đổi `start` không khởi động giao dịch thứ hai. `nbytes=0` được đổi thành 1 ngay khi chốt, tránh trường hợp đếm byte bằng 0 trong giao dịch. T6 và T15 kiểm hai hành vi này.

IP có buffer `wbuf_r` một byte. `wdata_taken` thể hiện việc lấy dữ liệu vào buffer, có thể đi trước lúc byte đó được phát hết trên dây. Nếu slave NACK giữa chừng, số byte đã cấp trước không nhất thiết bằng số byte slave đã nhận. T12 vì vậy dùng bộ đếm và giải mã trên bus để kiểm điểm dừng.

### 3.3 Bộ chia tần và clock stretching

Công thức số học là `QDIV = floor(SYS_CLK_HZ / (4 * I2C_HZ))`; X007 thực thi bằng chia nguyên liên tiếp `(SYS_CLK_HZ / I2C_HZ) / 4` và guard tần số dương để tránh chia 0/tràn tích. Với cấu hình hiện tại, `QDIV = 100_000_000 / (4 × 100_000) = 250`. Bộ đếm dùng độ rộng `$clog2(QDIV)`, tức 8 bit ở cấu hình này; trường hợp QDIV nhỏ dùng tối thiểu một bit.

Một bit được chia thành bốn pha. Trong các trạng thái truyền bit, IP thả SCL ở pha 0, lấy mẫu SDA ở pha 1 khi cần, kéo SCL xuống ở pha 2 và chuẩn bị bit/trạng thái tiếp theo ở pha 3. Các trạng thái START, STOP, RESTART có thao tác riêng để giữ đúng thứ tự chuyển mức. SCL/SDA đi qua hai FF trước khi FSM sử dụng.

Điều kiện `stretch = !scl_oe_r && !scl_in` cho biết master đã thả SCL nhưng mức đọc lại vẫn thấp. Từ X007, cả bộ chia và `qtick` của FSM đều bị chặn khi điều kiện này có hiệu lực, chờ SCL đồng bộ được thả. Việc chỉ dừng bộ đếm ở bản cũ bỏ lọt QDIV=1; probe tái hiện và patch/hash có trong hồ sơ X007. T5 kiểm stretching hữu hạn; IP chưa có timeout tự phục hồi nếu thiết bị giữ SCL vô hạn. Các watchdog thêm vào T005 thuộc môi trường testbench, không phải phần cứng IP.

### 3.4 FSM

FSM có đúng 10 mã trạng thái từ 0 đến 9. Sơ đồ sau rút gọn đường lặp pha/bit để trình bày các chuyển tiếp giữa trạng thái; căn cứ là các nhánh `case (state)` trong RTL.

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> START: start khi rảnh
    START --> ADDR: chuẩn bị bit địa chỉ
    ADDR --> ADDR_ACK: đủ 8 bit
    ADDR_ACK --> STOP: slave NACK
    ADDR_ACK --> WRITE: ACK, ghi hoặc gửi REG
    ADDR_ACK --> READ: ACK, đọc và đã xong REG
    WRITE --> WRITE_ACK: đủ 8 bit
    WRITE_ACK --> STOP: slave NACK hoặc hết dữ liệu ghi
    WRITE_ACK --> WRITE: ACK, còn dữ liệu ghi
    WRITE_ACK --> RESTART: ACK byte REG của lệnh đọc
    RESTART --> START: đã thả SCL, SDA đang được thả
    READ --> READ_ACK: đủ 8 bit, báo rdata_valid
    READ_ACK --> READ: master ACK, còn byte
    READ_ACK --> STOP: master NACK byte cuối
    STOP --> IDLE: done
```

Trong đọc nhiều byte, `last_byte = (byte_cnt == 1)` quyết định ACK/NACK. Sau tám bit, IP kéo SDA thấp nếu còn byte hoặc thả SDA nếu là byte cuối. Đây là vị trí được cài lỗi trên bản sao trong T005; T005 chỉ cài lỗi trên bản sao; X007 sửa tick stretching ở vị trí khác. `done`, `rdata_valid` và `wdata_taken` được xóa mặc định ở mỗi chu kỳ, rồi chỉ bật ở điều kiện tương ứng.

## 4. Top demo Basys 3

### 4.1 Ánh xạ điều khiển và hiển thị

Top mục tiêu là `basys3_top` trên Artix-7 `xc7a35tcpg236-1`. Bảng ánh xạ lấy từ [top](../fpga/basys3_top.v) và [XDC](../fpga/basys3.xdc).

| Tín hiệu | Vai trò |
|---|---|
| SW[15] | Chọn đọc/ghi |
| SW[14:8] | Địa chỉ slave 7 bit |
| SW[7:0] | Byte ghi |
| BTNC | Phát một xung start sau chống dội |
| BTNU | Reset; kích bất đồng bộ, nhả qua chuỗi đồng bộ |
| LED[7:0] | Byte đọc gần nhất |
| LED[12:8] | Nối 0 |
| LED13 | Busy |
| LED14 | Cờ hoàn tất được giữ lại từ xung done |
| LED15 | Lỗi slave NACK |
| Pmod JA1 / chân J1 | SCL, open-drain |
| Pmod JA2 / chân L2 | SDA, open-drain |

Top nối cố định `use_reg=0`, `reg_addr=0`, `nbytes=1`. Vì vậy demo một byte không chứng minh riêng chức năng đọc nhiều byte hoặc repeated START; các chức năng đó được kiểm ở testbench lõi.

### 4.2 Chống dội và giả định công tắc

Module [debounce.v](../fpga/debounce.v) đồng bộ BTNC qua hai FF, đếm thời gian khác mức đã chấp nhận, rồi cập nhật mức nút và tạo xung khi nhấn. Cấu hình phần cứng `DB_CNT=1_000_000` ở 100 MHz tương ứng khoảng 10 ms; testbench board Icarus dùng `DB_CNT=200` để rút ngắn thời gian, còn testbench Vivado XSim dùng đúng `DB_CNT=1_000_000`. Cả hai vẫn là mô phỏng, không phải phép đo vật lý 10 ms.

Bus SW không có bộ đồng bộ riêng. Giả định sử dụng là đặt công tắc trước khi nhấn BTNC và giữ nguyên trong giai đoạn chống dội/chốt lệnh. Nếu muốn đổi SW tùy ý gần lúc chốt, cần thiết kế lại cách đồng bộ/chốt bus và rà lại XDC. Báo cáo không suy ra khả năng miễn nhiễm metastability của SW chỉ từ kết quả mô phỏng.

## 5. Kiểm chứng

### 5.1 Môi trường và nguồn bằng chứng

**Kết quả hiện tại là lượt X016 (04/12/2026), review chéo đạt ở C003 (05/12/2026).** Hồi quy chạy trên RTL SHA256 `f7b87e1f…` (không đổi từ X007) bằng [verify_x016.py](../sim/verify_x016.py). Runner chép nguồn vào thư mục ASCII riêng, không dùng `sim_out` chung, ghi hash từng tệp và rà log. Hồ sơ: [X016](../evidence/X016-final-20261205-150222-summary.json), [summary](../evidence/X016-final-20261205-150222-summary.json), [validation](../evidence/X016-final-20261205-150222-summary.json), diff testbench. Review và chạy lại độc lập: [C003](../evidence/C003-mutants-20261205-150321-summary.json).

| Lượt | Kết quả | Đơn vị đếm | Log |
|---|---|---|---|
| IP seed 1 | ALL TESTS PASSED, **2067** | phép kiểm; 21 nhóm test T1–T21, 148 giao dịch, 34 ô ma trận T17 | [seed 1](../evidence/X016-final-20261205-150222-ip-seed-1.log) |
| IP seed 42 | ALL TESTS PASSED, **2060** | như trên | [seed 42](../evidence/X016-final-20261205-150222-ip-seed-42.log) |
| IP seed 2026 | ALL TESTS PASSED, **2054** | như trên | [seed 2026](../evidence/X016-final-20261205-150222-ip-seed-2026.log) |
| Board Icarus `tb_basys3_top` | BOARD TEST PASSED, **10** | phép kiểm, kịch bản B1–B4 | [board](../evidence/X016-final-20261205-150222-board.log) |
| Board Vivado XSim `tb_board_xsim` | BOARD_XSIM_PASSED, **17** | phép kiểm; 3 giao dịch, 5 nhóm byte/ACK, debounce 10 ms như bitstream | [summary](../evidence/X016-xsim-20261205_150223-summary.json), [log](../evidence/X016-xsim-20261205_150223-rtl-xsim.log) |
| Probe tham số | PARAM_FUNCTIONAL_PROBE_PASSED | 45 phép kiểm, 9 giao dịch cho mỗi QDIV 250/2/1 | [param](../evidence/X016-final-20261205-150222-param.log) |
| Probe stretching | STRETCH_PROBE_PASSED | 24 ca (8 vị trí × QDIV 1/2/250), 240 phép kiểm, 24 giao dịch | [stretch](../evidence/X016-final-20261205-150222-stretch.log) |
| Probe reset | RESET_PROBE_PASSED | 10 phép kiểm | [reset](../evidence/X016-final-20261205-150222-reset.log) |
| Formal QDIV1 / QDIV2 | Induction SUCCESS ở độ dài 23 / 30 | 15 safety assertion | [Q1](../evidence/X016-final-20261205-150222-formal-q1.log), [Q2](../evidence/X016-final-20261205-150222-formal-q2.log) |

Một lượt chỉ được tính PASS khi đủ bốn điều kiện: có dòng marker đúng, mã thoát 0, SVA 0 vi phạm, không có dòng ERROR/FAILED/TIMEOUT/FATAL ngoài dự kiến. Ba seed có cùng 21 nhóm test và 148 giao dịch; số phép kiểm khác nhau vì T3 và T13 sinh dữ liệu, thanh ghi và độ dài theo seed. Số phép kiểm, giao dịch, nhóm test và ô ma trận là bốn đại lượng khác nhau.

So với X007 (mốc lịch sử cùng RTL): seed 1 tăng từ 2054 lên 2067 phép kiểm, gồm 5 phép kiểm của monitor timing mới (M1) và 8 của T21; số giao dịch tăng từ 146 lên 148 do T21. Ở X007, seed 42/2026 chỉ chạy T1–T16 (`+CORE_ONLY`, 742/736 phép kiểm, 75 giao dịch). X016 chạy **đủ T1–T21 cho cả ba seed**, nên không so trực tiếp số của hai seed này.

Testbench lõi gắn năm mô hình slave trên cùng hai dây open-drain:

| Instance | Địa chỉ | Vai trò |
|---|---:|---|
| slave0 | 0x50 | Một thanh ghi, không stretching |
| slave1 | 0x3C | Một thanh ghi; stretching 20 µs sau ACK; NACK ở byte ghi thứ ba |
| eeprom | 0x54 | Mô hình chức năng kiểu 24C02, 256 byte, con trỏ tự tăng |
| reject_reg | 0x55 | NACK ngay byte thanh ghi (T18) |
| reject_raddr | 0x56 | Nhận byte thanh ghi rồi NACK ADDR+R sau Sr (T19) |

Đây là mô hình phục vụ kiểm chứng giao thức, không mô tả đầy đủ mọi đặc tính EEPROM thật như thời gian ghi nội bộ hoặc quy tắc page write. Bộ nhớ được khởi tạo bằng `i ^ 0xFF`. Căn cứ: [slave model](../tb/i2c_slave_model.sv).

Hai monitor chỉ nhìn dây SCL/SDA, không đọc trạng thái hay OE của DUT:
- Monitor cũ đếm START/Sr/STOP và đo sáu thông số tLOW, tHIGH, tHD;STA, tSU;STA, tSU;STO, tBUF.
- Monitor `i2c_bus_timing_monitor` (X016, cuối [tb_i2c_master.sv](../tb/tb_i2c_master.sv)) tự giải mã bit, byte và bit R/W để biết bit nào do master lái. Nó đo chu kỳ SCL, tSU;DAT, tHD;DAT, tVD;DAT và tVD;ACK. Bit được chốt ở cạnh xuống SCL kế tiếp, nên cạnh lên chuẩn bị STOP/Sr và bit bị reset cắt ngang không bị tính nhầm. Mỗi nhóm phải có số mẫu lớn hơn 0 để tránh PASS rỗng.

Slave model giải mã dữ liệu, đếm byte và lấy mẫu ACK/NACK của master từ dây. Các cờ `wdata_taken`, `rdata_valid`, `ack_err`, `busy` và `done` là đầu ra DUT, không xem là bằng chứng độc lập cho thuộc tính trên bus. Checker SVA đọc trạng thái nội bộ để đối chiếu quy tắc theo chu kỳ. Sau mỗi lần đọc thành công đến một slave đã biết, testbench kiểm chênh lệch `rd_cnt` và bit `master_ack` cuối của chính slave (có từ T005).

### 5.2 Bảng T1–T21

Tất cả 21 nhóm đạt trong cả ba seed X016. Bảng [ánh xạ chi tiết](hinh_dang_song_va_anh_xa_test.md#3-ánh-xạ-chức-năng--phép-kiểm) phân biệt nguồn quan sát.

| Ca | Mục đích và cách kiểm chính | Kết quả X016 |
|---|---|---|
| T1 | Ghi A5 tới 0x50; đối chiếu bộ nhớ, slave khác giữ nguyên | PASS |
| T2 | Đọc lại A5; đối chiếu dữ liệu và số byte/NACK phía slave | PASS |
| T3 | 20 lần ghi/đọc ngẫu nhiên và hai giá trị biên 00/FF | PASS |
| T4 | Địa chỉ 0x23 không tồn tại; báo NACK, không ghi nhầm, phục hồi | PASS |
| T5 | Đọc/ghi với slave stretching; dữ liệu đúng và giao dịch dài hơn | PASS |
| T6 | Phát start khi bận; slave nhận lệnh đầu, không chạy lệnh thứ hai | PASS |
| T7 | Reset tại thời điểm đã chọn giữa giao dịch; bus được thả, giao dịch sau đúng | PASS |
| T8 | Ghi tám byte vào 0x10…0x17; đủ bắt tay, đúng dữ liệu, hai ô lân cận giữ nguyên | PASS |
| T9 | Đọc lại tám byte; có Sr, đủ byte, đúng dữ liệu, NACK cuối | PASS |
| T10 | Đọc một byte có địa chỉ thanh ghi 0x13 | PASS |
| T11 | Đọc tuần tự bốn byte từ con trỏ đang ở 0x14 | PASS |
| T12 | Yêu cầu năm byte, slave NACK byte thứ ba; đúng điểm dừng (37 cạnh SCL), bus rảnh | PASS |
| T13 | Năm cặp ghi/đọc với thanh ghi và độ dài 1…16 ngẫu nhiên | PASS |
| T14 | Đọc bốn byte từ địa chỉ không tồn tại; NACK và không có byte hợp lệ | PASS |
| T15 | nbytes=0 được hiểu là một byte, đúng bắt tay/dữ liệu | PASS |
| T16 | Ghi/đọc 255 byte từ 0x00, mẫu i XOR 5A; kiểm toàn bộ dữ liệu, bắt tay, bộ đếm bus và byte bảo vệ | PASS |
| T17 | Ma trận 34 ô: mẫu 00/FF/55/AA/0→1, độ dài 0/1/2/8/254/255, ghi/đọc trực tiếp và qua thanh ghi, vòng địa chỉ; scoreboard bộ nhớ và `rbuf`, đếm byte host/slave, NACK cuối | PASS |
| T18 | Slave 0x55 NACK byte thanh ghi; dừng trước payload, `ack_err=1`, bus rảnh | PASS |
| T19 | Slave 0x56 NACK ADDR+R sau Sr; không có `rdata_valid`, `ack_err` giữ khi rảnh | PASS |
| T20 | SCL bị giữ thấp hữu hạn trước START; không `done` sớm, thả SCL thì ghi thành công và `ack_err` xoá | PASS |
| T21 | Ghi đúng 3 byte tới 0x3C, slave NACK byte thứ 3 (byte cuối). `ack_err=1` ngay tại xung `done`; đúng 3 byte trên dây; một STOP; bus và master rảnh; byte bị NACK không được lưu. Giao dịch kế tiếp xoá `ack_err` khi nhận start và ghi đúng | PASS, 8 phép kiểm |

T21 là ca bổ sung cho khoảng trống M2: T12 chỉ kiểm NACK ở byte giữa (3/5), nên trước X016 không phép kiểm nào phát hiện được RTL bỏ qua NACK ở byte ghi cuối (xem 5.5).

T16 có 255 lần lấy dữ liệu ghi và 255 lần báo dữ liệu đọc. Slave đếm 256 byte ghi gồm byte con trỏ và 255 dữ liệu; khi đọc đếm đúng 255 byte, NACK cuối bằng 1. Byte đầu/cuối là 5A/A4. Byte 0xFF được đối chiếu với giá trị trước T16; không giả định T13 luôn tránh vùng 0xFF.

Mỗi seed X016 có **148 giao dịch**, **175 START** trong đó **27 repeated START**, và **147 STOP**. Giao dịch bị reset ở T7 có START nhưng không có STOP; testbench kiểm tổng có tính đến điều này.

**Mốc lịch sử, không phải kết quả hiện tại:** T005 (nguồn trước X007) đạt 733 phép kiểm T1–T16 với 75 giao dịch, 83 START, 8 repeated START, 74 STOP (log T005); baseline T001 có 146 phép kiểm, 73 giao dịch (log T001).

### 5.3 Thông số thời gian

Số đo từ [X016 seed 1](../evidence/X016-final-20261205-150222-ip-seed-1.log). Seed 42 và 2026 cho cùng giá trị min/max, chỉ khác số mẫu. Ngưỡng theo Bảng 11 của NXP UM10204 cho Standard-mode, chi tiết ở [đặc tả](spec.md#4-thông-số-thời-gian-100-mhz--100-khz). Mọi dòng dưới đây đều là **phép kiểm** có ngưỡng, không chỉ in giá trị.

| Thông số | Giá trị xấu nhất đo được | Ngưỡng | Monitor | Số mẫu (seed 1) |
|---|---:|---:|---|---:|
| tLOW | 5,00 µs | ≥ 4,70 µs | cũ | – |
| tHIGH | 5,01 µs | ≥ 4,00 µs | cũ | – |
| tHD;STA | 5,00 µs | ≥ 4,00 µs | cũ | – |
| tSU;STA (repeated START) | 10,02 µs | ≥ 4,70 µs | cũ | – |
| tSU;STO | 5,01 µs | ≥ 4,00 µs | cũ | – |
| tBUF | 5,04 µs | ≥ 4,70 µs | cũ | – |
| Chu kỳ SCL, cạnh lên → cạnh lên trong một byte | 10,01 µs (f_SCL ≈ 99,9 kHz) | ≥ 10,00 µs (f_SCL ≤ 100 kHz) | M1 | 16 962 |
| tSU;DAT | 2,50 µs | ≥ 0,25 µs | M1 | 19 083 |
| tHD;DAT | 0 µs | ≥ 0 µs | M1 | 11 686 |
| tVD;DAT (bit do master lái) | 2,50 µs (max) | ≤ 3,45 µs | M1 | 9 411 |
| tVD;ACK (ACK/NACK do master lái) | 2,50 µs (max) | ≤ 3,45 µs | M1 | 944 |

Giải thích:
- Master kéo SCL thấp ở cuối quarter 2 và đổi SDA ở cuối quarter 3, nên tVD = tSU;DAT = 2,5 µs (một quarter).
- tHD;DAT = 0 đến từ slave model, vốn đổi SDA ngay tại cạnh xuống SCL khi trả ACK hoặc dữ liệu đọc. Chuẩn cho phép giá trị này. Phép kiểm "tHD;DAT ≥ 0" trên mô hình số tương đương với: SDA không đổi trong lúc SCL cao, trừ START/STOP.
- Chu kỳ dài hơn 10 µs khoảng 10 ns, vì master chờ SCL đi qua hai flip-flop đồng bộ rồi mới đếm tiếp. Đây cũng là cơ chế hỗ trợ clock stretching.
- Ghi một byte ở T5 mất 200,4 µs khi không stretching và 230,4 µs khi có stretching (số in trong log).

C003 kiểm chéo bằng một [bộ phân tích VCD](../sim/vcd_timing.py) viết riêng, không giải mã bit. Bộ này đo chu kỳ cả **qua ranh giới byte** và tVD cho **mọi** pha thấp (kể cả bit do slave lái). Trên VCD X016 seed 1 và VCD seed 99 chạy độc lập, kết quả trùng monitor: chu kỳ nhỏ nhất 10,01 µs, tSU;DAT nhỏ nhất 2,5 µs, tVD lớn nhất 2,5 µs, không có SDA đổi khi SCL cao ngoài START/STOP. Ngoại lệ duy nhất là một chu kỳ 5,52 µs ở T7: bit bị reset cắt ngang, đúng loại mà monitor M1 chủ ý loại ([review C003](../evidence/C003-mutants-20261205-150321-summary.json)).

Kết quả chỉ áp dụng cho bus số trong mô phỏng với pull-up lý tưởng. Không có thời gian sườn, điện dung hay nhiễu (LIM-05).

### 5.4 Assertion A1–A15 và formal

Bộ checker dùng immediate assertion và lưu giá trị chu kỳ trước bằng thanh ghi. Khi mô phỏng, assertion lỗi gọi `$error` và tăng bộ đếm; testbench kiểm tổng bộ đếm bằng 0. Khi formal, macro chuyển thành `assert`. Checker chỉ được gắn khi định nghĩa `I2C_ASSERT`, không thuộc cấu hình tổng hợp thông thường. Căn cứ: [checker](../rtl/i2c_master_sva.sv), [sva.md](sva.md).

| Mã | Thuộc tính được kiểm |
|---|---|
| A1 | FSM luôn có mã hợp lệ |
| A2 | busy khớp điều kiện khác IDLE |
| A3 | Master thả SCL/SDA ở IDLE |
| A4 | Bộ đếm byte khác 0 trong giao dịch |
| A5 | SDA chỉ đổi khi SCL thấp, trừ START/STOP |
| A6 | Đúng thứ tự tạo START |
| A7 | Đúng thứ tự tạo STOP |
| A8 | done chỉ một chu kỳ, gắn với kết thúc STOP |
| A9 | Các tham số đã chốt không đổi khi bận |
| A10 | Đúng chuyển tiếp sau ACK/NACK địa chỉ |
| A11 | Dừng sau slave NACK dữ liệu ghi |
| A12 | rdata_valid xuất hiện đúng sau một byte đọc |
| A13 | ACK khi còn byte, NACK ở byte đọc cuối |
| A14 | wdata_taken chỉ xuất hiện ở các điểm lấy byte cho phép |
| A15 | Repeated START chỉ xuất phát từ pha thanh ghi của lệnh đọc |

Trong X016, mọi lượt nguồn đúng (IP ba seed, board Icarus, board XSim, ba probe) có **0 vi phạm**. [Script formal](../formal/i2c_formal.ys) kiểm đúng 15 assertion, đặt reset ở chu kỳ đầu rồi cho các đầu vào tự do, chuyển reset bất đồng bộ thành mô hình phù hợp cho SAT và chạy k-induction tối đa 40 bước. X016 chạy ở QDIV=1 và QDIV=2: **induction SUCCESS ở độ dài 23 và 30**, mã thoát 0, giống X007.

Formal chỉ chứng minh 15 thuộc tính an toàn ở QDIV nhỏ. Nó không chứng minh nội dung dữ liệu, liveness hay QDIV=250 (LIM-04). Slave giữ SCL mãi mãi vẫn có thể làm giao dịch không kết thúc (LIM-01). Mốc lịch sử: T009 chạy QDIV=2 trên nguồn trước X007, SUCCESS ở độ dài 20 (log T009).

### 5.5 Cài lỗi để đánh giá bộ kiểm chứng

Mục đích là chứng minh mỗi nhóm phép kiểm thật sự phát hiện sai lệch, thay vì chỉ tăng số PASS. Mọi biến thể chạy trên bản sao, không sửa RTL nguồn, và không trộn vào hồi quy nguồn đúng. Một control chỉ được tính đạt khi lỗi xuất hiện **đúng ở nhóm mục tiêu** và mã thoát khác 0; timeout không được tính.

**X016, 16 control** ([validation](../evidence/X016-final-20261205-150222-summary.json)):

| Control | Cài lỗi | Phát hiện bởi | Kết quả |
|---|---|---|---|
| PERIOD | Sóng dây tự tạo, SCL thấp/cao 4,5 µs | M1 chu kỳ | 24 lỗi, nhỏ nhất 9,0 µs |
| SETUP | SDA đổi sát cạnh lên | M1 tSU;DAT | 23 lỗi, nhỏ nhất 200 ns |
| HOLD | SDA nhấp nháy khi SCL cao giữa byte | M1 tHD;DAT | 2 lỗi |
| VD_DAT | Master đổi SDA 4,0 µs sau cạnh xuống | M1 tVD;DAT | 5 lỗi, lớn nhất 4,0 µs |
| VD_ACK | ACK của master trễ 4,0 µs | M1 tVD;ACK | 2 lỗi, lớn nhất 4,0 µs |
| Payload bit0 / X / Z | `rdata` sai bit 0, bằng X, bằng Z | Probe tham số | 4 lỗi ở mỗi QDIV 250/2/1 |
| Luôn ACK byte đọc cuối | Master không NACK byte cuối | Probe tham số và SVA | 16 lỗi và 4 vi phạm SVA ở mỗi QDIV |
| Bỏ NACK byte ghi cuối | `ack_err` không lên khi slave NACK byte cuối | **T21** | 2 lỗi đúng T21 tại `done`, SVA 0 |
| 6 cấu hình sai | SYS hoặc I2C bằng 0 hay âm, QDIV=0, mẫu số tràn | `$fatal` trong RTL | `I2C_CONFIG_REJECTED` cả 6 |

Năm control timing dùng sóng dây do testbench riêng [tb_i2c_timing_control.sv](../tb/tb_i2c_timing_control.sv) tạo ra, đưa vào **cùng module monitor** với testbench chính; có thêm một control sóng đúng phải PASS. Control "bỏ NACK byte ghi cuối" cho SVA 0: không assertion nào bắt được lỗi này, chỉ có T21.

**C003, chạy lại độc lập trên RTL cài lỗi tự viết** ([review C003](../evidence/C003-mutants-20261205-150321-summary.json)). Mục đích là chứng minh monitor M1 bắt lỗi của chính DUT, không chỉ của sóng tự tạo:

| Biến thể RTL | Kết quả |
|---|---|
| SDA trễ: SCL xuống sớm một quarter trong ADDR/WRITE, SDA đổi 5,0 µs sau cạnh xuống | M1 báo 1554 lỗi tVD;DAT (lớn nhất 5,0 µs); monitor cũ báo tHIGH; các phép kiểm chức năng khác vẫn qua |
| SCL nhanh: QDIV chia 5 thay vì 4, chu kỳ 8,01 µs | M1 báo 6250 lỗi chu kỳ; monitor cũ báo tLOW và tBUF |
| Bỏ NACK byte ghi cuối, chạy với testbench **trước X016** | `ALL TESTS PASSED (2054)`, SVA 0, mã 0: lỗi **lọt** qua mọi phép kiểm cũ, kể cả ma trận T17 |
| Cùng lỗi, testbench X016 | FAILED 2 phép kiểm, đều ở T21 |

**Mốc lịch sử T005** (nguồn trước X007, validation T005):

| Lỗi có chủ đích / phạm vi | Kết quả quan sát | Nguồn |
|---|---|---|
| Luôn ACK byte cuối trên mọi lần đọc | FAILED 109/733, lỗi xuất hiện từ T2; vvp trả 1 | Log toàn cục |
| ACK byte cuối chỉ tại T9, testbench cũ | Chỉ A13 báo một vi phạm, FAILED 1/146; vvp vẫn trả 0 | T9 cũ |
| Cùng lỗi tại T9, testbench T005 | Báo trực tiếp `T9: master phai NACK byte cuoi`, FAILED 2/733; vvp trả 1 | T9 mới |
| Rút ngắn watchdog IP / board / chờ LED | Đều báo đúng TIMEOUT và trả 1 | IP, board, LED |
| Batch runner với RTL lỗi | Hai mode ip/board in MO PHONG FAILED và trả 1 | Runner IP, runner board |

Các lỗi lịch sử khác (START sai thứ tự, luôn NACK khi đọc, bỏ chuẩn hoá nbytes=0, done kéo dài…) ghi trong [sva.md §5](sva.md#5-kiểm-tra-lại-chính-các-assertion-cài-lỗi). Chúng không được chạy lại; không gộp số lỗi lịch sử vào kết quả hiện tại.

### 5.6 Mô phỏng mức board B1–B4

Hai môi trường cùng kịch bản kích thích chân ngoài của top Basys 3:
- [Board Icarus X016](../evidence/X016-final-20261205-150222-board.log): **10 phép kiểm PASS**, SVA 0, mã 0. Dùng `DB_CNT=200` để rút ngắn thời gian.
- [Board Vivado XSim X016](../evidence/X016-xsim-20261205_150223-summary.json): **17 phép kiểm, 0 lỗi, 3 giao dịch, 5 nhóm byte/ACK**, SVA 0, mã 0, dòng `BOARD_XSIM_PASSED` trong [log](../evidence/X016-xsim-20261205_150223-rtl-xsim.log). Dùng đúng `DB_CNT=1_000_000` (10 ms) như bitstream, có rung phím. Monitor trên dây tự giải mã byte/ACK. Cách mở GUI và đọc sóng: [hướng dẫn XSim](mo_phong_board_vivado_xsim.md).

| Ca | Thao tác và quan sát |
|---|---|
| B1 | SW=505A, nhấn BTNC có rung; slave 0x50 nhận 5A, chỉ một START, LED lỗi tắt |
| B2 | Chọn đọc, SW=D05A; LED[7:0] hiện 5A, LED lỗi tắt |
| B3 | SW=5133, địa chỉ 0x51 không có slave; LED15 sáng, bộ nhớ slave 0x50 giữ nguyên |
| B4 | Nhấn BTNU; các LED trạng thái được kiểm trở về 0 |

Đây là **mô phỏng RTL mức chân**, không phải mô phỏng timing sau route (SDF chưa hoàn tất) và không phải đo trên board thật (LIM-06).

![Mô phỏng mức board B1–B4](../evidence/fig/X004-board-B1-B4.png)

**Hình 1.** Tổng quan B1 ghi 5A, B2 đọc lại, B3 địa chỉ không tồn tại, B4 reset. Hình được sinh từ VCD board sạch của lượt T009 (Icarus, `DB_CNT=200`), không phải lượt X016. Testbench board Icarus không đổi từ T009, và lượt XSim X016 tự giải mã lại cùng chuỗi byte/ACK trên dây. Bộ giải mã xác nhận A0/ACK–5A/ACK, A1/ACK–5A/NACK, A2/NACK và ba cặp START/STOP. Có đúng ba xung start sau chống dội dù btnC có rung. LED15 chỉ báo lỗi địa chỉ ở B3; NACK cuối ở B2 là NACK chủ động của master. B4 đưa LED về 0000.

Trong VCD T009 này, các xung `dut.start_pulse` ở 6,015 / 210,425 / 414,835 µs; START thực trên bus ở 8,525 / 212,935 / 417,345 µs; mốc đổi SW là 2,000 / 206,415 / 410,825 µs (JSON phân tích).

### 5.7 Hai hình tiêu biểu

![T9 – đọc tám byte với repeated START](../evidence/fig/T003-T9.png)

**Hình 2.** T9 đọc từ thanh ghi 0x10 của slave 0x54: địa chỉ ghi A8, REG 10, repeated START, địa chỉ đọc A9, tám byte đúng và NACK cuối. Cạnh lệnh/done là **11,882885–12,914915 ms**, theo JSON T9. Script đối chiếu byte trên bus với lần ghi T8 và tám lần dữ liệu hợp lệ.

![T12 – NACK ở byte ghi thứ ba](../evidence/fig/T003-T12.png)

**Hình 3.** T12: 78/ACK, A1/ACK, A2/ACK, A3/NACK rồi STOP. Không có A4/A5 trên bus. Cạnh lệnh/done là **13,786705–14,212425 ms**, theo JSON T12. Hàng `wdata` thể hiện cấp trước dữ liệu, vì vậy có thể hiện A4/A5 dù hai byte đó không được truyền.

Hai hình vẽ từ VCD T005 (nguồn trước X007), SHA256 nguồn lưu trong JSON. Chúng minh hoạ cơ chế giao thức; tọa độ thời gian không áp dụng cho VCD X016, và số liệu hiện tại lấy từ 5.1–5.3. Hai hình chỉ vẽ mức số, không biểu diễn sườn lên vật lý.

## 6. Tổng hợp và timing

### 6.1 Ước lượng bằng Yosys

Yosys 0.71 chạy [script](../fpga/yosys_estimate.ys) `synth_xilinx -family xc7` trên **RTL hiện tại** (SHA256 `f7b87e1f…`), lượt chạy lại C002 ngày 04/12/2026: [report IP](../fpga/yosys_ip_stat.rpt), [report top](../fpga/yosys_top_stat.rpt), log và hash. Đây là ước lượng sau tổng hợp của một công cụ mã nguồn mở, không phải utilization sau route của Vivado.

| Đại lượng | i2c_master đứng riêng | basys3_top demo |
|---|---:|---:|
| LUT2 | 21 | 43 |
| LUT3 | 24 | 13 |
| LUT4 | 24 | 20 |
| LUT5 | 43 | 29 |
| LUT6 | 19 | 13 |
| Tổng LUT2…LUT6 | **131** | **118** |
| FDCE | 68 | 77 |
| FDPE | 8 | 8 |
| Tổng FF | **76** | **85** |
| CARRY4 | 6 | 11 |
| BUFG | Không tính trong report lõi | 1 |
| IBUF / OBUF / IOBUF | Không tính trong report lõi | 19 / 16 / 2 |

Top có **ít LUT hơn** nhưng **nhiều FF hơn** lõi riêng. Top cố định `use_reg=0`, `nbytes=1`, `reg_addr=0` nên công cụ loại bớt phần thanh ghi, nhiều byte và repeated START; top lại thêm chống dội, đồng bộ reset và cờ LED. Không dùng 118 LUT của top làm chi phí của lõi đầy đủ. Report trên nguồn trước X007 (132/117 LUT) được giữ làm lịch sử: IP, top.

### 6.2 Kết quả Vivado trên nguồn hiện tại (X009)

Vivado **2023.2 Build 4029153**, part **xc7a35tcpg236-1**, chạy [build.tcl](../fpga/build.tcl) và [XDC](../fpga/basys3.xdc) trên bản sao đường dẫn ASCII. SHA256 của RTL, top, debounce, XDC và Tcl trong lượt build trùng nguồn hiện tại ([provenance](../evidence/X009-summary.json)). [Log](../evidence/X009-summary.json) có `Bitgen Completed Successfully`, mã thoát 0, không có ERROR hay CRITICAL WARNING.

| Thiết kế / giai đoạn | LUT | FF | Nguồn |
|---|---:|---:|---|
| Lõi i2c_master, sau synthesis OOC | **89** | **76** | [IP utilization](../evidence/X009-ip_utilization.rpt) |
| Top basys3_top, sau route | **93** | **85** | [Post-route utilization](../evidence/X009-post_route_utilization.rpt) |

Top sau route dùng **37 IOB** và **một BUFGCTRL**, chiếm 0,45 % LUT và 0,20 % FF của XC7A35T. Số Vivado khác Yosys vì flow tổng hợp, ánh xạ và tối ưu khác nhau; không ghép LUT của công cụ này với FF của công cụ kia trong một hàng.

### 6.3 Timing sau route và kiểm tra ràng buộc

Giá trị lấy từ **Design Timing Summary** trong [post_route_timing.rpt](../evidence/X009-post_route_timing.rpt) của top đã route:

| Đại lượng | Giá trị |
|---|---:|
| Clock sys_clk_pin | **100 MHz**, chu kỳ **10,000 ns** |
| WNS | **+5,262 ns** |
| TNS | **0,000 ns** |
| Endpoint vi phạm setup | **0** / 201 |
| WHS | **+0,174 ns** |
| THS | **0,000 ns** |
| Endpoint vi phạm hold | **0** / 201 |
| WPWS / TPWS | **+4,500 ns / 0,000 ns** |

Report ghi `All user specified timing constraints are met`. `check_timing`: `no_clock=0`, `unconstrained_internal_endpoints=0`, `multiple_clock=0`, `loops=0`, `latch_loops=0`. [Clock interaction](../evidence/X009-post_route_clock_interaction.rpt) chỉ có cặp `sys_clk_pin → sys_clk_pin`, **Clean / Timed**.

Có **20 input port** và **13 output port** không có delay vì đã đặt **false path** trong XDC. Kết luận: **các đường nội bộ đạt ràng buộc clock 100 MHz trong lượt place & route này**. Timing I/O dựa trên giả định công tắc giữ ổn định khi nhấn nút và SCL/SDA vào qua hai flip-flop đồng bộ; sườn bus thật không nằm trong phân tích. Clock hệ thống 100 MHz khác tần số SCL 100 kHz.

[DRC](../evidence/X009-post_route_drc.rpt) **0 vi phạm**; [methodology](../evidence/X009-post_route_methodology.rpt) **0 vi phạm**. Phạm vi XDC giải thích trong [rà soát timing](ra_soat_timing_xdc.md).

### 6.4 Ước lượng OOC, công suất và cảnh báo

Lõi riêng sau synthesis OOC có WNS **+5,367 ns**, WHS **+0,274 ns**, TNS/THS bằng 0 ([IP timing](../evidence/X009-ip_timing.rpt)). Script tính Fmax **215,8 MHz** từ WNS ([ip_fmax.txt](../evidence/X009-ip_fmax.txt)). Đây là **ước lượng sau synthesis**: log có cảnh báo `Timing 38-242` do chưa đặt `HD.CLK_SRC` cho clock OOC, nên chưa tính trễ và skew clock vật lý. Không dùng 215,8 MHz như tần số đã đạt sau route hay trên phần cứng.

Các cảnh báo thường trong log, đã phân loại:

| Mã | Số lần | Diễn giải |
|---|---:|---|
| Synth 8-3917 | 10 | LED[12:8] nối hằng 0 theo chủ đích của top |
| Synth 8-7080 | 2 | Thiết kế nhỏ, không chia synthesis song song; không phải lỗi chức năng |
| Timing 38-242 | 1 | Thiếu HD.CLK_SRC ở synthesis OOC |
| filemgmt 56-12 | 1 | RTL được thêm lại cùng đường dẫn, công cụ bỏ qua bản trùng |

[Power report](../evidence/X009-post_route_power.rpt) ước lượng công suất on-chip **0,073 W**, độ tin cậy **Low**, không có file hoạt động từ mô phỏng. Đây là ước lượng của công cụ, không phải đo công suất.

### 6.5 Bitstream và mức hoàn thành

Đã tạo [basys3_top.bit](../evidence/X009-basys3_top.bit), **2.192.118 byte**, SHA256 `161f22711085c3cdd322e78c7c70cd2fde80b1f08357f782ada4026164e0ffdc`, cùng [netlist timesim](../evidence/X009-basys3_top_timesim.v) và [SDF](../evidence/X009-basys3_top_timesim.sdf). Hành vi mức board của top được mô phỏng RTL bằng Vivado XSim (X010, mục 5.6). Mô phỏng timing sau route với SDF mới thăm dò, chưa hoàn tất. Phạm vi đã chốt dùng mô phỏng mức board, nên bitstream không được nạp và đo trên board thật.

### 6.6 Mốc lịch sử T004 — nguồn trước X007

Lượt T004 (03/12/2026) build nguồn trước khi sửa `qtick` ở X007: lõi OOC 98 LUT / 76 FF, top sau route 89 LUT / 85 FF, WNS +5,271 ns, WHS +0,139 ns, Fmax OOC ước lượng 252,8 MHz (summary T004). Các số này không áp dụng cho RTL hiện tại; chỉ giữ để so sánh và truy vết.

## 7. Lõi mở rộng APB3 (phần của Trần Đình Khâm)

### 7.1 Vai trò trong đồ án

Nhóm nộp hai lõi:

- **Lõi A** (chương 3–6, Ngô Việt Hoàng) là lõi chính, có đủ luồng FPGA: Vivado, bitstream, top Basys 3 và mô phỏng mức board.
- **Lõi B** (Trần Đình Khâm) đi theo hướng một IP tích hợp vào SoC:
  - giao tiếp AMBA APB3 và tập thanh ghi;
  - đạt cả Standard-mode lẫn Fast-mode;
  - phát hiện mất phân xử khi có nhiều master;
  - có ngắt và bộ lọc nhiễu đầu vào.

Hai lõi được thiết kế độc lập, không dùng chung RTL hay testbench. Ngày 05/12/2026, nhóm kiểm tra chéo lõi B: chạy lại mô phỏng, tổng hợp Yosys và build Vivado trên máy của Hoàng. Chương này tóm tắt lõi B và tách rõ hai loại con số: số nhóm đã chạy lại, và số lấy theo tài liệu của lõi B.

| Mục | Giá trị |
|---|---|
| Nguồn | Thư mục [`loi_B/`](../loi_B/README.md) trong gói nộp: snapshot repo [github.com/TranDinhKham/I2C_IP](https://github.com/TranDinhKham/I2C_IP), nhánh `main`, commit ghi trong [`loi_B/COMMIT.txt`](../loi_B/COMMIT.txt) |
| Ngôn ngữ | SystemVerilog, 7 tệp RTL (~1150 dòng) |
| Tài liệu của lõi B | `loi_B/doc/01_spec.md` (đặc tả), `02_architecture.md`, `03_verification_plan.md`, `04_bug_log.md`, `05_results.md` |
| Minh chứng kiểm tra chéo | Thư mục [`loi_B_kiem_tra/`](../loi_B_kiem_tra/README.md) |

### 7.2 Kiến trúc và giao diện

```text
 APB3 (PCLK) -> i2c_regs_apb -> i2c_byte_ctrl -> i2c_bit_ctrl -> scl_oe / sda_oe (open-drain)
                thanh ghi, IRQ   START, 8 bit,     FSM 16 trang thai, bo dem u,
                                 ACK, STOP         BUSY/owner, mat phan xu A1-A6
 scl_i / sda_i -> i2c_sync_filter (2FF + loc FILTER_LEN = 7 chu ky + co settled) -> i2c_bit_ctrl
```

- Toàn bộ lõi chạy trên một clock PCLK, reset bất đồng bộ tích cực thấp. SCL không được dùng làm clock.
- Mỗi lệnh phần mềm tương ứng **một byte** trên bus; phần mềm tự ghép các lệnh thành giao dịch. Lõi A khác: một lệnh tương ứng **cả giao dịch**.

| Địa chỉ | Thanh ghi | Nội dung |
|---|---|---|
| 0x00 / 0x04 | PRER_LO / PRER_HI | Prescaler 16 bit, chỉ ghi được khi EN = 0; reset 199 (100 kHz ở 100 MHz) |
| 0x08 | CTRL | [7] EN, [6] IEN |
| 0x0C | TXR (ghi) / RXR (đọc) | Byte gửi / byte nhận |
| 0x10 | CMD (ghi) | [7] STA, [6] STO, [5] RD, [4] WR, [3] ACK, [0] IACK |
| 0x10 | STATUS (đọc) | [7] RxACK, [6] BUSY, [5] AL, [1] TIP, [0] IF |

Bố trí bit tham khảo lõi `i2c_master` của OpenCores (R. Herveille). Bus Wishbone được thay bằng APB3; RTL và FSM là thiết kế riêng.

Lõi chỉ nhận ba dạng lệnh; lệnh không hợp lệ bị bỏ qua:

- `[STA]WR[STO]`;
- `RD[STO]`, khi đang sở hữu bus;
- `STO` đứng riêng, khi đang sở hữu bus.

Ví dụ đọc một byte từ EEPROM địa chỉ 0x50, ô nhớ 0x10:

1. Ghi PRER khi EN = 0, rồi ghi CTRL = 0x80.
2. TXR = 0xA0, CMD = STA|WR. Chờ TIP = 0, kiểm RxACK.
3. TXR = 0x10, CMD = WR.
4. TXR = 0xA1, CMD = STA|WR (repeated START).
5. CMD = RD|ACK|STO (ACK = 1 nghĩa là NACK byte cuối). Đọc RXR.

### 7.3 Định thời bus

Lõi dùng đơn vị thời gian `u = (PRER + 1)·T_clk`. Mỗi bit gồm các pha danh định:

- SCL thấp 3u: 1u giữ dữ liệu, 2u thiết lập dữ liệu;
- SCL cao 2u, bắt đầu đếm khi bộ lọc đã thấy SCL lên mức cao. Nhờ vậy clock stretching được xử lý tự nhiên.

Giá trị thực tế dài hơn danh định vài chu kỳ PCLK: `tLOW = 3u + c` và `tHIGH = 2u + L`.

Giữa các bit liên tiếp trong cùng một lệnh, không có clock stretching, ở cấu hình PCLK 100 MHz và FILTER_LEN = 7, chu kỳ SCL bằng `5(PRER + 1) + L + c` chu kỳ PCLK, với L = 10 (trễ đồng bộ và lọc) và c = 2 (trễ nạp lệnh) ([đặc tả lõi B, mục 8.1](../loi_B/doc/01_spec.md)). T11 đo đúng 1012 chu kỳ ở PRER = 199 và 262 chu kỳ ở PRER = 49 ([log T11](../loi_B_kiem_tra/mo_phong/log_rtl/t11_speed_100k_400k.log)). Đẳng thức này không áp dụng khi slave kéo giãn clock hoặc khi master đang chờ lệnh tiếp theo từ phần mềm. Bảng dưới lấy từ test T11 của lõi B, nhóm chạy lại ngày 05/12 ([bảng đo](../loi_B_kiem_tra/mo_phong/dinh_thoi_rtl.md)):

| Thông số | PRER = 199 (Sm) | Giới hạn UM10204 | PRER = 49 (Fm) | Giới hạn UM10204 |
|---|---|---|---|---|
| f_SCL | 98,814 kHz | ≤ 100 kHz | 381,679 kHz | ≤ 400 kHz |
| tLOW | 6,02 µs | ≥ 4,7 | 1,52 µs | ≥ 1,3 |
| tHIGH | 4,10 µs | ≥ 4,0 | 1,10 µs | ≥ 0,6 |
| tSU;STA / tHD;STA | 6,10 / 6,00 µs | ≥ 4,7 / 4,0 | 1,60 / 1,50 µs | ≥ 0,6 |
| tSU;STO / tBUF | 6,10 / 18,12 µs | ≥ 4,0 / 4,7 | 1,60 / 4,62 µs | ≥ 0,6 / 1,3 |
| tHD;DAT (lõi lái) | 2,02–2,11 µs | ≤ 3,45 | 0,52–0,61 µs | ≤ 0,9 |
| tSU;DAT | 4,00 µs | ≥ 0,25 | 1,00 µs | ≥ 0,1 |

- Lõi B đạt Fast-mode. Lõi A không đạt (LIM-02, mục 8).
- Biên tHIGH ở Sm chỉ 0,10 µs, còn 0,09 µs khi slave kéo giãn clock (T10/T15). Trên bus thật có thời gian sườn lên, nên tHIGH có thể xuống dưới 4,0 µs. Khi lên board, đặc tả và tính toán khuyến nghị PRER = 249. Giá trị này chưa được đo trên board trong đồ án.

### 7.4 BUSY, quyền sở hữu bus và mất phân xử

- **BUSY**: bộ phát hiện START/STOP chạy trên tín hiệu đã lọc. Cờ `settled` khoá bộ phát hiện ngay sau reset, để không bắt nhầm START giả khi slave đang kéo SDA.
- **owner**: lõi đang giữ bus. Bit này lên 1 khi lõi tạo xong START. Nó về 0 khi lõi thấy chính STOP của mình, khi mất phân xử, hoặc khi EN = 0.

| Mã | Điều kiện báo mất phân xử (AL = 1, IF = 1) |
|---|---|
| A1 | Lõi gửi bit 1 (kể cả bit NACK khi đọc) nhưng lấy mẫu thấy SDA = 0 |
| A2 | Hết tSU;STA mà SDA không ở mức cao |
| A3 | Hết tBUF mà không thấy STOP của chính mình |
| A4 | Xin START khi bus bận và lõi không sở hữu bus (bắt ngay lúc ghi CMD) |
| A5 | Thấy STOP lạ trong lúc đang sở hữu bus |
| A6 | Thấy START lạ trong lúc đang sở hữu hoặc đang chuẩn bị START |

Khi mất phân xử, lõi thả SDA trước rồi mới thả SCL ở cạnh clock sau, nên hai chân không bao giờ đổi trên cùng một cạnh. Lõi không có cơ chế đồng bộ clock kiểu wired-AND giữa nhiều master; đây là giới hạn đã ghi trong đặc tả lõi B.

### 7.5 Kiểm chứng

Môi trường kiểm chứng của lõi B gồm:

- APB BFM, mô hình slave EEPROM 256 byte có NACK, kéo giãn clock và lọc nhiễu;
- monitor bus đo 9 thông số UM10204, scoreboard có mô hình tham chiếu riêng;
- SVA gắn bằng `bind`, 7 covergroup;
- 19 test hệ thống, 5 unit test và 8 bench tái hiện lỗi race.

Các lỗi đã tìm và sửa được ghi trong `loi_B/doc/04_bug_log.md`: B01–B12 là lỗi thiết kế, E01–E14 là lỗi môi trường.

| Hạng mục | Kết quả | Nguồn |
|---|---|---|
| Unit test (5 bench) | 5/5 đạt; 43/148/40/199/25 phép kiểm | Nhóm chạy lại ([log](../loi_B_kiem_tra/mo_phong/unit.txt)) |
| Bench tái hiện lỗi B08–B11 (8 bench) | 8/8 đạt | Chạy lại ([log](../loi_B_kiem_tra/mo_phong/review.txt)) |
| T01–T19 trên RTL (Icarus) | 19/19 đạt; số phép kiểm và số byte trên bus khớp tài liệu lõi B | Chạy lại ([tóm tắt](../loi_B_kiem_tra/mo_phong/tom_tat_rtl.txt)) |
| T01–T19 trên netlist Yosys | 19/19 đạt | Chạy lại ([tóm tắt](../loi_B_kiem_tra/mo_phong/tom_tat_netlist.txt)) |
| T15 ngẫu nhiên, thêm seed 7 (N = 500) và seed 12345 | Đạt; 31 243 và 12 454 phép kiểm | Chạy lại ([seed 7](../loi_B_kiem_tra/mo_phong/t15_seed7_N500.log), [seed 12345](../loi_B_kiem_tra/mo_phong/t15_seed12345.log)) |
| Cài lỗi: rút tHD;STA từ 3u xuống 1u | T03 báo FAIL, đúng kỳ vọng | Chạy lại ([log](../loi_B_kiem_tra/mo_phong/mutant_tHDSTA_t03.log)) |
| Yosys `synth_xilinx` | 133 FF / 313 LUT / 0 latch | Chạy lại ([log](../loi_B_kiem_tra/mo_phong/yosys.txt)) |
| Lint Verilator `-Wall`; T01–T19 trên Verilator kèm SVA; functional coverage 110/110 bin; code coverage line 94,3 %, toggle 98,5 %, expression 96,3 % | Đạt | **Theo tài liệu lõi B** (`loi_B/doc/05_results.md`); nhóm chưa chạy lại vì máy kiểm tra không có Verilator |

Về cách chạy lại:

- Lõi B dùng Icarus 14. Máy kiểm tra có Icarus 12, bản này không biên dịch được nguyên trạng testbench SystemVerilog của lõi B.
- Bản chạy lại sửa 9 điểm cú pháp trên một bản sao ([diff](../loi_B_kiem_tra/ic12_workaround.diff)). RTL chỉ đổi vị trí khai báo kiểu.
- Tổng hợp chạy trên RTL gốc.

### 7.6 Tổng hợp Vivado

Lõi B được build bằng Vivado 2023.2, out-of-context cho xc7a35tcpg236-1, với ràng buộc clock 100 MHz trong `loi_B/syn/i2c_master.xdc`. Bước synth dùng nguyên script `loi_B/syn/run_syn.tcl`; bước place và route được thêm vào ([script](../loi_B_kiem_tra/vivado/run_vivado_ooc_route.tcl), [log](../loi_B_kiem_tra/vivado/vivado_build.log), [report](../loi_B_kiem_tra/vivado/reports/)).

| Hạng mục | Lõi B, sau route OOC | Lõi A (X009) |
|---|---|---|
| LUT / FF | 261 / 135 | IP OOC 89 / 76 |
| WNS / WHS ở 10 ns | +3,430 ns / +0,144 ns | top sau route +5,262 ns / +0,174 ns |
| Fmax ước lượng | ≈ 152 MHz, sau route OOC | ≈ 215,8 MHz, IP sau synthesis OOC ([X009](../evidence/X009-ip_fmax.txt)) |
| Đường chậm nhất | `u_bit_ctrl/tmr_q[1]` → `tmr_q[11]`, 5 mức logic | — |
| Công suất | 0,070 W (tĩnh 0,068 W) | — |

Cách đọc bảng:

- Hai giá trị Fmax là ước lượng `1000/(10 − WNS)` ở hai giai đoạn khác nhau (lõi A sau synthesis, lõi B sau route), không phải tần số đo trên board, nên chỉ so sánh tương đối.
- Số OOC có cảnh báo thiếu `HD.CLK_SRC`.
- Các cổng APB chưa có ràng buộc vào/ra (28 cảnh báo TIMING-18), nên chỉ đường thanh ghi → thanh ghi được phân tích thật.
- Lõi B dùng khoảng 2,9 lần số LUT của lõi A, chủ yếu cho khối thanh ghi APB, bộ lọc, phần phân xử và bộ đếm 18 bit. Cả hai lõi đều dùng dưới 1,3 % tài nguyên XC7A35T.
- Lõi B chưa có top board, chưa có bitstream và chưa mô phỏng mức board.

### 7.7 So sánh hai lõi

| Tiêu chí | Lõi A (chính) | Lõi B (mở rộng) |
|---|---|---|
| Giao diện | Cổng trực tiếp, một lệnh tương ứng một giao dịch 1–255 byte, có chế độ địa chỉ thanh ghi | APB3 và thanh ghi, một lệnh tương ứng một byte |
| Tốc độ đạt chuẩn | Standard-mode | Standard-mode và Fast-mode |
| Nhiều master | Không | Phát hiện mất phân xử A1–A6, không đồng bộ clock |
| Ngắt, lọc nhiễu | Không; chỉ đồng bộ 2FF | Có; lọc xung ≤ 50 ns |
| Kiểm chứng nổi bật | Formal 15 thuộc tính, 16 control cài lỗi, 3 seed | Functional/code coverage, monitor 9 thông số, chạy cả netlist |
| FPGA | Bitstream, timing sau route, top Basys 3, mô phỏng board XSim | Timing sau route OOC |

Hai lõi bổ sung cho nhau:

- Lõi A cho thấy đủ luồng từ RTL tới bitstream, có minh chứng kiểm bằng hash.
- Lõi B cho thấy các tính năng của một IP dùng trong SoC, cùng một môi trường kiểm chứng có đo độ phủ.

### 7.8 Giới hạn đã biết của lõi B

Các mục dưới được tìm ra trong lần kiểm tra chéo ngày 05/12/2026. R01–R03 đã tái hiện bằng mô phỏng ([testbench thí nghiệm](../loi_B_kiem_tra/thi_nghiem/)). Vì RTL đã đóng băng để nộp, các lỗi này chưa sửa trong bản nộp.

| Mã | Giới hạn | Ảnh hưởng |
|---|---|---|
| R01 | Trong chuỗi START, lõi chỉ chờ SCL lên cao một lần rồi không kiểm lại. Nếu BUSY vừa bị xoá (do tắt EN hoặc reset) mà bus thật vẫn bận, lõi có thể kéo SDA khi SCL đang thấp, tự coi là đã sở hữu bus và gửi đè lên giao dịch khác | Chỉ xảy ra khi có nhiều master |
| R02 | Phần cứng không chặn PRER nhỏ. Với PRER ≤ 2, mọi START đều báo mất phân xử; với PRER = 1–2, BUSY còn kẹt ở 1 sau STOP | Đặc tả đã giới hạn PRER ≥ 9; nên thêm kiểm tra tham số |
| R03 | Hủy bằng EN = 0 (hoặc AL A5/A6) thả SCL ngay, có thể tạo xung SCL thấp chỉ 30 ns. Xung 30 ns có log cho trường hợp EN = 0; AL A5/A6 đi chung nhánh RTL thả SCL nhưng chưa đo riêng | Vi phạm tLOW; slave có thể đếm thêm một xung clock |
| R05 | Biên tHIGH ở Sm 0,09–0,10 µs | Rủi ro khi lên bus thật (mục 7.3) |
| — | Lệnh không hợp lệ bị bỏ qua mà không báo lỗi; PSLVERR luôn bằng 0 | Phần mềm phải tự kiểm tra tổ hợp lệnh |
| — | Một số assertion chỉ chép lại phương trình RTL; coverage nguyên nhân mất phân xử do test tự khai | Độ phủ phân xử ở mức hệ thống còn mỏng |

## 8. Giới hạn của mô phỏng và hướng phát triển

Bảng giới hạn trùng LIM-01…07 trong [đặc tả §7.3](spec.md#73-giới-hạn), đã được nhóm duyệt cùng danh sách yêu cầu. Bảng này áp dụng cho lõi A; giới hạn của lõi B ở mục 7.8.

| Mã | Giới hạn | Ảnh hưởng tới kết luận |
|---|---|---|
| LIM-01 | Không timeout, không bus recovery. SCL bị giữ vô hạn thì IP chờ vô hạn. Slave đang kéo SDA thấp lúc master reset có thể giữ bus thấp sau reset | T7 và probe reset chỉ chứng minh cho thời điểm reset đã chọn, không cho mọi thời điểm |
| LIM-02 | Không Fast-mode 400 kHz, multi-master, địa chỉ 10-bit, APB/AXI, FIFO | Ngoài phạm vi đã chốt; ở 400 kHz tỉ lệ 50/50 cho tLOW 1,25 µs, thấp hơn 1,3 µs của chuẩn |
| LIM-03 | Chỉ QDIV 1/2/250 được kiểm | Không suy ra mọi tỉ số tham số |
| LIM-04 | Formal chỉ 15 safety assertion ở QDIV 1/2 | Không chứng minh nội dung dữ liệu, liveness hay QDIV=250; dữ liệu được kiểm bằng scoreboard mô phỏng |
| LIM-05 | Timing bus đo trong mô phỏng số với pull-up lý tưởng | Không có thời gian sườn, điện dung, chiều dài dây hay nhiễu |
| LIM-06 | Mô phỏng timing sau route (SDF) chưa hoàn tất; không nạp và đo trên board thật | Demo dùng mô phỏng RTL mức board (XSim), timing tĩnh lấy từ report Vivado X009 |
| LIM-07 | Chưa kiểm Vivado từ chối cấu hình tham số sai | `$fatal` chỉ được kiểm trong Icarus (6 control) |

Ngoài ra:
- Top demo chỉ dùng một byte. Nhiều byte và repeated START được kiểm ở mức lõi, không có demo mức board cho hai tính năng này.
- Mô hình EEPROM không đại diện toàn bộ hành vi của một IC cụ thể.
- Seed, ma trận T17 và các probe là những cấu hình và kích thích đã chạy, không phải chứng minh vét cạn. Chưa đo branch/statement/toggle coverage.

## 9. Kết luận và hướng phát triển

Nhóm đã có một lõi IP I2C Master tham số hoá và môi trường kiểm chứng gồm:
- mô phỏng tự kiểm tra với năm mô hình slave;
- hai monitor đọc trực tiếp dây bus;
- 15 assertion và formal;
- mô phỏng mức chân của top Basys 3;
- các thử nghiệm cài lỗi.

Trên RTL cuối (SHA256 `f7b87e1f…`), lượt X016 đạt 21 nhóm test với ba seed (2067/2060/2054 phép kiểm, mỗi seed 148 giao dịch). Timing bus đạt cả 11 phép kiểm Standard-mode, gồm chu kỳ SCL, tSU;DAT, tHD;DAT và tVD. Board Icarus đạt 10 và board XSim đạt 17 phép kiểm, SVA không vi phạm. Formal chứng minh 15 thuộc tính an toàn ở QDIV1/2. Build Vivado X009 trên cùng RTL đạt timing nội bộ 100 MHz (WNS +5,262 ns) và tạo được bitstream.

Các thử nghiệm cài lỗi cho thấy bộ kiểm chứng phát hiện được sai lệch thật:
- Lỗi "bỏ NACK byte ghi cuối" lọt qua toàn bộ testbench trước X016 và chỉ bị T21 bắt.
- Lỗi đổi SDA trễ 5 µs chỉ bị monitor tVD mới phát hiện ở đúng thông số vi phạm.
- Ở mốc T005, kiểm trực tiếp từ slave bắt được lỗi ACK cuối tại T9, trong khi các kiểm chức năng cũ vẫn qua.

Giới hạn còn lại của lõi A nằm ở mục 8: chưa có mô phỏng SDF hoàn tất, không đo trên board thật, formal chưa phủ QDIV=250 và liveness. Hướng phát triển gồm mô phỏng SDF đầy đủ, thử trên board thật khi có điều kiện, demo EEPROM nhiều byte, timeout và bus recovery. Với lõi A, các mở rộng 400 kHz, APB/AXI hay multi-master cần đặc tả và tiêu chí kiểm chứng riêng, chưa làm trong đợt này.

Lõi B của Trần Đình Khâm (chương 7) hiện thực độc lập các hướng đó:
- APB3 và tập thanh ghi, ngắt, lọc nhiễu;
- Fast-mode đạt UM10204 (381,7 kHz);
- phát hiện mất phân xử A1–A6.

Khi nhóm chạy lại, lõi B đạt 19/19 test trên RTL và netlist, và đạt timing 100 MHz sau route OOC (WNS +3,430 ns). Việc còn lại của lõi B:
- xử lý các giới hạn R01–R03;
- làm top board và bitstream;
- đưa log Verilator/coverage vào minh chứng của nhóm.

## 10. Phụ lục và tái lập

### 10.1 Chạy lại mô phỏng

Lệnh tái lập kết quả hiện tại, chạy tại thư mục gốc IP. Runner chép nguồn vào thư mục ASCII mới trên `D:`, không ghi `sim_out` chung, nên không cần khoá `sim_out`. Mỗi lần chạy tạo bộ evidence mới có timestamp, không ghi đè lượt trước.

```powershell
py -I sim/verify_x016.py
py -I sim/run_board_xsim.py --task-id X016
```

- Lệnh thứ nhất chạy IP seed 1/42/2026 (đủ T1–T21), board Icarus, ba probe, 6 control timing (1 đúng, 5 lỗi), 5 control RTL cài lỗi, 6 cấu hình sai, formal QDIV1/2. Kết quả ghi ở `evidence/X016-final-<timestamp>-summary.json`; đạt khi `result` là `X016_REGRESSION_PASSED` và `failures` rỗng. Lượt X016 mất khoảng 6–7 phút trên laptop.
- Lệnh thứ hai chạy board Vivado XSim RTL, cần Vivado 2023.2 ở đường dẫn ASCII như trong script. Đạt khi có `BOARD_XSIM_PASSED` và `SVA: 0 violations`.
- Log control cài lỗi có chữ ERROR/FAILED và mã khác 0 là kết quả chủ ý, không phải lỗi hồi quy.

Chạy nhanh một testbench bằng script cũ (ghi đè `sim/sim_out`):

```powershell
.\sim\run_sim.bat ip
$LASTEXITCODE
.\sim\run_sim.bat board
$LASTEXITCODE
```

Script này chạy seed mặc định. Đạt khi có `ALL TESTS PASSED` hoặc `BOARD TEST PASSED`, mã 0 và SVA 0.

### 10.2 Tái tạo hình và thử mã thoát (mốc lịch sử T003/T005)

Hai hình T9/T12 và script kiểm mã thoát dưới đây dùng VCD và bản sao lỗi của T005, nguồn trước X007. Giữ lại để tái tạo đúng hình trong báo cáo.

```powershell
py -I sim/plot_vcd.py evidence/T005-ip.vcd --case T9 --output evidence/fig/T003-T9.png --json evidence/T003-T9.json
py -I sim/plot_vcd.py evidence/T005-ip.vcd --case T12 --output evidence/fig/T003-T12.png --json evidence/T003-T12.json
.\evidence\fault\T005-check-exits.ps1
```

Lệnh cuối tạo/chạy bản sao lỗi và ghi vào sim_out, cần giữ khoá khi chạy. Nó không sửa RTL nguồn. Bản lưu trước sửa T005 nằm trong `_backup/20261203-1244/`; diff và hash phục vụ review nằm trong changes.diff và validation.

### 10.3 Tổng hợp và formal

```powershell
yowasp-yosys -s fpga/yosys_estimate.ys
yowasp-yosys -s formal/i2c_formal.ys
```

Trên máy đã chạy T009, executable nằm ở `$env:APPDATA\Python\Python314\Scripts\yowasp-yosys.exe`; có thể gọi bằng `& "$env:APPDATA\Python\Python314\Scripts\yowasp-yosys.exe" -s formal/i2c_formal.ys`. Nếu executable không ở PATH, dùng đường dẫn cài đặt đang có; không xem lỗi gọi công cụ là kết quả FAIL của thiết kế. Formal đạt khi có `Induction step proven: SUCCESS!` và không có lỗi chứng minh. Script mặc định chạy QDIV=2; `verify_x016.py` tự tạo thêm bản QDIV=1. Lượt X009 build Vivado trên RTL hiện tại ([hồ sơ](../evidence/X009-summary.json)); mốc T004 đã chạy Vivado trên bản sao đường dẫn ASCII. Trên máy này dùng Vivado 2023.2 cài ở đường dẫn ASCII, thư mục làm việc `D:/i2c_build`, wrapper T004-run-build.tcl. Bản cài trong APP có đường dẫn Unicode làm synthesis không đọc được thư viện khi dùng junction D:/Xilinx; log lượt lỗi đã giữ. Bản sao công cụ ASCII hoạt động, không thay đổi bản cài gốc. Chỉ chép đúng report/tệp kết quả về thư mục dự án; không đồng bộ gương.

### 10.4 Danh mục minh chứng chính

| Nhóm minh chứng | Tệp |
|---|---|
| Kiểm chứng cuối X016 | [Hồ sơ](../evidence/X016-final-20261205-150222-summary.json), [summary](../evidence/X016-final-20261205-150222-summary.json), [validation](../evidence/X016-final-20261205-150222-summary.json), diff; review chéo đạt và chạy lại độc lập ([C003](../evidence/C003-mutants-20261205-150321-summary.json)) |
| Sửa RTL X007 | Hồ sơ, summary; review chéo đạt (C002); số hồi quy X007 nay là mốc lịch sử |
| Baseline trước sửa, lịch sử | IP T001, board T001, hai VCD tương ứng, toolchain/hash |
| Hồi quy T005, lịch sử | IP, board, hai VCD PASS |
| Trước/sau cài lỗi | X016: [16 control](../evidence/X016-final-20261205-150222-summary.json); C003: [mutant late_data](../evidence/C003-mutants-20261205-150321-mut-late-data.log), [fast_clk](../evidence/C003-mutants-20261205-150321-mut-fast-clk.log), [final_nack TB cũ](../evidence/C003-mutants-20261205-150321-mut-final-nack-tb-truoc-X016.log) / [TB X016](../evidence/C003-mutants-20261205-150321-mut-final-nack-tb-X016.log). Lịch sử T005: T9 cũ, T9 mới, log lỗi toàn cục và validation |
| Hình dạng sóng | Hai PNG T9/T12, hình board B1–B4 trong evidence/fig/, JSON/.gtkw tương ứng và [ghi chú](hinh_dang_song_va_anh_xa_test.md) |
| Tổng hợp Yosys | Hai report fpga/yosys_*_stat.rpt chạy lại trên RTL hiện tại; log C002 |
| Vivado nguồn hiện tại | [Hồ sơ X009](../evidence/X009-summary.json), report X009-post_route_*, [bitstream](../evidence/X009-basys3_top.bit), [provenance](../evidence/X009-summary.json) |
| Mô phỏng board XSim | [Summary X016](../evidence/X016-xsim-20261205_150223-summary.json), [log X016](../evidence/X016-xsim-20261205_150223-rtl-xsim.log); lượt đầu X010, quan sát GUI X011 |
| Formal | X016: [QDIV1](../evidence/X016-final-20261205-150222-formal-q1.log), [QDIV2](../evidence/X016-final-20261205-150222-formal-q2.log), induction SUCCESS độ dài 23/30. Mốc lịch sử T009 QDIV=2 |
| Hồi quy sạch, mốc lịch sử | IP T009: 733 phép kiểm; board T009: 10 phép kiểm; nguồn trước X007 |
| Vivado mốc nguồn trước X007 | Log build, toàn bộ report T004-*, bitstream, netlist/SDF và summary JSON |
| Lõi B (mở rộng) | Nguồn [`loi_B/`](../loi_B/README.md); minh chứng kiểm tra chéo [`loi_B_kiem_tra/`](../loi_B_kiem_tra/README.md): log mô phỏng chạy lại, report Vivado, SHA256 nguồn |
| Board thật / XSim sau route (SDF) | Board thật: không nằm trong phạm vi đã chốt. SDF: mới thăm dò, chưa hoàn tất (X010 timing-partial) |

Thư mục nop-bai là gói đối chiếu của T004, nguồn trước X007, chỉ còn giá trị lịch sử. Gói nộp cho RTL hiện tại là X017-goi-nop-20261205-013101: 263 tệp có SHA256 trong MANIFEST, review chéo đạt (C004). Bitstream hiện tại trong gói là `evidence/X009-basys3_top.bit`. Định dạng Word/PDF/slide chờ nhóm chốt. [Hướng dẫn nghiên cứu và chạy thử](huong_dan_nghien_cuu_va_chay_thu.md) trình bày trình tự quan sát và những thử nghiệm còn đề xuất.

### 10.5 Kịch bản trình bày khoảng sáu phút

| Thời lượng | Nội dung |
|---|---|
| 1 phút | Mục tiêu, open-drain, kiến trúc FSM/bộ chia và hai tốc độ clock khác nhau |
| 1 phút | B1 ghi 5A, B2 đọc lại trên LED; B3 địa chỉ sai và LED lỗi |
| 1 phút | Hình T9: địa chỉ thanh ghi, Sr, tám byte và NACK cuối |
| 1 phút | Hình T12, T21 và cài lỗi: dừng đúng khi NACK; lỗi NACK byte cuối lọt testbench cũ, bị T21 bắt |
| 1 phút | Bảng timing bus 11 thông số, Vivado X009, giới hạn formal/SDF/board thật |
| 1 phút | Lõi B (Khâm): APB3 và thanh ghi, Fast-mode, A1–A6, kết quả chạy lại và Vivado, so sánh với lõi A |

Hai thành viên cần tự mở được log/VCD và giải thích ai điều khiển SDA ở bit thứ chín. Hoàng trình bày lõi A (năm phút đầu), Khâm trình bày lõi B (phút cuối).


