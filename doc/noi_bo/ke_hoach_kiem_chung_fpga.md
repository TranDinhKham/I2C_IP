# Kế hoạch nghiên cứu và kiểm chứng lõi I2C Master bằng mô phỏng và tổng hợp

> **Vivado nguồn hiện tại — X009, 04/12/2026:** Đã build đúng RTL SHA256 `f7b87e1f2a0895a5e3f800bac042dbb6dd7804eefcb7e49b5656235f5a25ce74`, mã 0; IP OOC **89 LUT/76 FF**, top routed **93 LUT/85 FF**, WNS **+5,262 ns**, WHS **+0,174 ns**, TNS/THS **0**, DRC/methodology **0**. [Report, artifact và phạm vi timing](../../evidence/X009-summary.json), [summary/hash](../../evidence/X009-summary.json). Kết quả timing vẫn theo XDC hiện tại với I/O false path; chưa có số đo board hoặc XSim sau route.

> **Ghi chú 05/12/2026:** đây là kế hoạch lập ngày 03/12. Các số T001/T005/T004 trong tệp là mốc lịch sử của nguồn trước X007. Kết quả hiện tại là X016 (kiểm chứng) và X009 (Vivado) trên RTL `f7b87e1f…`, xem [báo cáo](../bao_cao_do_an.md) mục 5–6.

> **Phiên bản nguồn — 04/12/2026:** Các bảng T004/T005/T009 và tọa độ dòng mã lịch sử bên dưới thuộc nguồn trước X007; kết quả nguồn hiện tại nằm trong cập nhật X009 ở đầu tài liệu. RTL chính hiện đã sửa tick stretching và testbench đã bổ sung T17–T20; xem hồ sơ X007 cho hash, hồi quy/formal mới và giới hạn. X009 đã có build Vivado/tài nguyên/timing sau route cho đúng hash RTL X007; xem [kết quả X009](../../evidence/X009-summary.json). Các bảng T004 bên dưới vẫn là số lịch sử. Các nhận xét về phần test còn thiếu ở mốc cũ cần đối chiếu cập nhật X007.

**Nhóm 11 · Ngô Việt Hoàng (23200086) và Trần Đình Khâm (23200044)**  
Môn Thiết kế vi mạch số và lõi IP · Cập nhật sau T001/T005/T003 ngày 03/12/2026

**Phương án đã chốt ngày 03/12/2026.** Kiểm chứng sâu bằng mô phỏng và formal, giữ báo cáo tổng hợp Yosys; T004 đã hoàn tất Vivado đến bitstream và timing sau route trên laptop. Hướng A đã triển khai trong T005 và được review chéo đạt: thêm kiểm số byte/NACK đọc trên bus, cơ chế mã thoát và ca 255 byte. Không mở rộng top demo trong đợt này. Hai hình T9/T12 và bảng chức năng–test đã tạo ở T003; xem [minh chứng dạng sóng](../hinh_dang_song_va_anh_xa_test.md).

## 1. Mục tiêu, điều kiện và tiêu chí hoàn thành

| Câu hỏi khi bảo vệ | Cách trả lời bằng thực nghiệm | Bằng chứng cần giữ |
|---|---|---|
| Sau khi gạt công tắc và nhấn nút, board được thiết kế để làm gì? | Kích thích các chân của `basys3_top`, gắn mô hình thiết bị I2C vào SCL/SDA, quan sát giao dịch và LED | Log board, ảnh B1–B3, bảng giải mã địa chỉ và dữ liệu |
| Lõi có thực hiện được đầy đủ những giao dịch đã đăng ký? | Chạy testbench của riêng IP với ghi/đọc, địa chỉ 7 bit, ACK/NACK và các trường hợp lỗi | Log IP, bảng đối chiếu ca kiểm thử, dạng sóng T9 và T12 |
| Thiết kế có thể ánh xạ lên FPGA nào và tốn bao nhiêu tài nguyên? | Tổng hợp riêng lõi, rồi triển khai top trên `xc7a35tcpg236-1` | Báo cáo Vivado ghi rõ top, part, phiên bản, bước sinh báo cáo và số LUT/FF |
| Logic bên trong top có đạt clock hệ thống 100 MHz? | Đọc báo cáo timing sau route với clock 10 ns, kiểm tra setup, hold, đường chưa được ràng buộc và các ngoại lệ | Báo cáo timing, XDC dùng cho lần chạy, bảng slack và phần giải thích phạm vi |
| Mức nào còn cần phần cứng? | Ghi rõ phạm vi của mô hình chân số và của kết quả triển khai | Mục giới hạn nêu việc nạp board, sườn lên thực, pull-up, dây nối và thiết bị thật còn chờ đo |

**Giả định để thảo luận.** Nhóm hiện có hai người, một laptop Windows i5‑13500H, RAM 16 GB và chưa có Basys 3. Lịch bên dưới giả định 5 buổi, mỗi buổi khoảng 2–3 giờ chủ động, có thể chia nhỏ. Thời gian tải/cài Vivado và thời gian xử lý lỗi phát sinh tính riêng. Phạm vi đã chốt ngày 03/12/2026: có bitstream và report Vivado trong bộ minh chứng; mô phỏng mức board được chấp nhận cho đề tài nghiên cứu lý thuyết. Demo/đo phần cứng là hướng phát triển ngoài phạm vi. Định dạng nộp và thông tin bìa để sau theo kế hoạch mới của nhóm.

