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

Sai khac dau tien mo hinh chuan bao cho moi mutant:

- **M1_ack_byte_cuoi_doc**: `[383475000 ns] REF_MODEL_MISMATCH: byte doc 0/1: master lai  ACK, mo hinh NACK`
- **M2_bo_qua_nack_du_lieu**: `[14285065000 ns] REF_MODEL_MISMATCH: STOP sau NACK: mong doi STOP(bit=1), thay BYTE a4/NACK`
- **M3_bo_qua_nack_dia_chi**: `[9402375000 ns] REF_MODEL_MISMATCH: STOP sau NACK: mong doi STOP(bit=1), thay BYTE 5a/NACK`
- **M4_rw_sai_khi_co_thanh_ghi**: `[11975555000 ns] REF_MODEL_MISMATCH: byte dia chi: byte tren bus a9, mo hinh a8`
- **M5_lay_truoc_thua_1_byte**: `[11882885000 ns] REF_MODEL_MISMATCH: so xung wdata_taken = 9, mo hinh 8 (n=8, gui 8 byte)`
- **M6_thieu_rdata_valid_cuoi**: `[401045000 ns] REF_MODEL_MISMATCH: so xung rdata_valid = 0, so byte doc tren bus = 1`
- **M7_thua_1_byte**: `[273235000 ns] REF_MODEL_MISMATCH: STOP: mong doi STOP(bit=1), thay BYTE ff/ ACK`
- **M8_khong_co_sr**: `[12155915000 ns] REF_MODEL_MISMATCH: repeated START: mong doi START(bit=1), thay BYTE a9/ ACK`

MUTATION_PASSED
