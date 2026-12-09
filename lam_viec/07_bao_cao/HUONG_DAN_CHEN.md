# Hướng dẫn chèn vào báo cáo LaTeX

Báo cáo nộp chỉ có PDF, không có nguồn LaTeX trong thư mục, nên các đoạn dưới đây được viết sẵn để nhóm chèn vào nguồn của mình. **Chưa biên dịch thử**, vì máy này không có LaTeX: cần biên dịch và soát lại sau khi chèn.

## Gói cần có trong preamble
```latex
\usepackage{booktabs}
\usepackage{tabularx}
\usepackage{array}
\usepackage{listings}
```
Ký tự `µ` và `²` được gõ trực tiếp: với pdfLaTeX cần `\usepackage[utf8]{inputenc}` và gói `textcomp`; XeLaTeX/LuaLaTeX dùng được ngay.

## Thứ tự chèn
| File | Chèn ở đâu |
|---|---|
| `chuong_frontend_asic.tex` | `\input` sau chương 5 (FPGA), trước chương APB3. Các chương sau tự lùi số |
| `cap_nhat_bang.tex` | Từng khối có nhãn `[1.2]`, `[1.3]`, `[5.1]`, `[7.1]`, `[7.2]`, `[7.3]`: làm theo chú thích THÊM / THAY |
| `phu_luc_sdc_coverage.tex` | Sau Phụ lục C; để `i2c_master.sdc` (đã copy vào đây) cạnh file `.tex` |

Phụ lục A (cấu trúc thư mục) cần thêm các dòng:
- `00_doc/` (spec, ppa_targets.json);
- `06_asic/` (constraints, syn, lec, gls, dft, sta);
- `chay_tat_ca.sh`.

Phụ lục B (lệnh chạy lại) cần thêm lệnh `bash chay_tat_ca.sh ket_qua/<ten>`.

## Số liệu: nguồn
Mọi số liệu lấy từ `ket_qua/ngay6/`, lượt chạy đạt 49/49:
- `BAO_CAO_REVIEW.md`;
- `asic_syn/`;
- `dft/dft.md`;
- `sta/sta.md`;
- `fcov.md`;
- `code_cov/code_cov.md`;
- `mutants/mutants.md`.

## Việc nhóm phải tự làm trên máy có Vivado
1. Chạy lại `04_synth/scripts/build.tcl`: RTL đổi SHA và XDC đã sửa. Cập nhật `04_synth/report/vivado/summary.json` với SHA256 RTL mới `6f4e60f0eb8322a83420d4b39dd43c0eee3370e51b7db93d3ed80c1acf2e5d16` (RTL cũ: `f7b87e1f…`). Kiểm tra LUT/FF/WNS ở bảng 5.1/5.2 (dự kiến không đổi, vì RTL được chứng minh tương đương).
2. Chạy `04_synth/scripts/run_timesim.bat` (XSim với SDF sau route), rồi bỏ ý “chưa chạy SDF” ở 7.2 nếu đạt.
