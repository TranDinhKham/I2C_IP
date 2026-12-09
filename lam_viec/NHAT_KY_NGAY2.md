# Ngày 2 — Golden model (bước 3) + Coverage (bước 6b)

Chạy tất cả: `bash chay_tat_ca.sh` (Git Bash, trong `lam_viec\`). Kết quả lượt chính thức: `ket_qua/ngay2/`.

## 1. Mô hình chuẩn + scoreboard — `02_verif/tb/i2c_ref_model.sv`

**Độc lập với DUT:** model chỉ nhìn cổng phía hệ thống và hai dây SCL/SDA, không đọc tín hiệu nào bên trong IP.

Cách hoạt động:
- **Bộ giải mã bus** biến SCL/SDA thành chuỗi sự kiện `START / STOP / BYTE(8 bit + bit thứ 9)`. Mỗi START/STOP kèm số cạnh SCL tính từ byte trước, nên bắt được cả START/STOP sai vị trí giữa byte.
- **Model** lấy mô tả giao dịch, chốt lúc start được nhận, rồi tự sinh chuỗi mong đợi theo đặc tả:
  - Ghi trực tiếp: `S AW a D0 a … Dn a P`
  - Ghi thanh ghi: `S AW a R a D0 … P`
  - Đọc trực tiếp: `S AR a D0 A … Dn NA P`
  - Đọc thanh ghi: `S AW a R a Sr AR a D0 A … Dn NA P`
  - Slave NACK thì master phải phát P ngay.
- **Phân định ai lái bit.** Bit do master lái thì đem so với model: địa chỉ + R/W, byte thanh ghi, dữ liệu ghi, A/NA khi đọc, vị trí S/Sr/P. Bit do slave lái (ACK khi ghi, dữ liệu khi đọc) thì là đầu vào của model.
- **Dự đoán đầu ra phía hệ thống:** `ack_err` tại `done`, đúng 1 xung `done`, số xung `wdata_taken` (theo buffer 1 byte: byte đầu lấy lúc start, sau đó lấy trước 1 byte), số xung `rdata_valid` và giá trị `rdata` bằng byte trên dây.
- **Mã giao dịch:** mọi mục trong hàng đợi gắn mã giao dịch, nên hai giao dịch sát nhau không lẫn dữ liệu. Reset huỷ giao dịch đang kiểm và đếm vào `huy_do_reset`.

Gắn vào `tb_i2c_master.sv` (cuối test gọi `ref_model.report()`). Số phép kiểm của TB được **giữ nguyên** để vẫn so được với bản nộp; nếu model có sai khác thì TB FAIL.

## 2. Mutation — `02_verif/mutants/run_mutants.py`

Có 8 lỗi thực tế được cài vào RTL. Mỗi lỗi thay đúng một đoạn, và script kiểm tra đoạn đó xuất hiện đúng một lần. Mỗi mutant chạy `tb_i2c_master +CORE_ONLY`, rồi ghi lại 3 "bộ bắt lỗi".

| Mutant | Loi cai vao | TB co san (check loi) | SVA (vi pham) | Mo hinh chuan (sai khac) | REF bat? |
|---|---|---|---|---|---|
| M0_rtl_goc | RTL khong cai loi (doi chung) | 0 | 0 | 0 / 2711 | sach (dung) |
| M1_ack_byte_cuoi_doc | Master ACK ca byte doc cuoi (le ra NACK) | 129 | 35 | 227 / 2424 | CO |
| M2_bo_qua_nack_du_lieu | Bo qua NACK cua byte du lieu ghi, ghi tiep | 3 | 2 | 3 / 2712 | CO |
| M3_bo_qua_nack_dia_chi | Khong ghi nhan NACK byte dia chi | 2 | 0 | 8 / 2714 | CO |
| M4_rw_sai_khi_co_thanh_ghi | Byte dia chi dau mang R thay vi W khi doc thanh ghi | 327 | 0 | 16 / 1760 | CO |
| M5_lay_truoc_thua_1_byte | Buffer lay truoc thua 1 byte (dieu kien prefetch sai) | 8 | 0 | 8 / 2711 | CO |
| M6_thieu_rdata_valid_cuoi | Khong bao rdata_valid cho byte doc cuoi | 18 | 0 | 35 / 2676 | CO |
| M7_thua_1_byte | Dem byte sai: nbytes = 1 van gui 2 byte | 65 | 105915 | 216 / 2765 | CO |
| M8_khong_co_sr | Doc thanh ghi nhung bo repeated START (gui thang ADDR+R) | 323 | 0 | 426 / 2687 | CO |

Cột "Mô hình chuẩn" ghi: số sai khác / số phép so sánh.

**Kết luận:** model chuẩn bắt **8/8** mutant. SVA chỉ bắt được một phần: các lỗi về đếm byte, dữ liệu, repeated START và địa chỉ R/W đều lọt qua SVA nhưng bị model bắt. Đây là giá trị bổ sung của bước 3.

## 3. Functional coverage — `02_verif/tb/i2c_func_cov.sv` + `cov_merge.py`

Có 77 bin, đếm bằng bộ đếm thường (Icarus chưa hỗ trợ covergroup). Module được gắn vào TB chính, 3 probe và TB bổ sung; khối `final` in số lần chạm từng bin, rồi `cov_merge.py` gộp lại.

| Nhóm | Ý nghĩa |
|---|---|
| ST (10), TR (15) | Mọi trạng thái và mọi cung chuyển hợp lệ của FSM; cung không hợp lệ được đếm riêng (phải bằng 0) |
| TX (4), NB (12) | rw × use_reg; lớp nbytes {0, 1, 2, 3–15, 16–254, 255} × ghi/đọc |
| NACK (7) | NACK ở địa chỉ ghi / đọc / có thanh ghi / byte thanh ghi / dữ liệu giữa / dữ liệu cuối / địa chỉ đọc sau Sr |
| STR (9) | Clock stretching **thật** (SCL bị giữ thấp ≥ 10 chu kỳ, loại trễ đồng bộ) ở từng trạng thái |
| RST (9) | Reset bất đồng bộ ở từng trạng thái khác IDLE |
| MISC (3), DW/DR (8) | Start khi busy bị bỏ qua, ack_err giữ khi rảnh, start xoá ack_err; mẫu dữ liệu 00/FF/55/AA |

**TB bổ sung `tb_i2c_cov_extra.sv`** (chạy ở QDIV=2, khoảng 2 giây) lấp chỗ trống: các TB cũ chỉ reset ở ADDR và READ, và chưa có stretching ở mọi trạng thái. TB này reset ở cả 9 trạng thái và stretching ở cả 8 trạng thái. Sau mỗi lần như vậy, nó kiểm bus về rảnh, dữ liệu đọc đúng nội dung EEPROM (`i ^ FF`) và model 0 sai khác.

**Kết quả: 77/77 bin = 100 %, 0 cung chuyển trạng thái không hợp lệ.** Gộp từ 7 log: 3 seed, 3 probe và TB bổ sung. Chi tiết từng bin cùng TB đóng góp nằm trong `ket_qua/ngay2/fcov.md`.

## 4. Code coverage — `02_verif/coverage/run_code_cov.sh` (Verilator)

- Build `tb_i2c_master` (3 seed) và `tb_i2c_cov_extra` bằng `verilator --binary --timing --coverage`, gộp file `.dat`, xuất lcov và tính riêng cho `01_rtl/i2c_master.v`. Điểm của nhiều instance DUT được **cộng dồn**, vì đây là coverage của thiết kế chứ không của từng instance.
- **Cross-check:** dưới Verilator, cả 3 seed vẫn ALL TESTS PASSED và model 0 sai khác. Số phép kiểm khác Icarus một chút (vd 2065 so với 2067) vì `$urandom` của mỗi simulator sinh chuỗi khác nhau, điều này bình thường.

| Loại | Đạt / Tổng | Tỷ lệ | Ngưỡng |
|---|---|---|---|
| line | 173 / 173 | **100 %** | ≥ 95 % |
| branch | 192 / 192 | **100 %** | ≥ 90 % |
| expr (điều kiện) | 43 / 43 | **100 %** | ≥ 90 % |
| toggle | 244 / 244 | **100 %** | ≥ 90 % |

Trước khi waiver: line 99,4 % (173/174), branch 99,5 % (192/193); chỉ thiếu đúng 1 điểm.

Waiver duy nhất là `default: state <= S_IDLE;` (dòng 371). Nhánh này không thể chạy vì A1 `state <= S_RESTART` **đã được chứng minh hình thức**; nó được giữ lại làm logic phòng vệ (`02_verif/coverage/waiver_code_cov.txt`).

### Công cụ thêm

- GCC portable `winlibs 16.2.0` (MinGW-w64 UCRT) ở `TKVMS_LoiIP\tools\mingw64` (file zip đã xoá).
- Hai sự cố đã xử lý, có ghi chú trong script:
  1. GCC 16 MinGW link lỗi `std::string(&&)` khi biên dịch `-Os` ở C++20 (đã tách lỗi bằng chương trình 3 dòng). Script ép `-CFLAGS -O2`.
  2. `lib/` của OSS CAD Suite chứa `libstdc++-6.dll` cũ, khiến chương trình Verilator crash. Script đặt GCC **trước** trong PATH.

## 5. Pipeline `chay_tat_ca.sh` — 9 bước

1. Công cụ
2. Lint
3. Tương đương
4. Tổng hợp
5. Regression gốc + mới (16 mục/bản)
6. Mutation
7. Functional coverage
8. Code coverage
9. Review

Lượt `ket_qua/ngay2/`: **9/9 bước ĐẠT, REVIEW PASSED 42/42, tổng 1128 s (~19 phút).**

| Bước | Thời gian |
|---|---|
| 1–4 (công cụ, lint, tương đương, tổng hợp) | 63 s |
| 5. Regression gốc + mới (16 mục/bản) | 602 s |
| 6. Mutation | 300 s |
| 7. Functional coverage | 0 s |
| 8. Code coverage | 163 s |
| 9. Review | 0 s |

Mục review mới so với Ngày 1:

| Mã | Nội dung | Kết quả |
|---|---|---|
| R13 (3 seed) | Model 0 sai khác; gốc = mới (147 giao dịch, 1 huỷ do reset T7, ~7000 phép so sánh/seed) | ĐẠT |
| R14 | TB bổ sung đạt trên cả RTL gốc và RTL mới (18 giao dịch, 9 huỷ do reset, 386 phép so sánh) | ĐẠT |
| R15 | Mutation 8/8 bị bắt, RTL gốc sạch | ĐẠT |
| R16 | Functional coverage 77/77 | ĐẠT |
| R17 | Code coverage 100 % (4 loại) | ĐẠT |

Mục R7b được điều chỉnh có cơ sở. `report()` của model chờ giao dịch cuối kiểm xong (in ra `REF_MODEL_REPORT_WAIT clk=N`), nên `$finish` của TB mới muộn đúng N chu kỳ. Review yêu cầu:
- `$finish` gốc = mới (tuyệt đối);
- (mới − N × 10 ns) = bản nộp;
- số mẫu timing trùng hoàn toàn.

Lượt chạy đầu (đã xoá) phát hiện chính độ lệch 20 ns này. Phép kiểm được làm chính xác hơn chứ không bị nới lỏng.

## 6. Còn lại / lưu ý

- Thay đổi Ngày 2 chỉ nằm ở **testbench và script**; RTL không đổi so với Ngày 1 (SHA `6f4e60f0…`).
- 3 TB probe (param/stretch/reset) và `tb_i2c_master.sv` có thêm dòng gắn coverage/model, nên SHA của TB đổi so với bản nộp. Các dòng kết quả vẫn trùng hệt (R8).
