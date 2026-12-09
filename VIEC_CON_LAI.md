# Việc còn lại — nhánh `Hoang_I2C_IP_9_12` (9/12/2026)

Toàn bộ công việc tối ưu front-end nằm trong `lam_viec/`. Lượt chạy cuối là `ket_qua/ngay6`: 12/12 bước đạt, review tự động 49/49 (`lam_viec/ket_qua/ngay6/BAO_CAO_REVIEW.md`). Kế hoạch 7 ngày nằm ở `lam_viec/KE_HOACH_toi_uu_front_end.md`; nhật ký từng ngày là `lam_viec/NHAT_KY_NGAY1..7.md`.

## CHƯA LÀM — cần máy có Vivado

- [ ] **1. Build lại Vivado.** Chạy `vivado -mode batch -source lam_viec/04_synth/scripts/build.tcl`. Lý do:
  - RTL đã sửa một cảnh báo lint (đã chứng minh tương đương RTL gốc), nên SHA của RTL đổi;
  - `basys3.xdc` đã thêm clock uncertainty, DRIVE/SLEW cho chân I2C và điều kiện vận hành.
  - Kiểm tra: LUT/FF của lõi vẫn là 89/76, top là 93/85, WNS ≥ 0 (bản cũ +5,262 ns).
  - Cập nhật `04_synth/report/vivado/summary.json`: SHA256 RTL mới `6f4e60f0eb8322a83420d4b39dd43c0eee3370e51b7db93d3ed80c1acf2e5d16` (cũ `f7b87e1f…`).
  - Script `build.tcl` và XDC **chưa chạy thử lần nào** sau khi sửa: nếu Vivado báo lỗi cú pháp thì sửa ở đó.
- [ ] **2. Mô phỏng timing sau route.** Chạy `lam_viec/04_synth/scripts/run_timesim.bat`: XSim với SDF sau route, sau bước 1. Script này cũng chưa chạy thử lần nào. Nếu đạt, bỏ ý "chưa chạy SDF" ở mục 7.2 của báo cáo.
- [ ] **3. Báo cáo LaTeX.**
  - Chèn các file trong `lam_viec/07_bao_cao/` vào nguồn báo cáo, theo `HUONG_DAN_CHEN.md`.
  - Biên dịch (chưa biên dịch thử lần nào, vì máy cũ không có TeX).
  - Cập nhật bảng 5.1/5.2 bằng số của bước 1.
  - Bảng 11 bước nằm ở cuối chương mới.

## Muốn chạy lại luồng tự động `chay_tat_ca.sh` trên máy mới

Thư mục `tools/` (hơn 1 GB) **không** đưa lên git. Cách dựng lại:
- Phải đặt `tools/` **cạnh** `lam_viec/`, vì script dùng `lam_viec/../tools/...`.
  - `tools/oss-cad-suite/`: OSS CAD Suite bản Windows (Yosys 0.71, Icarus 14, Verilator 5.055).
  - `tools/mingw64/`: GCC 16.2 (winlibs), để Verilator biên dịch được.
  - `tools/sky130hd/`: 3 file `.lib` + `sky130_fd_sc_hd.v` + `primitives.v`, lấy từ lambdapdk. Commit và SHA256 có trong `lam_viec/NGUON_sky130.txt`.
- Bước so sánh với bản nộp cần thư mục bản nộp gốc, đặt cạnh `lam_viec/` với tên `23200086_NgoVietHoang-23200044_TranDinhKham/23200086_NgoVietHoang-23200044_TranDinhKham/` (xem biến `REF` trong `chay_tat_ca.sh`).
- Lệnh chạy, trong Git Bash: `cd lam_viec && bash chay_tat_ca.sh ket_qua/<ten>`. Mất khoảng 27 phút.

Trong `ket_qua/ngay6` chỉ có báo cáo (.md/.json/.rpt/.txt) và 2 netlist; file build, exe và VCD đã bỏ vì quá nặng.

## Việc lặt vặt
- [ ] Xoá `C:\tools\oss-cad-suite.tgz` (562 MB) trên máy cũ.
