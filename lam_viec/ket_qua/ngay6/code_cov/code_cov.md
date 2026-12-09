# Code coverage - 01_rtl/i2c_master.v (Verilator)

| Loai | Dat | Tong | Ty le | Nguong | Ket qua |
|---|---|---|---|---|---|
| line | 173 | 173 | 100.0 % | >= 95 % | DAT |
| branch | 192 | 192 | 100.0 % | >= 90 % | DAT |
| expr | 43 | 43 | 100.0 % | >= 90 % | DAT |
| toggle | 244 | 244 | 100.0 % | >= 90 % | DAT |

Diem duoc waiver (khong tinh vao mau so): 1

| Dong | Loai | Diem | So lan | Ly do |
|---|---|---|---|---|
| 371 | branch | `case` | 0 | Nhanh default cua case(state): FSM chi co 10 ma 0..9. Assertion A1 (state <= S_RESTART) duoc CHUNG MINH HINH THUC (k-induction, 03_formal/i2c_formal.ys) dung voi moi chuoi dau vao -> nhanh nay khong the chay. Giu lai lam logic phong ve (an toan khi SEU), khong phai code chet do loi thiet ke. |

## Diem chua phu

CODE_COV_PASSED
