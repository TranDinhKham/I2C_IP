# STA truoc layout - i2c_master sky130 (sta.py tu viet)

Netlist `i2c_master_scan.v`, SDC `i2c_master.sdc` (chu ky SDC 10.0 ns; moi corner dung chu ky muc tieu rieng), uncertainty setup 0.25 / hold 0.1 ns.
Clock ly tuong (truoc CTS), KHONG co tai day (truoc layout).

| Corner | Muc tieu | Setup WNS / TNS (ns) | Hold WNS / TNS (ns) | Recovery WNS | Removal WNS | DRV | Slew max (ns) | Fmax uoc luong |
|---|---|---|---|---|---|---|---|---|
| tt | 100 MHz (10.000 ns) | 5.260 / 0.000 | 0.147 / 0.000 | 9.103 | 0.387 | 0 | 0.420 | 211 MHz |
| ss | 95 MHz (10.526 ns) | 0.023 / 0.000 | 0.437 / 0.000 | 7.859 | 1.345 | 0 | 1.481 | 95 MHz |
| ff | 100 MHz (10.000 ns) | 5.743 / 0.000 | 0.100 / 0.000 | 9.323 | 0.246 | 0 | 0.286 | 235 MHz |

| Corner | Duong setup xau nhat | Diem dau | So tang cell | Ro ri | Noi tai | Chuyen mach | Tong (uoc luong) |
|---|---|---|---|---|---|---|---|
| tt | cong ra busy | _756_/CLK -> Q (_sdfrtp_1) | 6 | 2.00 nW | 0.3851 mW | 0.0697 mW | 0.4549 mW |
| ss | _737_/D (wbuf_r[0]) | _762_/CLK -> Q (_sdfrtp_1) | 7 | 0.09 nW | 0.1626 mW | 0.0334 mW | 0.1960 mW |
| ff | cong ra busy | _756_/CLK -> Q (_sdfrtp_1) | 6 | 5298.48 nW | 0.4938 mW | 0.0866 mW | 0.5857 mW |

Cong suat: alpha theo tung net tu mo phong GLS (7107112 chu ky, file act.txt); net khong co so lieu dung alpha 0.1; clock 2 chuyen/chu ky. Truong hop xau (alpha 0.1 moi net): tt 0.5795 mW, ss 0.2611 mW, ff 0.7440 mW.
Chi tiet duong: sta_<corner>.rpt

STA_PASSED
