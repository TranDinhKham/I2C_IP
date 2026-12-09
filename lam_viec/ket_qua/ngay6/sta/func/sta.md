# STA truoc layout - i2c_master sky130 (sta.py tu viet)

Netlist `i2c_master_sky130.v`, SDC `i2c_master.sdc` (chu ky SDC 10.0 ns; moi corner dung chu ky muc tieu rieng), uncertainty setup 0.25 / hold 0.1 ns.
Clock ly tuong (truoc CTS), KHONG co tai day (truoc layout).

| Corner | Muc tieu | Setup WNS / TNS (ns) | Hold WNS / TNS (ns) | Recovery WNS | Removal WNS | DRV | Slew max (ns) | Fmax uoc luong |
|---|---|---|---|---|---|---|---|---|
| tt | 100 MHz (10.000 ns) | 5.239 / 0.000 | 0.108 / 0.000 | 9.160 | 0.276 | 0 | 0.420 | 210 MHz |
| ss | 95 MHz (10.526 ns) | 0.110 / 0.000 | 0.539 / 0.000 | 8.132 | 0.916 | 0 | 1.481 | 96 MHz |
| ff | 100 MHz (10.000 ns) | 5.725 / 0.000 | 0.053 / 0.000 | 9.357 | 0.167 | 0 | 0.286 | 234 MHz |

| Corner | Duong setup xau nhat | Diem dau | So tang cell | Ro ri | Noi tai | Chuyen mach | Tong (uoc luong) |
|---|---|---|---|---|---|---|---|
| tt | cong ra busy | _756_/CLK -> Q (_dfrtp_1) | 6 | 1.71 nW | 0.4073 mW | 0.0925 mW | 0.4998 mW |
| ss | _737_/D (wbuf_r[0]) | _762_/CLK -> Q (_dfstp_1) | 6 | 0.10 nW | 0.1578 mW | 0.0453 mW | 0.2031 mW |
| ff | cong ra busy | _756_/CLK -> Q (_dfrtp_1) | 6 | 4871.99 nW | 0.5165 mW | 0.1157 mW | 0.6370 mW |

Cong suat: alpha du lieu 0.1 chuyen/chu ky (khong co STA_ACT); clock 2 chuyen/chu ky. Truong hop xau (alpha 0.1 moi net): tt 0.4998 mW, ss 0.2031 mW, ff 0.6370 mW.
Chi tiet duong: sta_<corner>.rpt

STA_PASSED
