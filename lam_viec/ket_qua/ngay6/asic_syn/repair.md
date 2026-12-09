# Timing repair truoc layout (repair.py)

| Giai doan | Setup/recovery WNS (min 3 corner) | Hold/removal WNS | DRV |
|---|---|---|---|
| Sau tong hop | 0.110 ns | 0.053 ns | 5 |
| Sau buffer fanout | 0.110 ns | 0.053 ns | 1 |
| Sau 1 lan doi co + 0 FF set->reset + 0 phan ra cong | 0.110 ns | 0.053 ns | 0 |

## Nhat ky

- Ban dau: setup/recovery WNS 0.110 ns, hold/removal WNS 0.053 ns, DRV 5
- Buffer fanout: net rst_n co 76 tai -> 5 buffer buf_8 (<= 16 tai/buffer)
- Sau buffer fanout: setup 0.110, hold 0.053, DRV 1
- Vong 0: _573_ _clkbuf_1 -> _clkbuf_2: setup WNS 0.110 TNS 0.000, hold 0.053, DRV 0

REPAIR_PASSED
