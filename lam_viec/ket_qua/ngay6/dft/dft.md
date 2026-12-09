# DFT - scan chain + ATPG (i2c_master, sky130_fd_sc_hd)

| Buoc | Ket qua |
|---|---|
| Chen scan | SCAN_INSERT: 76 FF -> scan (68 sdfrtp, 8 sdfstp), 1 chain, +or2 +buf |
| Timing repair netlist scan | dat - Sau 0 lan doi co + 1 FF set->reset + 0 phan ra cong 0.023 ns 0.100 ns 0 |
| Netlist scan sach (check -assert) | dat - dien tich 4684.5 um2 |
| Dien tich co scan <= muc tieu 5000 um2 | dat |
| LEC RTL <-> netlist scan (scan tat) | dat - Of those cells 81 are proven and 0 are unproven. |
| ATPG | ATPG: phat hien 2905/2926 (FC 99.28 %), du thua 21, TC 100.00 %, 162 mau, 361 s |
| Chain test + vector ATPG tren netlist scan (mo hinh cell sky130) | dat - CHAIN_TEST N=76 checks=76 errors=0; SCAN_ATPG patterns=162 checks=14818 errors=0 |
| Doi chung am: netlist scan cai loi (a21oi_1 -> a21o_1) | dat - vector ATPG phat hien (errors=47) |

| Muc | Gia tri |
|---|---|
| Cell to hop / FF | 354 / 76 |
| Cell mang reset (loai khoi tap loi scan, kiem bang test reset) | 5 |
| Dau vao (PI + Q cua FF) / quan sat (PO + D cua FF) | 36 + 76 / 15 + 76 |
| Tong loi stuck-at (chua gom) | 2926 |
| Phat hien bang mau ngau nhien (4 x 1024) | 2027 |
| Phat hien sau PODEM (bo mau cuoi) | 2905 |
| Du thua - PODEM duyet het, khong the kiem | 21 |
| Bo do (vuot 2000 lan quay lui) / con lai | 0 |
| **Fault coverage** (phat hien / tong) | **99.28 %** |
| **Test coverage** (phat hien / (tong - du thua)) | **100.00 %** |
| So mau sau nen | 162 |
| Thoi gian | 361 s, seed 2026 |

DFT_PASSED