## 2. Điểm xuất phát đã kiểm tra

| Hạng mục | Hiện trạng tại ngày lập kế hoạch |
|---|---|
| Lõi RTL | Single master, địa chỉ 7 bit, clock 100 MHz, SCL mục tiêu 100 kHz. Có đọc/ghi 1–255 byte, truy cập địa chỉ thanh ghi, repeated START và clock stretching. |
| Mô phỏng lõi | Baseline T001: 15 nhóm, 146 phép kiểm PASS, 73 giao dịch, 80 START gồm 7 Sr, 72 STOP. Mốc lịch sử T005: 16 nhóm T1–T16, 733 phép kiểm PASS, 75 giao dịch, 83 START gồm 8 Sr, 74 STOP. Một giao dịch bị reset giữa chừng. |
| Mô phỏng board | B1–B4, 10 phép kiểm PASS ở cả T001 và T005. Top vẫn demo một byte; đây là mô phỏng chân số, chưa đo board thật. |
| SVA A1–A15 | 15 assertion, 0 vi phạm ở hồi quy IP/board T005; xem hai log ở trên và [sva.md](../sva.md). |
| Formal Yosys | [Script](../../formal/i2c_formal.ys) dùng SAT k-induction ở QDIV=2. T009 đã chạy lại script QDIV=2 bằng Yosys 0.71, SUCCESS ở độ dài 20, mã thoát 0. QDIV=1 là số lịch sử trong [sva.md](../sva.md); QDIV=250 chưa có chứng minh quy nạp hoàn tất. |
| Tổng hợp Yosys | Báo cáo hiện có ghi lõi riêng dùng 132 LUT, 76 FF; top demo dùng 117 LUT, 85 FF. Các đầu vào cố định trong top cho phép công cụ lược bỏ phần logic nhiều byte và truy cập thanh ghi. |
| Vivado và phần cứng | T004 đã chạy Vivado 2023.2, part xc7a35tcpg236-1: top sau route 89 LUT/85 FF, WNS +5.271 ns, WHS +0.139 ns, TNS/THS 0; DRC và methodology 0 vi phạm; đã tạo bitstream. Timing, utilization, bitstream, summary. Chưa chạy XSim/nạp board thật. |
| Dung lượng | Kiểm tra dung lượng thực tế và yêu cầu bộ cài trước khi chọn ổ; chưa đo lại trong phiên T001/T005. |

Đọc theo thứ tự [đặc tả IP](../spec.md), [cách nối công tắc và LED](../../fpga/basys3_top.v), [testbench board](../../tb/tb_basys3_top.sv), [testbench IP](../../tb/tb_i2c_master.sv), [báo cáo tài nguyên hiện có](../resource_estimate.md). Khi đưa số liệu vào báo cáo, ghi rõ đó là số nhóm test, số phép kiểm, hay số giao dịch. Một giao dịch có thể được kiểm bằng nhiều điều kiện.

## 3. Buổi 1 · Tái lập kết quả trên laptop

1. Mở PowerShell tại thư mục `i2c_master_ip`. Nếu đang đứng ở thư mục môn học, chạy `Set-Location -LiteralPath '.\i2c_master_ip'`. Kiểm tra có `rtl`, `sim`, `tb`, `fpga` và `doc`.
2. Chạy hai lệnh sau. Thư mục `evidence` là nơi đề xuất giữ minh chứng của nhóm. Ghi ngày hoặc mã lần chạy trước khi so sánh hai phiên bản.

```powershell
New-Item -ItemType Directory -Force -Path '.\evidence' | Out-Null
.\sim\run_sim.bat ip    2>&1 | Tee-Object -FilePath '.\evidence\ip-baseline.log'
.\sim\run_sim.bat board 2>&1 | Tee-Object -FilePath '.\evidence\board-baseline.log'
```

3. Với nguồn sau T005 (mốc lịch sử; nguồn hiện tại chạy `sim/verify_x016.py`, xem báo cáo mục 9.1), tìm `ALL TESTS PASSED (733 kiem tra)` và `BOARD TEST PASSED (10 kiem tra)`, SVA 0 vi phạm, đồng thời không có `ERROR`, `FAILED`, `TIMEOUT`. Hai script đúng phải trả mã 0; T005 đã thử FAIL/TIMEOUT trả mã 1 bằng `$fatal` và kiểm mã trả về của `vvp` (validation). Baseline gốc có SVA là 146/10 theo log T001 đã giữ riêng; không dùng 145/9 cũ.
4. Kiểm tra hai VCD mới trong `sim/sim_out/`. Chép hai VCD sang thư mục minh chứng nếu sắp sửa RTL hoặc testbench. Lần chạy sau sẽ ghi lại các tệp cùng tên. Lưu phiên bản Icarus và định danh mã nguồn bằng commit nếu có, hoặc bản sao mã nguồn ứng với lần chạy.
5. Mở dạng sóng bằng `.\sim\run_sim.bat board wave` hoặc `.\sim\run_sim.bat ip wave`. Nếu log đạt nhưng cửa sổ xem sóng không mở, có thể mở trực tiếp VCD tương ứng bằng GTKWave. Script hiện thử tìm Icarus trong PATH rồi dùng đường dẫn dự phòng dưới `C:\iverilog`.

