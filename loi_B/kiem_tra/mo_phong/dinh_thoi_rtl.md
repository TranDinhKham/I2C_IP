# Bảng định thời đo bởi `i2c_bus_monitor` (lõi B, RTL, Icarus 12)

Nguồn: log `ic12/sim/out/icarus/t03_write_1byte.log` và `ic12/sim/out/icarus/t11_speed_100k_400k.log`, khối "I2C bus monitor timing summary" in nguyên văn. PCLK 100 MHz; Sm: PRER = 199, Fm: PRER = 49. Giới hạn trong cột `limit` là UM10204 Rev.7 Bảng 11 (do monitor in).

## T03 write_1byte (Sm)

```
---------------- I2C bus monitor timing summary ----------------
  Mode Sm 100 kHz (limits UM10204 Rev.7 Table 11)
    parameter           n     min (ns)     max (ns)   limit (ns)
    T_SCL (f_SCL)      24      10120.0      10120.0      min 10000
    tLOW               28       6020.0       6110.0      min 4700
    tHIGH              27       4100.0       4100.0      min 4000
    tHD;STA             1       6000.0       6000.0      min 4000
    tSU;STO             1       6100.0       6100.0      min 4000
    tHD;DAT(DUT)       15       2020.0       2110.0      max 3450
    tSU;DAT            15       4000.0       4000.0      min 250
    f_SCL measured = 98.814 .. 98.814 kHz (limit 100 kHz); DUT period = 1012 .. 1012 PCLK cycles
  START=1 Sr=0 STOP=1 bytes=3 txn=1  timing_err=0 protocol_err=0
-----------------------------------------------------------------
```

## T11 speed_100k_400k (Sm và Fm)

```
---------------- I2C bus monitor timing summary ----------------
  Mode Sm 100 kHz (limits UM10204 Rev.7 Table 11)
    parameter           n     min (ns)     max (ns)   limit (ns)
    T_SCL (f_SCL)     192      10120.0      10120.0      min 10000
    tLOW              220       6020.0       6110.0      min 4700
    tHIGH             217       4100.0      12100.0      min 4000
    tSU;STA             1       6100.0       6100.0      min 4700
    tHD;STA             4       6000.0       6000.0      min 4000
    tSU;STO             3       6100.0       6100.0      min 4000
    tBUF                2      18120.0      18150.0      min 4700
    tHD;DAT(DUT)       65       2020.0       2110.0      max 3450
    tSU;DAT           127       4000.0       5755.0      min 250
    f_SCL measured = 98.814 .. 98.814 kHz (limit 100 kHz); DUT period = 1012 .. 1012 PCLK cycles
  Mode Fm 400 kHz (limits UM10204 Rev.7 Table 11)
    parameter           n     min (ns)     max (ns)   limit (ns)
    T_SCL (f_SCL)     192       2620.0       2620.0      min 2500
    tLOW              220       1520.0       1610.0      min 1300
    tHIGH             217       1100.0       3100.0      min 600
    tSU;STA             1       1600.0       1600.0      min 600
    tHD;STA             4       1500.0       1500.0      min 600
    tSU;STO             3       1600.0       1600.0      min 600
    tBUF                3       4620.0       9300.0      min 1300
    tHD;DAT(DUT)       70        520.0        610.0      max 900
    tSU;DAT           124       1000.0       1255.0      min 100
    f_SCL measured = 381.679 .. 381.679 kHz (limit 400 kHz); DUT period = 262 .. 262 PCLK cycles
  START=7 Sr=2 STOP=6 bytes=48 txn=6  timing_err=0 protocol_err=0
-----------------------------------------------------------------
```

## Tóm tắt min theo từng test (µs; riêng tHD;DAT lấy max; f_SCL lấy max, kHz)

Sinh bằng `python -I tools/timing_tab.py ic12/sim/out/icarus`. T01, T02, T18 không có giao dịch được đo.

