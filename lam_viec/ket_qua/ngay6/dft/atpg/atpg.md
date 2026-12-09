# ATPG stuck-at (full-scan) - i2c_master sky130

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

## Loi du thua (21)

- `_629_.A2` (net `_102_`) stuck-at-0
- `_637_.A` (net `_103_`) stuck-at-0
- `_775_.A` (net `sda_sync[1]`) stuck-at-0
- `_775_.A` (net `sda_sync[1]`) stuck-at-1
- `_775_.X` (net `sda_in`) stuck-at-0
- `_775_.X` (net `sda_in`) stuck-at-1
- `_776_.A` (net `scl_sync[1]`) stuck-at-0
- `_776_.A` (net `scl_sync[1]`) stuck-at-1
- `_776_.X` (net `scl_in`) stuck-at-0
- `_776_.X` (net `scl_in`) stuck-at-1
- `_372_.A` (net `_078_`) stuck-at-0
- `_422_.A` (net `_101_`) stuck-at-1
- `_423_.A1` (net `_101_`) stuck-at-0
- `_431_.A1` (net `_101_`) stuck-at-0
- `_431_.C1` (net `_219_`) stuck-at-1
- `_638_.B` (net `_102_`) stuck-at-0
- `_658_.A2` (net `_092_`) stuck-at-1
- `_366_.A` (net `_092_`) stuck-at-1
- `_400_.A1` (net `_084_`) stuck-at-1
- `_400_.A2` (net `_086_`) stuck-at-1
- `_580_.A2` (net `_103_`) stuck-at-0

ATPG_PASSED