**Điều kiện chuyển buổi.** Một thành viên chạy được từ đầu, thành viên kia mở được cả hai VCD và tìm được dòng kết quả trong từng log. Nếu lỗi, giữ log của lần lỗi, xác định dừng ở biên dịch, thực thi hay mở VCD, rồi sửa đúng bước đó.

## 4. Buổi 2 · Quan sát thao tác bằng mô phỏng mức board Basys 3

Mô hình gồm người dùng giả lập → chân công tắc/nút nhấn → module `basys3_top` → hai chân SCL/SDA → mô hình slave 0x50. Dữ liệu phản hồi đi qua chân SDA rồi về LED. Testbench hiện chạy một kịch bản đã lập trình. Để thử thao tác khác, thay kích thích trong testbench rồi chạy lại.

**Các chân cần thuộc.** `SW[15]` chọn đọc/ghi, `SW[14:8]` chọn địa chỉ 7 bit, `SW[7:0]` mang byte ghi. BTNC phát yêu cầu sau chống dội, BTNU reset. `LED[7:0]` hiển thị byte vừa đọc, LED13 báo bận, LED14 giữ trạng thái hoàn tất và LED15 báo lỗi ACK. Trên cấu hình board, JA1 mang SCL, JA2 mang SDA. Trong mô phỏng, hai đường có pull-up số và mỗi bên có thể kéo xuống hoặc thả đường dây.

| Ca | Thao tác đã có trong testbench | Dấu hiệu đạt và cách giải thích |
|---|---|---|
| B1 · Ghi | Đặt SW = `0x505A`, nhấn BTNC có rung | Một giao dịch duy nhất. START → `0xA0` → ACK → `0x5A` → ACK → STOP. Bộ nhớ của slave nhận `0x5A`. LED15 tắt. |
| B2 · Đọc lại | Đặt SW = `0xD05A`, nhấn BTNC | START → `0xA1` → ACK từ slave → dữ liệu `0x5A` → NACK từ master → STOP. LED thấp hiện `0x5A`. LED15 vẫn tắt vì master chủ động kết thúc đọc. |
| B3 · Sai địa chỉ | Đặt SW = `0x5133`, yêu cầu ghi tới địa chỉ 0x51 | Byte địa chỉ trên dây là `0xA2`. Ở xung thứ chín, SDA ở mức cao. Master phát STOP, LED15 sáng và bộ nhớ của slave 0x50 giữ giá trị trước đó. |
| B4 · Reset | Nhấn BTNU sau lỗi | Kiểm tra LED trạng thái về 0. Đánh dấu thời điểm reset trên sóng và phân biệt với thao tác nhấn BTNC bắt đầu giao dịch. |

**Cách dựng hình trong GTKWave**

1. Mở `tb_basys3_top.vcd`, thêm `btnC`, `btnU`, `sw`, `dut.start_pulse`, `scl`, `sda` và `led`. Chọn hexadecimal cho hai bus 16 bit. Đầu tiên nhìn toàn bộ, rồi phóng to từng giao dịch.
2. Trong VCD gốc đã kiểm tra, công tắc đổi cho B1 ở **2,000 µs**, B2 ở **206,415 µs**, B3 ở **410,825 µs** (dấu phẩy thập phân). Đây là lúc đổi SW. START trên SDA đến sau khi nhấn nút và qua chống dội. Các mốc có thể dịch khi thay testbench.
3. Chụp hình toàn cảnh B1–B3 cho thấy kết quả ở LED. Chụp thêm một hình phóng to B1 hoặc B3, đặt con trỏ ở xung SCL thứ chín. Đọc tám bit từ trái qua phải khi SCL cao, MSB trước, rồi xác định ACK/NACK. Địa chỉ 7 bit `0x50` tạo ra byte `0xA0` khi ghi và `0xA1` khi đọc.
4. Mỗi ảnh ghi rõ tên test, tín hiệu, đơn vị thời gian, giá trị mong đợi, giá trị quan sát và một câu kết luận. Lưu cấu hình tín hiệu GTKWave thành tệp `.gtkw` nếu muốn mở lại đúng góc nhìn khi bảo vệ.

**Điều kiện đạt.** Cả hai thành viên chỉ ra được một lần nhấn tạo đúng một giao dịch, đọc được byte địa chỉ trên dây, và giải thích được vì sao NACK cuối B2 là hợp lệ trong khi NACK ở B3 làm sáng LED lỗi.

## 5. Buổi 3 · Kiểm chứng chức năng của lõi và chọn hình cho báo cáo

