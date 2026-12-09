# Timing repair truoc layout (repair.py)

| Giai doan | Setup/recovery WNS (min 3 corner) | Hold/removal WNS | DRV |
|---|---|---|---|
| Sau tong hop | -0.098 ns | 0.100 ns | 1 |
| Sau buffer fanout | -0.098 ns | 0.100 ns | 0 |
| Sau 0 lan doi co + 1 FF set->reset + 0 phan ra cong | 0.023 ns | 0.100 ns | 0 |

## Nhat ky

- Ban dau: setup/recovery WNS -0.098 ns, hold/removal WNS 0.100 ns, DRV 1
- Buffer fanout: net scan_en co 76 tai -> 5 buffer buf_8 (<= 16 tai/buffer)
- Sau buffer fanout: setup -0.098, hold 0.100, DRV 0
- Vong 0: _762_ _sdfstp_1 -> inv+dfrtp+inv (Q scl_sync[1]): setup WNS 0.023 TNS 0.000, hold 0.100, DRV 0

REPAIR_PASSED
