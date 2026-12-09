# Ngày 4 — Kiểm chứng netlist (bước 10): LEC + GLS + timesim

Chạy tất cả: `bash chay_tat_ca.sh` (11 bước). Lượt chính thức: `ket_qua/ngay4/`.

## 1. LEC RTL ↔ netlist sky130 — `06_asic/lec/run_lec.sh`

- **gold** = `01_rtl/i2c_master.v`. **gate** = netlist cổng sky130.
- Logic của từng cell **lấy thẳng từ liberty** (`read_liberty` không có `-lib` sẽ dựng logic từ `function` và nhóm `ff`), không viết tay.
- `async2sync` cho cả hai phía. `equiv_make` ghép trạng thái theo tên thanh ghi, rồi `equiv_simple -seq 5` + `equiv_induct -seq 5`.
- **Đối chứng âm:** đổi 1 cell `a21oi_1` thành `a21o_1` trong netlist (đảo một hàm logic). LEC phải báo không tương đương.

| Kiểm tra | Kết quả (`ket_qua/ngay4/lec/`) |
|---|---|
| RTL ↔ netlist sky130 | **ĐẠT — 81/81 điểm `$equiv` chứng minh, 0 unproven** |
| Đối chứng âm (a21oi_1 → a21o_1) | ĐẠT — LEC báo 1 điểm không tương đương |

Để LEC ghép được trạng thái, netlist phải giữ tên thanh ghi. Vì vậy script tổng hợp không còn dùng `opt_clean -purge` (xem nhật ký Ngày 3, mục 6).

## 2. GLS — `06_asic/gls/run_gls.sh`

- Dùng TB chính `tb_i2c_master.sv` với `+define+GLS`. Ở chế độ này TB **chỉ** dùng cổng và dây; mô hình chuẩn và monitor timing M1 vẫn chạy đầy đủ.
  - T7 không còn chờ trạng thái nội bộ (`state/bit_cnt/phase`) mà đếm **cạnh xuống SCL thứ 4 sau START**, cùng thời điểm với điều kiện cũ.
  - Coverage và dump tín hiệu nội bộ bị tắt; DUT được nối không kèm tham số.
  - Ở chế độ RTL, TB giữ nguyên từng ký tự (R7b vẫn trùng bản nộp tới từng ps).
- Cell dùng `tools/sky130hd/sky130_fd_sc_hd.v` + `primitives.v`, mô hình chức năng zero-delay (`-DFUNCTIONAL`).
- Ba lượt song song: seed 1 đầy đủ T1–T21, seed 42 và 2026 ở chế độ core.

| Lượt | Kết quả TB | Mô hình chuẩn (giao dịch / huỷ / so sánh / sai) | Monitor M1 |
|---|---|---|---|
| seed 1 đầy đủ | ALL TESTS PASSED (**2066** check) | **147 / 1 / 7045 / 0** | 0 lỗi |
| seed 42 core | ALL TESTS PASSED (754) | 76 / 1 / 2669 / 0 | 0 lỗi |
| seed 2026 core | ALL TESTS PASSED (748) | 76 / 1 / 2633 / 0 | 0 lỗi |

**Kiểm chéo với RTL cùng seed 1:** RTL có 2067 check (thêm 1 check SVA mà netlist không có) và đúng **147 giao dịch, 7045 phép so sánh, 0 sai**. Netlist làm đủ và đúng mọi việc như RTL.

### Điều tra: netlist lệch RTL 1 chu kỳ ở vài chỗ

Lượt GLS đầu cho kết quả chức năng đúng, nhưng chu kỳ SCL nhỏ nhất là 10 020 ns so với 10 010 ns của RTL, và `$finish` muộn 100 ns. Netlist đã được chứng minh tương đương, nên mình không bỏ qua chênh lệch này mà điều tra tới cùng:

1. **Thử unit-delay** (`-DUNIT_DELAY=#1`) để loại race giữa các flop: **không** hết lệch, mà còn gây 1 lỗi giả ở T21. Lý do: đầu ra flop đổi đúng lúc TB lấy mẫu (`@(posedge clk); #1`). → Đây không phải race flop-flop.
2. **TB tối giản** (một giao dịch ghi, không có stretching): RTL và netlist **trùng từng cạnh**.
3. **So sóng cạnh-đối-cạnh** (`06_asic/gls/vcd_diff.py`) trên 18 692 cạnh SCL/SDA: lệch đầu tiên ở cạnh thứ 2 469 (t ≈ 9 758 µs). Đó là ngay sau khi slave model thả SCL kết thúc clock stretching 20 µs (T5), và **SCL lên trùng đúng một cạnh lên của clk**. Lý do: thời gian stretch được đếm từ một cạnh SCL vốn đồng bộ với clk.

**Kết luận:** tín hiệu bất đồng bộ đổi đúng tại cạnh clock thì bộ đồng bộ 2 FF lấy mẫu giá trị cũ hay mới **đều hợp lệ**. Đây chính là tình huống bộ đồng bộ sinh ra để xử lý; simulator RTL và netlist chỉ "chọn" theo thứ tự sự kiện khác nhau. Vì vậy tiêu chí của GLS là **chức năng** (mọi check, model chuẩn, monitor timing), cộng thêm phép kiểm chéo số giao dịch/số phép so sánh với RTL cùng seed. Tiêu chí không phải "trùng từng chu kỳ".

## 3. Timesim Vivado có SDF — `04_synth/scripts/run_timesim.bat` (chưa chạy)

- Dùng netlist sau route `basys3_top_timesim.v` + `basys3_top_timesim.sdf` (do `build.tcl` sinh ra), `xelab -sdfmax` với thư viện `simprims_ver`, và TB board `tb_board_xsim.sv` (bấm nút thật, chống dội 10 ms).
- Đạt khi `xsim.log` có `BOARD_XSIM_PASSED`; script in `TIMESIM_PASSED`.
- ⚠ **Cần Vivado** nên nhóm chạy trên máy Hoàng, **sau** khi chạy lại `build.tcl` (RTL đổi SHA ở Ngày 1, XDC đổi ở Ngày 3).
- Khi đạt, xoá được giới hạn "chưa chạy mô phỏng timing sau route (SDF)" ở mục 7.2 báo cáo.

## 4. Pipeline — 11 bước

Lượt `ket_qua/ngay4/`: **11/11 bước ĐẠT, REVIEW PASSED 47/47**, tổng 1 502 s (~25 phút). Bước 7 (regression + GLS song song) mất 869 s.

Mục review mới:

| Mã | Nội dung | Kết quả |
|---|---|---|
| R21 | LEC RTL ↔ netlist sky130 + đối chứng âm | ĐẠT — 81/81 |
| R22 | GLS 3 lượt đạt; seed 1 trùng RTL (147 giao dịch, 7045 so sánh, 2066 = 2067 − 1 check) | ĐẠT |