| Chức năng | Test hiện có | Đại lượng cần đối chiếu |
|---|---|---|
| Đọc/ghi trực tiếp, chọn đúng slave | T1–T3 | Byte đọc lại bằng byte đã ghi, gồm `0x00`, `0xFF` và dữ liệu ngẫu nhiên |
| Xử lý sai địa chỉ và hồi phục | T4, T14 | Có `ack_err`, giao dịch dừng, lần đọc sai địa chỉ không sinh byte hợp lệ |
| Slave giữ SCL thấp | T5 | Master chờ SCL lên và dữ liệu vẫn đúng. Lần chạy gốc ghi 200,4 µs cho giao dịch ghi thường và 230,4 µs cho ca có stretching |
| Yêu cầu khi bận và reset giữa giao dịch | T6, T7 | Lệnh mới khi bận bị bỏ qua. Với thời điểm reset đã thử, bus được thả và giao dịch tiếp theo thành công |
| Ghi/đọc nhiều byte, con trỏ EEPROM | T8–T11, T13 | Số lần `wdata_taken` hoặc `rdata_valid` phù hợp, dữ liệu đúng vị trí, repeated START xuất hiện khi đọc thanh ghi; sau mỗi lần đọc thành công còn kiểm số byte và NACK cuối từ slave giải mã bus |
| NACK giữa giao dịch ghi | T12 | Yêu cầu 5 byte, slave từ chối byte thứ 3. Master dừng trước byte thứ 4, báo lỗi và thả bus |
| Biên của tham số độ dài | T15, T16 | `nbytes = 0` được xử lý như 1 byte. T16 đã ghi/đọc 255 byte, kiểm toàn bộ dữ liệu, bắt tay, bộ đếm slave và byte bảo vệ; log T005. |

**Hình ưu tiên 1 – T9, đọc 8 byte từ EEPROM.** Trong VCD T005, cạnh lệnh/done ở **11,882885–12,914915 ms**; hình đã sinh dùng cửa sổ **11,883395–12,914415 ms** theo START/STOP. Mốc và dữ liệu trùng T001: JSON T9, đối chiếu, [PNG](../../evidence/fig/T003-T9.png). Tìm `slave_addr=0x54`, `rw=1`, `use_reg=1`, `reg_addr=0x10`, `nbytes=8`. Thêm SCL, SDA, `rdata` và `rdata_valid`. Trình bày chuỗi START → `0xA8` → ACK → `0x10` → ACK → repeated START → `0xA9` → ACK → 8 byte → STOP. Chỉ ra master ACK bảy byte đầu và NACK byte cuối. Dữ liệu phải khớp 8 byte đã ghi ở T8. Dùng hai khung nhìn nếu một ảnh khó thấy cả repeated START và byte cuối.

**Hình ưu tiên 2 – T12, lỗi ở byte thứ ba.** Trong VCD T005, cạnh lệnh/done ở **13,786705–14,212425 ms**; hình dùng **13,787215–14,211925 ms** (JSON T12, [PNG](../../evidence/fig/T003-T12.png)); đã đối chiếu trùng T001, tìm `slave_addr=0x3C`, `rw=0`, `nbytes=5`. Ba byte xuất hiện là `A1 A2 A3`. Slave từ chối `A3`, nên giá trị cuối được chấp nhận là `A2`. Testbench đếm 37 cạnh lên SCL trong cửa sổ đo. Trong đó có 9 cạnh cho địa chỉ, 27 cạnh cho ba byte kèm ACK/NACK và 1 cạnh khi thả SCL để tạo STOP. Cạnh cuối là đặc điểm của cách đếm trong testbench này.

