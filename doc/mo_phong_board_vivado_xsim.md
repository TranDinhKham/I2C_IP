# Xem board Basys 3 hoạt động bằng Vivado XSim

## 1. Kết quả hiện có

**Phần demo bằng tool đã thực hiện được.** Đây là mô phỏng các chân clock/công tắc/nút/LED/I2C của top Basys 3, đúng phương án nhóm đã chốt khi không có board. Vivado/XSim hiển thị tín hiệu và dạng sóng; không phải hình board 3D với nút bấm bằng chuột.

Lượt RTL mới nhất `X016-20261204_234442` chạy **17 phép kiểm, 0 lỗi, 3 giao dịch, 5 nhóm byte/ACK**, SVA **0 vi phạm**, compiler/elaborator/simulator đều mã **0**. Dòng `BOARD_XSIM_PASSED` trong [log](../evidence/X016-20261204_234442-rtl-xsim.log), [summary](../evidence/X016-20261204_234442-summary.json). Lượt đầu `X010-20261204_143324` cho cùng kết quả ([log](../evidence/X010-20261204_143324-rtl-xsim.log)). Hai lượt dùng cùng hash RTL, SVA, top, debounce, slave model và `tb_board_xsim.sv`; chỉ runner khác. Dùng đúng **clock100MHz, debounce1.000.000 chu kỳ=10ms, giữ nút11ms**, tổng kịch bản66,0535ms. Không sửa RTL/top/XDC hoặc đổi debounce để làm demo này.

## 2. Mở mô phỏng tương tác

Từ gốc `i2c_master_ip`:

```powershell
.\sim\open_board_xsim.bat
```

Hoặc double-click `sim/open_board_xsim.bat` trong Explorer. Launcher đọc `evidence/X010-latest.json`, nên mở snapshot của lượt có prefix X010 (hiện là `X010-20261204_143324`). Snapshot này có cùng nguồn với lượt X016 như ghi ở mục 1. Launcher mở **XSim tương tác**, tự chạy tới **12ms**, rồi dừng sau kịch bản ghi B1. Có các nút Restart, Run For và Run All. Ở trạng thái này phải thấy: `scenario=1, sw=505A, led=4000, scl=sda=1`.

Cửa sổ Vivado mở trước đó chỉ là đọc lại WDB: toolbar chạy bị vô hiệu. Để điều khiển thời gian, dùng cửa sổ **XSim** mới có nút Run/Restart đang hoạt động.

## 3. Thử ngay trên cửa sổ đang mở

Đơn vị trên thanh công cụ có thể đang là `us`; nhớ đổi thành `ms` khi nhập bước dưới đây. Nút Run For chạy thêm một khoảng, còn Run All chạy đến khi testbench kết thúc.

| Thao tác | Thời điểm sau thao tác | Điều cần thấy |
|---|---:|---|
| Trạng thái mở sẵn | 12ms | B1 đã ghi5A: SW505A, LED4000, slave nhận5A |
| Đặt Run For=22ms, bấm Run For | 34ms | B2 đọc lại: SWD05A, LED405A, dữ liệu đọc5A |
| Chạy thêm22ms | 56ms | B3 địa chỉ51 không có slave: SW5133, LEDC05A |
| Bấm Run All | 66,0535ms | B4 reset: LED0000, log BOARD_XSIM_PASSED |
| Bấm Restart rồi Run All | Chạy lại từ0 | Quan sát toàn bộ bốn kịch bản |

### Zoom trong cửa sổ Waveform

Dùng các nút trên thanh công cụ của cửa sổ **Waveform**, không cần gõ lệnh Tcl:

| Muốn | Thao tác |
|---|---|
| Xem toàn bộ thời gian đã chạy | Bấm nút **Zoom Fit** trên thanh công cụ Waveform |
| Phóng to một giao dịch | Đặt con trỏ thời gian vào vùng cần xem rồi bấm **Zoom In** nhiều lần |
| Thu nhỏ | Bấm **Zoom Out** |

Di chuột lên từng nút để xem tên và phím tắt mà Vivado hiển thị.

Khi xem SCL/SDA, phóng to vùng khoảng 10,02–10,23 ms cho B1, 32,03–32,23 ms cho B2 hoặc 54,03–54,15 ms cho B3. Toàn timeline 66 ms làm giao dịch I2C khoảng 0,2 ms trông rất hẹp; zoom để thấy từng bit. Bấm mũi tên cạnh `led[15:0]` để xem từng LED.

