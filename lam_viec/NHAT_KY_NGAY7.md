# Ngày 7 — Cập nhật báo cáo + đóng gói

## Làm được
- `07_bao_cao/chuong_frontend_asic.tex`: chương mới “Hoàn thiện luồng front-end ASIC”, gồm:
  - đặc tả PPA;
  - lint;
  - mô hình chuẩn và mutation;
  - coverage;
  - SDC;
  - tổng hợp sky130;
  - LEC/GLS;
  - DFT;
  - STA 3 corner và công suất;
  - bảng 11 bước trước/sau.
- `07_bao_cao/cap_nhat_bang.tex`: đoạn thêm/thay cho bảng 1.2, 1.3, mục 5.1, 7.1, 7.2, 7.3.
- `07_bao_cao/phu_luc_sdc_coverage.tex` + `i2c_master.sdc`: Phụ lục D (SDC) và E (coverage).
- `07_bao_cao/HUONG_DAN_CHEN.md`: nơi chèn, gói cần có, SHA RTL mới, việc phải làm trên Vivado.
- Lệnh chạy toàn bộ luồng (lint → sim → coverage → synth → LEC → GLS → DFT → STA → review) là `chay_tat_ca.sh`. Không viết thêm Makefile.

## Đã kiểm tra
- Mọi số liệu trong `.tex` được đối chiếu với `ket_qua/ngay6/`.
- Mô tả nhóm bin coverage được sửa theo tên bin thật trong `fcov.md`.

## Chưa làm / không làm được ở đây
- Chưa biên dịch LaTeX, vì máy không có TeX; báo cáo gốc chỉ có PDF.
- Chưa chạy Vivado build và timesim, vì cần máy có Vivado. Hai việc này ghi trong `HUONG_DAN_CHEN.md`.

## Bảng 11 bước front-end
Cả 11 bước đều có kết quả, trong `ket_qua/ngay6/BAO_CAO_REVIEW.md` (49/49).
