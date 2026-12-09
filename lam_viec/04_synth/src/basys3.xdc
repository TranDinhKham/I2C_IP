## =============================================================================
## basys3.xdc - Rang buoc chan va timing cho demo I2C Master tren Basys 3
## Chan lay theo file Basys-3-Master.xdc cua Digilent
## =============================================================================

## ---- Clock 100 MHz ----
set_property -dict { PACKAGE_PIN W5 IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk]
## Du tru them ngoai jitter Vivado tu tinh tu datasheet: dao dong 100 MHz tren
## board + nhieu nguon (Ngay 3 - rang buoc thoi gian day du hon)
set_clock_uncertainty -setup 0.200 [get_clocks sys_clk_pin]
set_clock_uncertainty -hold  0.050 [get_clocks sys_clk_pin]

## ---- Cong tac ----
set_property -dict { PACKAGE_PIN V17 IOSTANDARD LVCMOS33 } [get_ports {sw[0]}]
set_property -dict { PACKAGE_PIN V16 IOSTANDARD LVCMOS33 } [get_ports {sw[1]}]
set_property -dict { PACKAGE_PIN W16 IOSTANDARD LVCMOS33 } [get_ports {sw[2]}]
set_property -dict { PACKAGE_PIN W17 IOSTANDARD LVCMOS33 } [get_ports {sw[3]}]
set_property -dict { PACKAGE_PIN W15 IOSTANDARD LVCMOS33 } [get_ports {sw[4]}]
set_property -dict { PACKAGE_PIN V15 IOSTANDARD LVCMOS33 } [get_ports {sw[5]}]
set_property -dict { PACKAGE_PIN W14 IOSTANDARD LVCMOS33 } [get_ports {sw[6]}]
set_property -dict { PACKAGE_PIN W13 IOSTANDARD LVCMOS33 } [get_ports {sw[7]}]
set_property -dict { PACKAGE_PIN V2  IOSTANDARD LVCMOS33 } [get_ports {sw[8]}]
set_property -dict { PACKAGE_PIN T3  IOSTANDARD LVCMOS33 } [get_ports {sw[9]}]
set_property -dict { PACKAGE_PIN T2  IOSTANDARD LVCMOS33 } [get_ports {sw[10]}]
set_property -dict { PACKAGE_PIN R3  IOSTANDARD LVCMOS33 } [get_ports {sw[11]}]
set_property -dict { PACKAGE_PIN W2  IOSTANDARD LVCMOS33 } [get_ports {sw[12]}]
set_property -dict { PACKAGE_PIN U1  IOSTANDARD LVCMOS33 } [get_ports {sw[13]}]
set_property -dict { PACKAGE_PIN T1  IOSTANDARD LVCMOS33 } [get_ports {sw[14]}]
set_property -dict { PACKAGE_PIN R2  IOSTANDARD LVCMOS33 } [get_ports {sw[15]}]

## ---- LED ----
set_property -dict { PACKAGE_PIN U16 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN E19 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN U19 IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN V19 IOSTANDARD LVCMOS33 } [get_ports {led[3]}]
set_property -dict { PACKAGE_PIN W18 IOSTANDARD LVCMOS33 } [get_ports {led[4]}]
set_property -dict { PACKAGE_PIN U15 IOSTANDARD LVCMOS33 } [get_ports {led[5]}]
set_property -dict { PACKAGE_PIN U14 IOSTANDARD LVCMOS33 } [get_ports {led[6]}]
set_property -dict { PACKAGE_PIN V14 IOSTANDARD LVCMOS33 } [get_ports {led[7]}]
set_property -dict { PACKAGE_PIN V13 IOSTANDARD LVCMOS33 } [get_ports {led[8]}]
set_property -dict { PACKAGE_PIN V3  IOSTANDARD LVCMOS33 } [get_ports {led[9]}]
set_property -dict { PACKAGE_PIN W3  IOSTANDARD LVCMOS33 } [get_ports {led[10]}]
set_property -dict { PACKAGE_PIN U3  IOSTANDARD LVCMOS33 } [get_ports {led[11]}]
set_property -dict { PACKAGE_PIN P3  IOSTANDARD LVCMOS33 } [get_ports {led[12]}]
set_property -dict { PACKAGE_PIN N3  IOSTANDARD LVCMOS33 } [get_ports {led[13]}]
set_property -dict { PACKAGE_PIN P1  IOSTANDARD LVCMOS33 } [get_ports {led[14]}]
set_property -dict { PACKAGE_PIN L1  IOSTANDARD LVCMOS33 } [get_ports {led[15]}]

## ---- Nut nhan ----
set_property -dict { PACKAGE_PIN U18 IOSTANDARD LVCMOS33 } [get_ports btnC]
set_property -dict { PACKAGE_PIN T18 IOSTANDARD LVCMOS33 } [get_ports btnU]

## ---- I2C tren Pmod JA: JA1 = SCL, JA2 = SDA ----
## Bat dien tro keo len noi cua FPGA (yeu, vai chuc kOhm) - tren board that
## nen gan them dien tro 4.7k len 3.3V cho dung chuan I2C
set_property -dict { PACKAGE_PIN J1 IOSTANDARD LVCMOS33 PULLUP true DRIVE 8 SLEW SLOW } [get_ports i2c_scl]
set_property -dict { PACKAGE_PIN L2 IOSTANDARD LVCMOS33 PULLUP true DRIVE 8 SLEW SLOW } [get_ports i2c_sda]
## DRIVE 8 mA: chan chi keo xuong (open-drain), UM10204 yeu cau hut >= 3 mA
## tai V_OL <= 0.4 V (Standard-mode) - 8 mA du du tru; pull-up 4.7k chi ~0.7 mA.
## SLEW SLOW giam rung/nhieu tren day dai - I2C 100 kHz khong can suon nhanh.

## ---- Timing cho cac cong I/O ----
## Cong tac, nut nhan, LED va I2C (100 kHz) deu cham va khong dong bo voi clock
## 100 MHz. Tin hieu vao da qua bo dong bo 2 flip-flop nen khong can phan tich
## timing tu chan -> flip-flop dau tien.
## Vi sao KHONG dung set_input_delay/set_output_delay: khong co clock ngoai nao
## lien quan den cac chan nay (nguoi bam nut, LED, bus I2C tu dinh thoi theo
## micro giay). Thong so bus I2C (tLOW, tHIGH, tSU;DAT, tVD;DAT...) duoc dam bao
## boi bo chia 4 pha (2.5 us/quarter) va da do bang monitor M1 trong mo phong.
## Rang buoc ASIC day du (input/output delay, driver, load...) o
## 06_asic/constraints/i2c_master.sdc.
set_false_path -from [get_ports {sw[*] btnC btnU i2c_scl i2c_sda}]
set_false_path -to   [get_ports {led[*] i2c_scl i2c_sda}]

## ---- Dieu kien van hanh (cho report_power) ----
## Basys 3 de ban, khong quat: 25 C moi truong (mac dinh Vivado la 25 C).
set_operating_conditions -ambient_temp 25

## ---- Cau hinh bitstream ----
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
