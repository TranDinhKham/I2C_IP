# STA truoc layout - 3 corner (sta.py)

## Netlist chuc nang (sau tong hop + repair)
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

## Netlist scan (signoff)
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

Hoat dong chuyen mach: GLS netlist scan (che do chuc nang), seed 42 +CORE_ONLY, 7107112 chu ky, TB dat (act/sim.log); 0 net khong co so lieu -> alpha 0.1

Cong suat dong (tt, netlist scan, theo hoat dong mo phong): 0.4549 mW, muc tieu <= 0.5 mW -> DAT
Truong hop xau, alpha 0.1 moi net (chi tham khao): 0.5795 mW

Ham ly: clock ly tuong (truoc CTS), khong tai day (truoc layout); STA tu viet, chua doi chieu OpenSTA.
Chi tiet duong: func/sta_<corner>.rpt, scan/sta_<corner>.rpt

STA_PASSED
