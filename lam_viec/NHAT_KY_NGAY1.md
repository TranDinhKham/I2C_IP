# Ngày 1 — Môi trường, lint, chạy lại baseline

## Bố cục thư mục gốc `TKVMS_LoiIP\`

| Thư mục | Nội dung |
|---|---|
| `23200086_..._TranDinhKham\` | Gói nộp gốc — **không sửa** |
| `tools\oss-cad-suite\` | OSS CAD Suite 2026-12-08 (không nộp) |
| `lam_viec\` | Bản làm việc, sau này chép ngược vào gói nộp |
| `KE_HOACH_toi_uu_front_end.md` | Kế hoạch 7 ngày |

## Công cụ

| Công cụ | Phiên bản |
|---|---|
| Yosys | 0.71+218 (6291ebf7e) |
| Icarus Verilog | 14.0 (devel) — báo cáo cũ dùng 12.0 |
| Verilator | 5.055 devel |
| eqy / sby | có trong OSS CAD Suite |

## 1. Lint (bước 6a)

Chạy: `bash 02_verif/lint/run_lint.sh` → log `02_verif/lint/lint.log`.

Kết quả trên RTL gốc (`01_rtl_goc/`, SHA `f7b87e1f…`), Verilator `-Wall`:

| Phạm vi | Cảnh báo | Xử lý |
|---|---|---|
| `i2c_master.v` | 1 × WIDTHEXPAND: `div_cnt == QDIV - 1` so 8 bit với 32 bit | **Sửa RTL** |
| `i2c_master_sva.sv` | 15 × BLKSEQ, 1 PROCASSINIT, 1 UNUSEDPARAM, 1 SYNCASYNCNET — đều do bộ đếm lỗi `err_cnt` / bảng mã trạng thái của checker chỉ dùng mô phỏng | Waiver có giải thích (`waiver.vlt`), không sửa SVA |
| `basys3_top*.v` | PINCONNECTEMPTY (cổng ra bỏ trống cố ý), PROCASSINIT + SYNCASYNCNET cho `rst_sync = 2'b00` (reset sau cấu hình FPGA) | Waiver có giải thích |

Sửa trong `01_rtl/i2c_master.v` (không đổi hành vi):

```verilog
localparam integer         QDIV_M1   = QDIV - 1;
localparam [DIV_W-1:0]     QDIV_LAST = QDIV_M1[DIV_W-1:0];
...
wire qtick = (div_cnt == QDIV_LAST) && !stretch;
```

Kết quả sau khi sửa: **LINT PASSED**
- Lõi IP, **không dùng waiver**: 0 cảnh báo, ở cả 4 cấu hình tham số (QDIV 250 / 2 / 1 và cấu hình formal).
- Lõi + SVA, `basys3_top`, `basys3_top_reg` (có waiver): 0 cảnh báo.
- Yosys `check -assert`: không có net thiếu nguồn lái, net nhiều nguồn lái hay vòng tổ hợp; không có latch (QDIV 250 / 2 / 1).

## 2. Chứng minh RTL mới ≡ RTL gốc

Chạy: `bash 02_verif/lint/equiv_rtl_goc_vs_moi.sh` → `02_verif/lint/equiv.log`

| Cấu hình | Kết quả |
|---|---|
| SYS=100 MHz, I2C=100 kHz (QDIV=250) | 84/84 `$equiv` đã chứng minh |
| SYS=800 kHz (QDIV=2) | 77/77 |
| SYS=400 kHz (QDIV=1) | 77/77 |

Đối chứng âm: bản cài lỗi `ack_err <= ~sda_in` (`02_verif/lint/mutant/`) → **1 unproven, báo lỗi** → phép kiểm tương đương có khả năng bắt lỗi thật (`equiv_mutant_control.log`).

## 3. Tổng hợp Yosys (synth_xilinx, Artix-7)