**Không dùng lệnh `wave zoom full`.** Lệnh này có trong script lịch sử `evidence/X010-view-rtl.tcl` (dòng 10) và làm Tcl console báo lỗi khi mở GUI. X015 đã xác định đây là tệp một lần của X010; launcher hiện tại `sim/open_board_xsim.py` và `sim/run_board_xsim.py` không sinh lệnh này. Nếu cần mở lại WDB bằng script, dùng bản đã bỏ dòng lỗi [X015-view-rtl.tcl](../evidence/X015-view-rtl.tcl) ([kết quả kiểm X015](../evidence/X015-zoom-result.json)), rồi zoom bằng nút Zoom Fit.

## 4. Đọc LED và dữ liệu bus

- SW15 chọn chiều:0 ghi,1 đọc; SW14:8 là địa chỉ7bit; SW7:0 là byte ghi.
- LED15 báo lỗi ACK; LED14 giữ cờ hoàn tất; LED13 báo bận; LED7:0 là byte đọc.
- LED4000: hoàn tất, chưa có byte đọc. LED405A: hoàn tất và đọc5A. LEDC05A: báo lỗi địa chỉ, byte đọc5A từ giao dịch trước vẫn được giữ. LED0000: reset.
- B1 trên dây: **A0/ACK →5A/ACK**. B2: **A1/ACK →5A/NACK**. B3: **A2/NACK**. A0/A1 là địa chỉ7bit50 ghép bit R/W; A2 là địa chỉ51 ghép bit ghi.
- NACK byte cuối B2 là master kết thúc đọc bình thường. NACK địa chỉ B3 mới làm LED15 báo lỗi.

## 5. Chạy lại và thay kích thích

```powershell
py sim/run_board_xsim.py
.\sim\open_board_xsim.bat
```

Runner mặc định chạy RTL nhanh, tạo snapshot ASCII mới và prefix evidence có timestamp; không ghi đè kết quả cũ. Runner kiểm mã thoát, dòng lỗi, `SVA: 0 violations` và hash nguồn sau khi chạy. Mặc định prefix là X010 và runner cập nhật pointer `evidence/X010-latest.json`, nên lệnh mở tương tác nạp đúng snapshot vừa PASS, dừng tại 12 ms.

Tham số `--task-id` (mặc định `X016`) đặt mã lượt chạy trong tên evidence; mọi lượt PASS đều cập nhật pointer `evidence/xsim-latest.json` mà launcher GUI đọc. Dùng `open_board_xsim.bat --replay` để đọc WDB đã ghi, không chạy simulator tương tác.

Kịch bản kích thích và các giá trị kỳ vọng nằm trong [testbench mức chân](../tb/tb_board_xsim.sv). Muốn đổi byte/địa chỉ, sửa stimulus **và các kỳ vọng tương ứng**, rồi chạy lại runner. Bấm Restart/Run trong GUI sẽ chạy lại stimulus đã compile; sau sửa source cần biên dịch lại bằng runner. Không tự force tùy ý rồi coi các checker theo kịch bản cũ vẫn phải PASS.

## 6. Phân biệt RTL và mô phỏng SDF sau route

Đã thử netlist/SDF đúng build X009: elaboration xác nhận SDF backannotation thành công, quan sát được B1 START/A0 ACK/5A ACK/STOP. Full SDF với timing checks chạy rất chậm, được chủ động dừng sau682,853giây ở lượt thăm dò; **chưa có PASS đủ bốn kịch bản sau route**. Exit1 của lượt này do dừng tiến trình, không có kết luận là lỗi DUT. [Trạng thái lượt dừng](../evidence/X010-timing-partial.json), [log SDF](../evidence/X010-timing-xsim.log). Thử thêm tổ hợp tối ưu O3/tắt timing checks không tạo được snapshot (xelab exit1), cũng không dùng làm minh chứng PASS.

Muốn chạy riêng toàn bộ sau route khi có thời gian:

```powershell
py sim/run_board_xsim.py --timing --timeout 3600
```

Lệnh này chạy RTL trước rồi full timing, giữ đủ timing checks, không dùng biến thể tối ưu thử nghiệm. Có thể cần nhiều thời gian hơn RTL. Phần demo xem ngay ở mục2–4 là **RTL XSim đã PASS**, còn timing tĩnh sau route vẫn lấy từ X009. Không dùng trace RTL để khẳng định đã chạy đầy đủ SDF hoặc đo trên board thật.