**Bảng timing đã tái lập.** Log T001 và T005 cho kết quả giống nhau; xem bảng đầy đủ trong [ghi chú dạng sóng](../hinh_dang_song_va_anh_xa_test.md#4-bảng-timing-đo-trên-bus). Đặt hai con trỏ trên đoạn truyền ổn định, tránh đoạn stretching nếu đang đo chu kỳ danh định. Ở lần chạy gốc, monitor ghi `tLOW(min) = 5,00 µs`, `tHIGH(min) = 5,01 µs` và SCL xấp xỉ 99,9 kHz. Đưa vào báo cáo cả ngưỡng được kiểm và điều kiện đo. Có thể bổ sung hold của START, setup của STOP, setup của repeated START và thời gian bus rảnh từ log. Ghi rõ đây là số đo trên bus số trong mô phỏng với clock hệ thống 100 MHz.

**Điều kiện đạt.** Có log tái lập, ít nhất hai hình chú thích T9/T12, bảng ánh xạ chức năng–test và giải thích được thiết bị nào điều khiển SDA ở bit thứ chín.

## 6. Buổi 4 · Tổng hợp và triển khai trong Vivado

**Đã thực hiện T004 ngày 03/12/2026.** Log có BUILD_SUCCESS, Bitgen thành công và mã thoát 0. Lõi OOC: 98 LUT/76 FF; top sau route: 89 LUT/85 FF. WNS +5,271 ns, WHS +0,139 ns, TNS/THS 0; DRC/methodology 0. Check_timing không có clock hoặc endpoint nội bộ chưa ràng buộc; 20 input/13 output được loại timing bằng false path, nên kết luận chỉ áp dụng phạm vi nội bộ đã phân tích. Fmax lõi 252,8 MHz là ước lượng OOC sau synthesis, có cảnh báo thiếu HD.CLK_SRC; không gọi là Fmax sau route. Chi tiết và link report nằm trong [báo cáo chương 6](../bao_cao_do_an.md#5-tổng-hợp-và-triển-khai-trên-fpga).

Công cụ chạy thành công từ một bản sao Vivado 2023.2 ở đường dẫn ASCII, dự án từ `D:/i2c_build`. Bản cài trong APP có Unicode dù đi qua junction D:/Xilinx vẫn lỗi đọc thư viện synthesis; đã giữ log lỗi đầu và tạo bản sao ASCII riêng. Bản cài gốc không thay đổi; wrapper và hash nguồn trong validation phục vụ chạy lại. Các bước dưới là hướng dẫn tái lập.

1. **Kiểm tra công cụ.** Mở môi trường lệnh Vivado, chạy `vivado -version`. Trong Tcl Console dùng `get_parts xc7a35tcpg236-1` để xác nhận đã cài hỗ trợ đúng chip. Nếu PowerShell thông thường chưa nhận lệnh, kiểm tra từ môi trường do Vivado thiết lập. Với laptop 16 GB, thực hiện một lần build tại một thời điểm. Nếu dung lượng cài hoặc thời gian tải là trở ngại, dùng máy lab có hỗ trợ đúng part và mang về report cùng phiên bản nguồn tương ứng.
2. **Chạy script hiện có.** Tại thư mục gốc IP, chạy `vivado -mode batch -source fpga/build.tcl`. Script tự tính đường dẫn từ vị trí Tcl. Nếu công cụ báo lỗi đường dẫn có dấu, thử trên một bản sao làm việc ở đường dẫn ngắn như `D:\i2c_lab\i2c_master_ip` và lưu lại bản nguồn đã build. [Script triển khai](../../fpga/build.tcl)
3. **Đọc kết quả theo hai thiết kế.** Phần đầu tổng hợp riêng `i2c_master` ở chế độ out-of-context. Phần sau chạy synthesis, placement, routing và tạo bitstream cho `basys3_top`. Ghi tên top ở đầu mỗi bảng. Lõi đầy đủ và top demo kích hoạt hai tập tính năng khác nhau.
4. **Rà soát clock và các ngoại lệ.** Kiểm tra clock hệ thống 10 ns tồn tại, đường setup/hold được phân tích, các đường chưa ràng buộc được giải thích. XDC hiện có `set_false_path` cho công tắc, nút và chân I2C. Rà từng nhóm với RTL. SCL/SDA đi qua bộ đồng bộ hai FF, còn bus công tắc nối vào thông tin giao dịch và phụ thuộc giả định người dùng đặt SW ổn định trước khi nhấn. Ghi giả định đó khi đánh giá timing. [Ràng buộc XDC](../../fpga/basys3.xdc)
5. **Đọc trạng thái sau route.** Mục tiêu clock nội bộ 100 MHz đạt khi các đường liên quan được ràng buộc đúng, worst setup slack và worst hold slack đều ≥ 0 ns, tổng vi phạm setup/hold bằng 0. Xem thêm trạng thái route, cảnh báo nghiêm trọng và DRC. Ghi lại đường xấu nhất cùng miền clock nếu có vi phạm.
6. **Lưu bộ kết quả của cùng một lần build.** Giữ script, XDC, log Vivado, báo cáo và bitstream. Nếu script dừng sớm, ghi lệnh lỗi và bước cuối đã thành công. Kiểm tra thời gian sửa tệp để tránh nhầm với kết quả của lần cũ.

| Tệp dự kiến trong `fpga/build/` | Nội dung cần lấy |
|---|---|
| `ip_utilization.rpt`, `ip_timing.rpt`, `ip_fmax.txt` | LUT/FF và ước lượng timing sau tổng hợp của lõi riêng. Ghi nhãn Fmax là giá trị ước lượng sau synthesis. |
| `post_route_utilization.rpt`, `post_route_util_hier.rpt` | Tài nguyên của top Basys 3 sau route và đóng góp theo khối nếu còn hierarchy |
| `post_route_timing.rpt`, `post_route_drc.rpt`, `post_route_io.rpt` | WNS/TNS, WHS/THS, DRC và gán chân của đúng part |
| post_route_clock_interaction.rpt | Kiểm tra tương tác clock và đường liên miền; đối chiếu clock thực của thiết kế. |
| post_route_methodology.rpt | Rà cảnh báo phương pháp/ràng buộc trước khi kết luận từ WNS/WHS. |
| post_route_power.rpt | Công suất **ước lượng**. Nếu nêu số, ghi điều kiện hoạt động/nguồn switching activity và mức tin cậy mà report cho biết. |
| `basys3_top.bit` | Bằng chứng tạo được cấu hình FPGA. Ghi riêng trạng thái nạp và thử trên board. |
| `basys3_top_timesim.v`, `basys3_top_timesim.sdf` | Netlist và độ trễ dùng cho XSim ở bước nâng cao |

**Trạng thái sau T004.** Đã có report Vivado và bitstream, không còn để ô timing sau route là chưa chạy. Giữ số Yosys riêng để so sánh phương pháp; công suất Vivado 0,073 W chỉ là ước lượng Low confidence, chưa có activity file. XSim có SDF và thử trên board vẫn chưa thực hiện.

## 7. Buổi 5 · Hoàn thiện phần bảo vệ

| Nội dung | Thời lượng gợi ý | Người trình bày cần làm được |
|---|---:|---|
| Bài toán và kiến trúc | 1 phút | Vẽ luồng lệnh → bộ chia tần/FSM → SCL/SDA → slave; giải thích cách kéo thấp và thả đường dây |
| Demo board | 2 phút | Mở VCD đã lưu, chỉ vị trí BTNC, một giao dịch ghi, kết quả đọc trên LED và phản ứng khi sai địa chỉ |
| Hai ca lõi IP | 2 phút | Chỉ repeated START ở T9 và thời điểm ngừng gửi sau NACK ở T12 |
| Tài nguyên, timing và giới hạn | 1–2 phút | Nêu công cụ, top, bước sinh số liệu, phân biệt clock hệ thống 100 MHz với SCL 100 kHz, chỉ rõ phần cần thử vật lý |

**Bộ nộp đề xuất** gồm mã RTL/testbench và script, hai log mô phỏng, hai VCD hoặc cấu hình GTKWave kèm hướng dẫn tái tạo, 3–4 hình có chú thích, bảng yêu cầu–test, báo cáo tổng hợp và danh sách phần đã/chưa thử. Nếu đã chạy Vivado, thêm báo cáo sau route và bitstream theo yêu cầu giảng viên. Thử lại các lệnh từ một thư mục sạch trước ngày nộp. Nếu thời gian trình bày ngắn, giữ B1/B2 và một ca lỗi để người nghe vẫn thấy cả đường đi lẫn đường về của dữ liệu.

**Phân công đề xuất cho hai thành viên.** Người A phụ trách mô hình board, demo B1–B4 và chọn góc nhìn GTKWave. Người B phụ trách T9/T12, Vivado và bảng số liệu. Cuối buổi 3 đổi vai, mỗi người chạy lại phần người kia và ghi câu hỏi. Nhóm tự chốt tên phụ trách theo lịch học. Nếu chỉ còn hai buổi, buổi đầu ưu tiên mô phỏng + dạng sóng, buổi sau ưu tiên Vivado + báo cáo; hoãn phần mở rộng.

## 8. Hướng phát triển theo giá trị thực nghiệm

### A. Tăng độ tin cậy của bộ kiểm chứng · đã chọn và triển khai

Nhóm chốt hướng A ngày 03/12/2026; T005 đã thực hiện; review chéo đạt và chuyển `done` lúc 14:40 ngày 03/12/2026. Không sửa RTL hoặc top demo.

- Kiểm số byte thực sự do slave gửi và NACK cuối sau mỗi lần đọc thành công tới cả ba slave. Bước này tăng từ 146 lên 214 phép kiểm (log).
- Thêm T16 ghi/đọc 255 byte từ 0x00, mẫu `i ^ 0x5A`; đối chiếu toàn bộ dữ liệu, bắt tay và byte bảo vệ. Hồi quy cuối đạt 733 phép kiểm IP và 10 phép kiểm board, SVA 0 (IP, board).
- Cho FAIL/TIMEOUT trả mã 1 và kiểm bằng cài lỗi trên bản sao; nguồn đúng trả 0. Với lỗi chỉ tại T9, bản cũ chỉ thất bại do tổng SVA, còn bản mới bắt trực tiếp NACK cuối; [minh chứng trước/sau](../sva.md#51-minh-chứng-trướcsau-cho-ack-byte-cuối-t005), mã thoát.

Ca thay đổi vị trí/độ dài stretching chưa bổ sung; T5 vẫn giữ mô hình stretching hữu hạn hiện có. Đây là phần có thể làm sau, không nằm trong phạm vi T005 đã chốt.

### B. Mô phỏng sau route bằng XSim · ưu tiên khi mục tiêu là sát FPGA nhất

Điều kiện đầu vào là đã route được top, có netlist và SDF cùng lần build. Tạo một testbench cho netlist, chỉ dùng các cổng ngoài của DUT, mô hình slave và một monitor trên SCL/SDA. Kịch bản nhỏ nhất hữu ích là reset → ghi `0x5A` → đọc lại → kiểm LED → gửi sai địa chỉ → kiểm cờ lỗi.

1. Dùng netlist làm DUT và chọn các thư viện mô phỏng Xilinx theo flow của Vivado. Kiểm tra tên instance gắn SDF và log xác nhận annotation. Kiểm tra cách dùng `glbl`/global reset của flow và giữ stimulus reset đủ lâu sau giai đoạn khởi động.
2. Testbench board RTL dùng `DB_CNT=200` và nhấn/nhả ổn định 20 µs. Netlist của cấu hình mặc định dùng `DB_CNT=1_000_000` tại 100 MHz, tương đương 10 ms. Với netlist này, bỏ override tham số của DUT, giữ nhấn **và nhả** lâu hơn 10 ms mỗi lần, điều chỉnh các timeout tương ứng. Chọn số ca ít để thời gian chạy vừa sức laptop.
3. Bỏ tham chiếu nội bộ như `dut.u_i2c.state` và `dut.start_pulse` khỏi testbench netlist. Kiểm tra số lần START, dữ liệu, ACK/NACK và LED bằng chân ngoài. Bộ nhớ bên trong mô hình slave vẫn thuộc môi trường kiểm thử.
4. So sánh kết quả chức năng với B1–B3, lưu log, tên corner và dấu hiệu SDF đã được áp dụng. Chẩn đoán cảnh báo timing theo vị trí và thời điểm; nếu chỉ chạy được mô phỏng chức năng thì ghi đúng mức đã chạy. [AMD UG900 – Post-Implementation Simulation](https://docs.amd.com/r/en-US/ug900-vivado-logic-simulation/Post-Implementation-Simulation)

### C. Demo EEPROM nhiều byte · ưu tiên khi muốn trình diễn phần riêng của nhóm

Giữ lại demo một byte làm mốc hồi quy. Đề xuất thêm chế độ demo riêng hoặc module top riêng, chốt lựa chọn với nhóm trước khi sửa. Ví dụ BTNC phát lệnh đọc 8 byte từ địa chỉ thanh ghi `0x10` của slave `0x54`; mỗi `rdata_valid` chốt một byte vào bộ đệm 8 phần tử; ba công tắc chọn byte hiển thị trên tám LED. Chốt địa chỉ, cách khởi tạo dữ liệu mẫu, và hành vi nếu người dùng nhấn khi đang bận.

> **Trạng thái (05/12/2026): đã làm ở mức mô phỏng, theo hướng module top riêng.** `fpga/basys3_top_reg.v` + `fpga/basys3_reg.xdc`; `basys3_top.v` không đổi. Các lựa chọn đã chốt:
> - Địa chỉ thanh ghi không cố định: BTNL chốt `SW[7:0]` (chỉ khi lõi rảnh).
> - Dữ liệu mẫu: BTNR ghi 8 byte `SW[7:0]`, `SW[7:0]+1`, …, `+7`, dùng cơ chế `wdata_taken`.
> - Nhấn khi đang bận: lõi bỏ qua `start`, top không đổi trạng thái.
>
> Đối chiếu điều kiện nghiệm thu (`tb/tb_basys3_top_reg.sv`, R1–R6, 36 phép kiểm PASS, SVA 0): đúng một repeated START (đếm trên dây); tám byte khác nhau A0..A7; cả tám giá trị đúng trên LED khi gạt SW[2:0]; báo lỗi khi slave 0x51 vắng; đọc hợp lệ sau lỗi; hồi quy IP và demo cũ chạy lại đạt. Tài nguyên ước lượng bằng Yosys: `fpga/yosys_top_reg_stat.rpt` (269 LUT / 231 FF). **Chưa build Vivado, chưa có bitstream** cho top này: `vivado -mode batch -source fpga/build.tcl -tclargs reg`.

**Điều kiện nghiệm thu.** Testbench mức board thực hiện thao tác qua công tắc/nút, thấy đúng một repeated START, nhận đủ tám byte khác nhau, chọn được cả tám giá trị đúng trên LED, báo lỗi nếu slave vắng mặt và vẫn chạy được giao dịch hợp lệ sau lỗi. Chạy lại testbench IP và demo cũ. Nếu tổng hợp top mới, lập bảng tài nguyên riêng.

**Thứ tự chọn.** Nếu chỉ còn một buổi phát triển sau baseline, chọn A để củng cố đánh giá lõi. Nếu giảng viên coi trọng kiểm chứng sau triển khai và đã có Vivado, chọn B. Nếu yêu cầu chính là một demo trực quan làm rõ lợi ích của repeated START, chọn C. Các hướng AXI/APB, multi-master hoặc 400 kHz có thể để sau khi hoàn tất các tiêu chí môn học.

## 9. Khi kết quả khác dự kiến

| Triệu chứng | Kiểm tra đầu tiên | Điều kiện để tiếp tục |
|---|---|---|
| Script kết thúc nhanh nhưng chưa thấy PASS | Đọc log biên dịch, timeout và thời điểm tạo VCD | Có dòng PASS của đúng top trong chính lần chạy đó |
| GTKWave chỉ có đường phẳng hoặc nhiều X lúc đầu | Chọn đúng VCD, zoom sau reset, kiểm tra tín hiệu có nằm trong danh sách dump | Thấy đổi SW và cạnh START ở cửa sổ B1 hoặc bộ tham số lệnh ở T9 |
| Thấy NACK ở cuối lần đọc thành công | Kiểm tra bên đang điều khiển SDA ở xung thứ chín và `ack_err` | Phân biệt được NACK kết thúc đọc với NACK do slave từ chối địa chỉ/dữ liệu |
| Vivado tạo bitstream nhưng báo timing chưa đạt | Xem WNS/WHS, clock, đường vi phạm, các đường bị loại khỏi phân tích | Nêu được vi phạm, sửa nguyên nhân nếu có, chạy lại route và lấy report mới |
| XSim không nhận nhấn nút hoặc không đọc được tín hiệu | Kiểm tra ngưỡng chống dội của netlist, thời gian nhả, reset, cách nối cổng và SDF | Monitor thấy START sau nhấn, giao dịch kết thúc trong timeout, LED đúng |
| Muốn biết SDA thực tế lên có đủ nhanh | Đối chiếu phạm vi của pull-up số trong testbench | Đưa thời gian sườn lên, tải bus và phép đo chân thực vào kế hoạch thử khi mượn được board |

## 10. Phiếu thảo luận của nhóm

Người phản biện cần đọc tệp này cùng [đặc tả](../spec.md), [RTL](../../rtl/i2c_master.v), [testbench IP](../../tb/tb_i2c_master.sv), [testbench board](../../tb/tb_basys3_top.sv), [XDC](../../fpga/basys3.xdc) và [script Vivado](../../fpga/build.tcl).

> Hãy phản biện kế hoạch của nhóm 11 trong điều kiện chưa có board, sử dụng laptop 16 GB RAM. Với mỗi điểm, ghi mục trong kế hoạch, bằng chứng từ mã hoặc báo cáo, ảnh hưởng tới kết luận, sửa đổi nhỏ nhất và phép thử để chấp nhận sửa đổi. Phân biệt kết quả đã chạy với giả thuyết cần thử. Cuối cùng đề xuất thứ tự việc cho hai người nếu chỉ còn hai buổi. Trước mắt chỉ thảo luận kế hoạch.

1. Những yêu cầu nào trong đề tài đã có test kiểm độc lập trên bus? Yêu cầu nào hiện chủ yếu dựa vào cờ của DUT hoặc trạng thái nội bộ của slave?
2. Có trường hợp master phát sai ACK/NACK, sai số byte hoặc dừng sai thời điểm mà các phép kiểm hiện có vẫn có thể đạt không? Ca bổ sung nhỏ nhất để phân biệt là gì?
3. Ràng buộc timing và giả định công tắc ổn định có đủ để diễn giải WNS/WHS cho đúng phạm vi? Báo cáo nào phải xem trước khi kết luận?
4. Flow XSim sau route còn phụ thuộc phiên bản Vivado, thư viện, tên instance, global reset hoặc ngưỡng chống dội ở điểm nào? Bằng chứng nào xác nhận đã gắn SDF?
5. Nếu phải chọn một phần mở rộng giữa ca 255 byte, XSim và demo EEPROM, lựa chọn nào phục vụ tốt nhất tiêu chí chấm thực tế? Nhóm cần hỏi giảng viên điều gì để quyết định?

| Quyết định cần chốt sau thảo luận | Ý kiến phản biện / căn cứ | Quyết định nhóm / người phụ trách |
|---|---|---|
| Mức minh chứng trong phạm vi nghiên cứu? | Quyết định 03/12 đã chốt mô phỏng mức board, formal, tổng hợp và report/bitstream | Đã chốt; không cần demo hoặc đo board thật để hoàn thành phạm vi hiện tại. |
| Chạy Vivado trên laptop hay máy lab? | T004 đã build thành công bằng Vivado 2023.2 trên laptop | Có report sau route và bitstream trong evidence/T004-*; dùng bản sao công cụ và dự án đường dẫn ASCII. |
| Chọn tối đa một hướng mở rộng cho đợt đầu? | Hướng A theo bàn giao ngày 03/12 | Đã chọn A, triển khai T005; chưa làm B/C. |
| Cần sửa test hoặc XDC nào trước khi đưa số liệu vào báo cáo? | Phân tích T002/T006 và minh chứng T005 | Đã sửa test trong T005, review chéo đạt; không đổi XDC. Nêu rõ SW đứng yên khi chốt lệnh và phạm vi timing theo [rà soát](../ra_soat_timing_xdc.md). |

**Mốc kết thúc thảo luận.** Nhóm thống nhất một danh sách việc có người phụ trách, bằng chứng phải nộp và tiêu chí đạt cho từng việc. Mọi số liệu mới đều dẫn về log, VCD hoặc báo cáo của đúng lần chạy.

## 11. Trạng thái nghiên cứu và việc tiếp theo

Nguồn RTL/TB/FPGA hiện khớp các hash đã dùng cho T009/T004; mô phỏng và build không cần chạy lại chỉ vì đồng bộ tài liệu. [Hướng dẫn chạy thử](huong_dan_nghien_cuu_va_chay_thu.md) và [hình board](../../evidence/fig/X004-board-B1-B4.png) giúp quan sát B1–B4 trước khi thử biến thể. Manifest gom các bản sao Vivado có nguồn/log/hash. Chưa xuất Word/PDF hoặc chốt báo cáo final; nhóm đang ở giai đoạn nghiên cứu và chạy thử.
