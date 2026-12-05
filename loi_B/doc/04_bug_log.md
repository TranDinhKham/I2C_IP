# 04 — Nhật ký lỗi (Bug log)

Ghi lại mọi lỗi tìm được trong quá trình thiết kế và kiểm chứng: mô tả, nguyên nhân, cách sửa, và test/công cụ đã phát hiện.
Lỗi được chia thành hai nhóm: **lỗi thiết kế** (đặc tả hoặc RTL) và **lỗi môi trường kiểm chứng** (testbench, script, công cụ).
Nguồn phát hiện: tự rà soát khi thiết kế; review đối kháng nhiều góc nhìn (đặc tả: 4 reviewer + 1 phán xử; RTL: 3 reviewer bắt buộc
tái hiện lỗi bằng mô phỏng + 1 phán xử); unit test; hồi quy hệ thống T01–T19.

## 1. Lỗi thiết kế (đặc tả / RTL)

| ID | Mức | Giai đoạn | Mô tả | Nguyên nhân | Cách sửa | Phát hiện bởi | Kiểm chứng sau sửa |
|---|---|---|---|---|---|---|---|
| B01 | Nghiêm trọng | 1–3 | Pha SCL thấp ngay trước repeated START và trước STOP chỉ dài 2u (4,0 µs ở Sm, 1,0 µs ở Fm) — vi phạm tLOW min của UM10204 (4,7 / 1,3 µs) | Bước (2) của chuỗi START/STOP trong spec v1.0 chỉ chờ 1u, trong khi pha thấp của bit dữ liệu là 1u + 2u | Spec 8.3: bước (2) chờ 2u; RTL: `S_STA_REL_SDA`, `S_STO_LOW_SDA` nạp `u2m1` | Tự rà soát khi thiết kế FSM `i2c_bit_ctrl` + review đặc tả (cả 4 góc nhìn) | `tb_i2c_bit_ctrl`: "tLOW before repeated START/STOP = 3u+K"; monitor đo tLOW ≥ 6,02 µs (Sm) / 1,52 µs (Fm) trong T01–T19 |
| B02 | Nghiêm trọng | 1–3 | Sau khi hủy bằng EN = 0, BUSY kẹt ở 1 → mọi lệnh STA sau đó thất bại vì A4; phần mềm chờ BUSY = 0 mãi | Khi hủy, lõi thả bus mà không tạo STOP; BUSY chỉ xóa khi thấy STOP | BUSY xóa khi EN chuyển 1→0 (`ena_fall` trong `i2c_bit_ctrl`); spec 7.6 | Tự rà soát khi viết unit test bit_ctrl + review đặc tả | `tb_i2c_bit_ctrl` (abort), T16, T19 phần (4) |
| B03 | Lớn | 1–3 | Reset giữa giao dịch khi slave đang kéo SDA thấp → bộ phát hiện thấy START giả, BUSY = 1, lệnh STA tiếp theo thất bại do A4 | Flop đồng bộ/lọc reset về 1; khi nhả reset, SDA sau lọc rơi 1→0 trong lúc SCL = 1 | Cờ `settled` của `i2c_sync_filter` khóa bộ phát hiện START/STOP trong FILTER_LEN + 2 chu kỳ đầu (spec 9, C13) | Review đặc tả (góc hiện thực) | `tb_i2c_sync_filter` (settled), `tb_i2c_bit_ctrl` (reset khi SDA thấp), T13 (b) |
| B04 | Lớn | 1–3 | A3 báo mất phân xử sai khi master khác START hợp lệ ngay sau tBUF min; A5 không có định nghĩa quan sát được (STOP của chính lõi bị coi là STOP lạ) | A3 lấy mẫu lại SDA ở cuối tBUF; owner chỉ xóa sau tBUF | owner xóa ngay khi bộ phát hiện thấy STOP của chính lõi; A3 = "không thấy STOP trong tBUF"; A5 loại trừ chuỗi STOP của lõi | Review đặc tả (UM10204 + nhất quán) | `tb_i2c_bit_ctrl` A3, A5 |
| B05 | Lớn | 1 | Có thể tạo void message (S–P) hoặc đọc ngay sau START bằng cách tách thành 2 lệnh (STA rồi STO / RD) | Kiểm tra tổ hợp chỉ trong một lệnh; lệnh chỉ-STA hợp lệ | Lệnh chỉ-STA không hợp lệ (spec 7.2, C3) | Review đặc tả | `tb_i2c_regs_apb` (ma trận 60 tổ hợp), T17 |
| B06 | Lớn | 1 | Bộ lọc glitch FILTER_LEN = 6 chỉ đảm bảo loại xung ≤ 50 ns đúng tại biên, không có biên cho pha lấy mẫu/metastability | Xung bất đồng bộ W được lấy ⌈W/T⌉ mẫu; điều kiện loại đúng là W ≤ (FILTER_LEN − 2)·T | FILTER_LEN mặc định ⌈50 ns·f_clk⌉ + 2 = 7 | Review đặc tả (UM10204 + hiện thực + kiểm chứng) | `tb_i2c_sync_filter` (50/55 ns loại, 80 ns qua), T18 |
| B07 | Lớn | 1–3 | A4 (START khi bus bận) được xét ở bit_ctrl, 2 chu kỳ sau khi chấp nhận lệnh: TIP lên 1 vài chu kỳ; AL có thể bị xóa/đặt cùng cạnh | A4 ở cuối đường ống lệnh | `i2c_regs_apb`: `a4_lost` tại chu kỳ chấp nhận → AL = IF = 1, không phát `go`, TIP không lên; bit_ctrl giữ A4 dự phòng | Phán xử review đặc tả | `tb_i2c_regs_apb` (A4: TIP = 0), T12 (b) |
| B08 | Lớn | 3 | **Lệnh cấp bit "mồ côi"**: nếu xung `al` (A5/A6) rơi đúng chu kỳ `byte_ctrl` vừa phát `bit_valid`, byte_ctrl hủy nhưng bit_ctrl vẫn nhận lệnh → lõi tiếp tục lái bus sau khi mất phân xử (vi phạm P1/P2), lệnh kế tiếp bị hỏng (START bị bỏ, byte gửi khi owner = 0) | `S_IDLE` của bit_ctrl nhận `cmd_valid` mà không xét xung `al` đã đăng ký cùng chu kỳ | `i2c_bit_ctrl`: `if (cmd_valid && !al)` | Review RTL — **2 reviewer độc lập** cùng tái hiện bằng mô phỏng quét offset (chỉ 1 offset/13 lỗi) | Chạy lại kịch bản tái hiện: 0/13 và 0/12 offset vi phạm; T12, T16 PASS |
| B10 | Lớn | 3 | **START lạ bị bỏ sót**: nếu bộ phát hiện thấy START của master khác đúng chu kỳ bit_ctrl đang ở IDLE nhận lệnh START (owner = 0), cả A4 lẫn A6 đều không kích hoạt → lõi vẫn tạo "START" ~6u sau, kéo SDA khi master kia giữ SCL thấp, rồi cắt ngắn pha cao SCL của master kia (480 ns < tHIGH min 600 ns ở Fm) | A4 ở bit_ctrl dùng `busy` (cập nhật trễ 1 chu kỳ); A6 chỉ xét từ STA_HOLD | A4 trong `S_IDLE`: `(busy \|\| sta_det) && !owner` | Review RTL (2 core trên một bus, quét độ lệch k: chỉ k = 71 @PRER=9 và k = 311 @PRER=49 lỗi) | Quét lại 41 + 41 điểm: 0 vi phạm, master B giữ tHIGH = 1100 ns |
| B11 | Nhỏ | 3 | Tắt EN trong vòng L chu kỳ sau khi lõi kéo SDA (bước 4 START) → START của chính lõi còn trong bộ lọc đặt lại BUSY = 1; lệnh khôi phục EN=0/EN=1/STA thất bại do A4 trong ~11 chu kỳ | `sta_det` ưu tiên hơn `ena_fall`; START trễ L chu kỳ qua bộ lọc | `ena_fall` ưu tiên; bộ phát hiện bị khóa `DET_MUTE = FILTER_LEN + 5` chu kỳ sau EN 1→0 nếu lõi đang sở hữu bus/bận (spec 7.6). Ghi chú: agent phán xử xếp lỗi này là "khoảng trống đặc tả" và đề xuất chỉ ghi vào spec; nhóm chọn sửa RTL để giữ đảm bảo mạnh hơn của spec 7.6 | Review RTL (quét offset 63–75: 4 offset lỗi) | Quét lại: 0/16 offset lỗi |
| B12 | Nhỏ | 6 | Bản sửa đầu tiên của B11 khóa bộ phát hiện sau **mọi** lần EN 1→0, kể cả khi lõi đang rảnh → START của master khác xảy ra trong 12 chu kỳ sau khi tắt EN bị bỏ sót, BUSY không lên | Cửa sổ khóa quá rộng | Chỉ khóa khi lúc EN rơi lõi sở hữu bus hoặc FSM ≠ IDLE | **T19** (phần 1: master phụ START ngay sau khi tắt EN) — hồi quy hệ thống bắt được lỗi do chính bản sửa tạo ra | T19 PASS, kịch bản B11 vẫn 0/16 lỗi |
| B09 | Nhỏ | 3 | Sự kiện `done`/`al` đã nằm trong đường ống vẫn cập nhật IF/AL/RXR **một chu kỳ sau** cạnh xóa EN, trái spec 7.4 | regs ghi nhận `done`/`al_evt` không xét EN | `done_c = done & ctrl_en`, `al_c = al_evt & ctrl_en` | Review RTL (tái hiện: offset 9 cập nhật sai) | Kịch bản tái hiện: offset 9 → IF = 0 (hủy), offset 10 (trùng cạnh) → IF = 1 đúng spec |

