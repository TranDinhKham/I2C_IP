# Ngày 5 — DFT (bước 9): chèn scan + sinh test vector

Chạy tất cả: `bash chay_tat_ca.sh`. Chạy riêng DFT: `bash 06_asic/dft/run_dft.sh <netlist> <thư_mục>`.

## 1. Chèn scan — `06_asic/dft/scan_insert.py`

- **76 FF → scan FF của chính thư viện:** 68 `sky130_fd_sc_hd__sdfrtp_1` + 8 `sdfstp_1`, với `next_state = (D & !SCE) | (SCD & SCE)` (đọc từ liberty). Không tự ghép mux thủ công.
- **1 chain**, thứ tự theo tên net Q (cố định, dễ đọc): `scan_in → ack_err → addr_r[0] → … → wdata_taken → scan_out`. Thứ tự đầy đủ ghi trong `scan_chain.txt`.
- **Cổng mới:** `scan_en`, `scan_in`, `test_mode` (vào), `scan_out` (ra, qua `buf_1`).
- **Reset khi test:** `rst_n_dft = rst_n | test_mode` (`or2_1`). Khi `test_mode = 1` reset không tác động, nên shift/capture không bị xoá. Đây là quy tắc DFT bắt buộc với reset bất đồng bộ.
- Script còn sinh bản **chế độ chức năng** (`i2c_master_scan_func.v`: `scan_en = test_mode = scan_in = 0`, cổng như bản gốc) để dùng cho LEC.

## 2. ATPG — `06_asic/dft/atpg.py` (tự viết, không phụ thuộc công cụ ngoài)

- **Mô hình full-scan:** 36 PI + 76 Q làm đầu vào; 15 PO + 76 D làm điểm quan sát.
- **Lỗi:** stuck-at-0/1 trên mọi chân của mọi cell tổ hợp, chân D của FF, net Q và PI — tổng **2 926 lỗi** (chưa gộp lỗi tương đương).
- **Hàm logic từng cell dịch thẳng từ thuộc tính `function` của liberty.**
- **3 pha:**
  1. Mẫu ngẫu nhiên song song bit (4 × 1024 mẫu): chỉ phát hiện ~69 %.
  2. **PODEM** cho phần còn lại: mục tiêu kích hoạt → backtrace → suy diễn 3 trị cho mạch tốt và mạch lỗi → đẩy qua D-frontier → quay lui. Duyệt hết mà không có vector thì lỗi **dư thừa (đã chứng minh)**.
  3. Nén: chỉ giữ mẫu lần đầu phát hiện ít nhất 1 lỗi, rồi mô phỏng lại toàn bộ.

**Vì sao mẫu ngẫu nhiên không đủ:** mọi cập nhật của FSM đều bị chặn bởi `qtick = (div_cnt == 249) && !stretch`. Mẫu ngẫu nhiên phải trúng đúng 8 bit `div_cnt` (1/256), cộng thêm trạng thái và phase. Đây là "logic kháng mẫu ngẫu nhiên" kinh điển (lỗi chưa phát hiện rải đều khắp logic, không dồn vào cell nào). Bằng chứng: lần chạy đầu chỉ dùng mẫu ngẫu nhiên, 16 × 1024 mẫu mới đạt 74,7 %.

| Kết quả | Giá trị |
|---|---|
| Tổng lỗi stuck-at | 2926 |
| Phát hiện bằng mẫu ngẫu nhiên | 2027 (69.3 %) |
| Phát hiện cuối cùng (sau PODEM) | **2905** |
| Dư thừa — PODEM duyệt hết, không thể kiểm | 21 |
| Bỏ dở | 0 |
| **Fault coverage** | **99.28 %** |
| **Test coverage** (loại lỗi dư thừa) | **100.00 %** |
| Số vector sau nén | **162** (mỗi vector: 76 nhịp shift + 1 capture) |
| Thời gian | ~206 s |

Danh sách 21 lỗi dư thừa có trong `atpg.md`.

## 3. Kiểm chứng DFT

| Kiểm tra | Kết quả |
|---|---|
| Netlist scan sạch (Yosys `check -assert`) | ĐẠT |
| Diện tích có scan | **4 524,3 µm²** (+12,3 % so với 4 028,9) ≤ 5 000 µm² — ĐẠT |
| LEC RTL ↔ netlist scan (scan tắt) | ĐẠT — 81/81 điểm chứng minh |
| Chain test (mẫu 0011…, 2N nhịp) | ĐẠT — 76/76 |
| **Chạy 162 vector ATPG trên netlist scan, mô hình cell sky130** | **ĐẠT — 14 818 phép so sánh, 0 sai** |
| Đối chứng âm: cài lỗi vào netlist scan (a21oi_1 → a21o_1) | ĐẠT — vector ATPG phát hiện (47 bit sai) |

**Kiểm chứng chéo:** dự đoán của bộ mô phỏng lỗi Python khớp **14 818/14 818** bit với mô phỏng netlist scan dùng mô hình cell Verilog của sky130, chạy qua đúng quy trình shift-in → capture → shift-out. TB được sinh tự động (`gen_tb_scan.py`) từ thứ tự PI/PO trong netlist.

**Lỗi đã sửa khi viết TB:** ban đầu `scan_en = 1` được bật trước cạnh capture, khiến capture biến thành thêm 1 nhịp shift. Mình phát hiện khi rà code, trước khi chạy.

## 4. Pipeline

DFT chạy song song trong bước 7 (cùng regression và GLS). Lượt `ket_qua/ngay5/`: **11/11 bước ĐẠT, REVIEW PASSED 48/48**, tổng 1 398 s (~23 phút).

| Mã | Nội dung | Kết quả |
|---|---|---|
| R23 | DFT: chain 76 FF, LEC (scan tắt) = RTL, TC ≥ 95 %, mọi vector đúng trên netlist scan, đối chứng âm bị bắt | ĐẠT — FC 99,28 %, TC 100 %, 162 vector, 21 dư thừa |

Ghi chú: lượt này chạy trên netlist **trước** timing repair. Từ Ngày 6, DFT chạy trên netlist sau repair (reset đi qua cây buffer); xem `NHAT_KY_NGAY6.md`.