| Test | Mode | fSCLmax(kHz) | tLOW | tHIGH | tSU;STA | tHD;STA | tSU;STO | tBUF | tHD;DATmax | tSU;DAT | per(cyc) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| T03 | Sm | 98.814 | 6.020 | 4.100 | - | 6.000 | 6.100 | - | 2.110 | 4.000 | 1012..1012 |
| T04 | Sm | 98.814 | 6.020 | 4.100 | - | 6.000 | 6.100 | 18.120 | 2.110 | 4.000 | 1012..1012 |
| T04 | Fm | 381.679 | 1.520 | 1.100 | - | 1.500 | 1.600 | 4.620 | 0.610 | 1.000 | 262..262 |
| T05 | Sm | 98.814 | 6.020 | 4.100 | 6.100 | 6.000 | 6.100 | 18.120 | 2.110 | 4.000 | 1012..1012 |
| T06 | Sm | 98.814 | 6.020 | 4.100 | 6.100 | 6.000 | 6.100 | 18.120 | 2.110 | 4.000 | 1012..1012 |
| T06 | Fm | 381.679 | 1.520 | 1.100 | 1.600 | 1.500 | 1.600 | 4.620 | 0.610 | 1.000 | 262..262 |
| T07 | Sm | 98.814 | 6.020 | 4.100 | 6.100 | 6.000 | 6.100 | - | 2.110 | 4.000 | 1012..1012 |
| T07 | Fm | 381.679 | 1.520 | 1.100 | 1.600 | 1.500 | 1.600 | 4.650 | 0.610 | 1.000 | 262..262 |
| T08 | Sm | 98.814 | 6.020 | 4.100 | - | 6.000 | 6.100 | 18.120 | 2.110 | 4.000 | 1012..1012 |
| T09 | Sm | 98.814 | 6.020 | 4.100 | - | 6.000 | 6.100 | 18.120 | 2.110 | 4.000 | 1012..1012 |
| T10 | Sm | 98.873 | 6.020 | 4.094 | 6.094 | 6.000 | 6.094 | 13.770 | 2.120 | 4.000 | 1011..1012 |
| T10 | Fm | 382.555 | 1.520 | 1.094 | 1.594 | 1.500 | 1.594 | 4.620 | 0.630 | 1.000 | 261..262 |
| T11 | Sm | 98.814 | 6.020 | 4.100 | 6.100 | 6.000 | 6.100 | 18.120 | 2.110 | 4.000 | 1012..1012 |
| T11 | Fm | 381.679 | 1.520 | 1.100 | 1.600 | 1.500 | 1.600 | 4.620 | 0.610 | 1.000 | 262..262 |
| T12 | Sm | 98.814 | 6.020 | 4.100 | 6.100 | 6.000 | 6.100 | 17.940 | 2.110 | 4.000 | 1012..1012 |
| T13 | Sm | 98.814 | 6.020 | 4.100 | 6.100 | 6.000 | 6.100 | 12.647 | 2.110 | 4.000 | 710..1012 |
| T14 | Fm | 381.679 | 1.520 | 1.100 | 1.600 | 1.500 | 1.600 | 4.650 | 0.640 | 1.000 | 262..262 |
| T15 | Sm | 98.902 | 6.020 | 4.091 | 6.091 | 6.000 | 6.092 | 13.740 | 2.130 | 4.000 | 1011..1012 |
| T15 | Fm | 382.995 | 1.520 | 1.091 | 1.591 | 1.500 | 1.591 | 4.620 | 0.630 | 1.000 | 261..262 |
| T16 | Sm | 98.814 | 6.020 | 4.100 | 6.100 | 6.000 | 6.100 | 18.120 | 2.110 | 4.000 | 1012..1012 |
| T16 | Fm | 381.679 | 1.520 | 1.094 | - | 1.500 | - | 53.325 | 0.520 | 1.000 | 262..262 |
| T17 | Fm | 381.679 | 1.520 | 1.100 | - | 1.500 | 1.600 | 7.710 | 25.330 | 1.000 | 262..262 |
| T19 | Sm | 100.000 | 5.000 | 4.100 | 6.100 | 5.000 | 5.000 | 5.350 | 2.110 | 2.500 | 1012..1012 |

Ghi chú:

- T11 khớp từng số với bảng mục 7.1 / 7.2 của `src_goc/doc/05_results.md` (Sm: f_SCL 98,814 kHz, tLOW 6,020–6,110 µs, tHIGH 4,100 µs, tHD;STA 6,000 µs, tSU;STO 6,100 µs, tBUF 18,12 µs, tHD;DAT 2,020–2,110 µs; Fm: 381,679 kHz, tLOW 1,520 µs, tHIGH 1,100 µs, tHD;DAT 0,520–0,610 µs). Mọi thông số đạt UM10204.
- T10 và T15 có clock stretching nên tHIGH min là 4,094 / 4,091 µs (Sm) và 1,094 / 1,091 µs (Fm), vẫn đạt (≥ 4,0 / ≥ 0,6 µs).
- T17: tHD;DAT max 25,330 µs được monitor ghi nhưng không kiểm, vì pha thấp đó là lúc master giữ SCL chờ lệnh phần mềm (monitor không tính lỗi, `timing_err=0`).
- T19: f_SCL 100,000 kHz, tLOW 5,0 µs là của master phụ bit-bang trong testbench, không phải DUT.