Ghi chú: B01–B07 được phát hiện và sửa **trước** khi chạy hồi quy hệ thống (ở mức đặc tả/kiến trúc và unit test), nên T01–T19 không
"thấy" chúng. B08–B11 được tìm bởi review RTL đối kháng có tái hiện bằng mô phỏng, sau khi mọi unit test đã PASS — các unit test
ban đầu không bắt được vì cửa sổ lỗi chỉ rộng 1–4 chu kỳ PCLK và cần một master thứ hai chạy lệch pha đúng thời điểm. Các kịch bản
tái hiện được giữ lại làm hồi quy (`tb/unit/regress_review/`, xem `05_results.md`).

## 2. Lỗi môi trường kiểm chứng (testbench / script / công cụ)

Không phải lỗi của IP, nhưng được ghi lại vì mỗi lỗi từng làm một test FAIL và đã được phân tích trước khi sửa (không sửa
testbench để "lách" khi lỗi nằm ở RTL).

| ID | Hiện tượng | Nguyên nhân | Cách sửa |
|---|---|---|---|
| E01 | `tb_i2c_sync_filter`: "outputs must be 1 during reset" | `rst_n` khởi tạo bằng 0 tại khai báo → không có cạnh negedge, flop vẫn X | Lái `rst_n` X→0 ở t = 0 |
| E02 | Unit test bit_ctrl/byte_ctrl: số xung `done` lệch 1 | Bộ đếm xung lấy mẫu ở cạnh sau thời điểm chụp giá trị gốc | Chờ thêm 1 cạnh trước khi chụp |
| E03 | Unit test byte_ctrl: slave ACK sớm 1 bit, test Sr treo | Slave mô phỏng không tính cạnh xuống SCL kết thúc START/Sr | Bỏ qua 1 cạnh khi lệnh có STA |
| E04 | `vvp` dừng với assertion nội bộ `vthread.cc` | Icarus 14 lỗi với `fork…join_none` trong task automatic gọi từ `always` | Slave dùng gán non-blocking có trễ |
| E05 | Slave đếm 4 STOP thay vì 3 | Chuyển x→1 của SDA lúc t = 0 bị coi là STOP | Chỉ nhận cạnh 0↔1 thật |
| E06 | Kỳ vọng sai trong `tb_i2c_regs_apb` (RxACK, AL sau ma trận) | Kỳ vọng viết chưa tính lệnh WR trước đó đã cập nhật RxACK | Sửa kỳ vọng theo đúng spec |
| E07 | "unexpected byte 0x00" lúc t = 0 | Strobe của monitor chuyển x→0 kích hoạt bộ so sánh | Bỏ qua sự kiện tại t = 0 |
| E08 | T10: "monitor detected stretching" FAIL ở 100 kHz | Kéo giãn mức bit 3 µs ngắn hơn pha thấp 6 µs của DUT → không có kéo giãn thật | Tăng lên 10 µs |
| E09 | T15: chu kỳ SCL 264 thay vì 262 | Ngưỡng nhận biết stretching của monitor 20 ns; slave nhả SCL trễ đúng 20 ns | Ngưỡng 1 ns |
| E10 | T17: tHD;DAT = 25 µs > 0,9 µs | Ghi CMD trực tiếp không cập nhật mốc "ranh giới lệnh" của monitor | `reg_wr` cập nhật `t_last_cmd` khi ghi CMD |
| E11 | T18: slave nhận START giả, dữ liệu sai | Bộ lọc spike của slave có race đúng tại 50 ns | Slave lọc 55 ns (chặt hơn tSP 50 ns) |
| E12 | Build Verilator: `ld returned 116`, `Cannot create temporary file in C:\WINDOWS` | DLL của OSS CAD Suite đứng trước MSYS2 trong PATH; TMP không được truyền | Tách bước sinh mã/biên dịch, PATH ưu tiên MSYS2, truyền TMP qua `env` |
| E14 | T15 cho chuỗi giao dịch khác nhau giữa Icarus và Verilator dù cùng seed (chuỗi `rnd32` thô giống hệt nhau, Icarus khớp mô hình Python) | **Hành vi của Verilator 5.055 `--timing`**: biểu thức đối số đầu vào của task (`i2c_init((rnd_range(0,1)==1) ? ... )`) bị đánh giá lại ở mỗi lần dùng tham số trong thân task (3 lần) → rút 3 số ngẫu nhiên; PRER_LO và thông số tốc độ của monitor về nguyên tắc có thể nhận giá trị khác nhau. Tìm ra bằng `+RNGTRACE` | Gán giá trị ngẫu nhiên vào biến trước khi truyền cho task; `rnd_range` dùng `%` không dấu tường minh; T15 in trạng thái PRNG đầu/cuối; tùy chọn `+RNGTRACE` |
| E13 | Yosys `ltp` báo đường dài 113 | `ltp -noff` không nhận ra flop Xilinx (FDCE) → đi xuyên qua flop | Script `syn/logic_levels.py` tính mức logic trên netlist JSON |