| Thiết kế | RTL gốc | RTL mới | Báo cáo cũ (Yosys 0.71) |
|---|---|---|---|
| Lõi IP | 139 LUT / 76 FF | 139 LUT / 76 FF | 135 / 76 |
| basys3_top | 121 / 85 | 121 / 85 | 121 / 85 |
| basys3_top_reg | 260 / 231 | 260 / 231 | 260 / 231 |

Hai RTL cho kết quả giống hệt nhau. LUT của lõi lệch 4 so với báo cáo cũ là do Yosys bản mới hơn (ABC ánh xạ khác), số FF không đổi.

## 4. Regression + review tự động — `ket_qua/ngay1_lan1/`

Lệnh duy nhất chạy hết (Git Bash, trong `lam_viec\`):

```bash
bash chay_tat_ca.sh                 # kết quả: ket_qua/<ngày-giờ>/
bash chay_tat_ca.sh ket_qua/ten_rieng
```

Script chạy liền 6 bước, bước lỗi không chặn bước sau. Tổng kết ghi vào `TONG_KET.txt`, review ghi vào `BAO_CAO_REVIEW.md`. Exit code 0 nghĩa là mọi thứ đều đạt.

| Bước | Thời gian | Kết quả |
|---|---|---|
| 1. Kiểm tra công cụ | 1 s | ĐẠT |
| 2. Lint | 6 s | ĐẠT |
| 3. Tương đương RTL gốc vs mới (+ đối chứng âm) | 4 s | ĐẠT |
| 4. Tổng hợp Yosys Artix-7 | 45 s | ĐẠT |
| 5. Regression RTL gốc + RTL mới, song song (15 mục mỗi bản) | 595 s | ĐẠT |
| 6. Review tự động | 0 s | **REVIEW PASSED (34/34)** |

Regression trên RTL mới (SHA `6f4e60f0…`):

| Mục | Kết quả |
|---|---|
| Seed 1 / 42 / 2026 | 2067 / 2060 / 2054 phép kiểm — **trùng bản nộp** |
| Thời điểm `$finish` mỗi seed | trùng từng ps với RTL gốc và bản nộp → hành vi giống hệt từng chu kỳ |
| SVA | 0 vi phạm / 15 assertion |
| Monitor thời gian UM10204 | 0 lỗi, số mẫu từng nhóm trùng bản nộp |
| Probe param / stretch / reset | trùng bản nộp (45×3, 240, 10 phép kiểm) |
| Board / board_reg (Icarus) | 10 / 36 phép kiểm |
| Đối chứng âm monitor (5 lỗi cài) | cả 5 bị bắt |
| Formal k-induction | SUCCESS |

34 mục review gồm: công cụ (R1), lint (R2), tương đương + đối chứng âm (R3), regression (R4), số phép kiểm (R5), SVA (R6), timing + khớp từng chu kỳ (R7), probe/board (R8), formal (R9), tài nguyên (R10), quy mô thay đổi RTL (R11), SHA của RTL gốc và SVA (R12).

## 5. Chưa chạy lại được trên máy này

- `02_negative_control/control_payload`, `control_final_nack`, `control_read_ack`, `control_x/z` và `03_mutation/*`: cần các file mutant RTL (`rtl/mutant_payload.v`…, xem `summary.json`). Các file này **không có trong gói nộp** nên chưa chạy lại được. Nếu máy Hoàng còn giữ, chép vào để tái lập.
- `04_board_xsim` và mọi bước Vivado: cần Vivado. RTL đã đổi SHA nên phải chạy lại `build.tcl` trên máy có Vivado. LEC đã chứng minh logic tương đương, nên số LUT/FF/WNS dự kiến không đổi.

## 6. Việc dọn dẹp cho nhóm

- `C:\tools\oss-cad-suite.tgz` (562 MB) là file nén còn sót lại sau khi đã giải nén vào `TKVMS_LoiIP\tools\`. Claude không được phép xóa, nhóm tự xóa file này và thư mục `C:\tools`.
