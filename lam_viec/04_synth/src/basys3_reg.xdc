## =============================================================================
## basys3_reg.xdc - Rang buoc BO SUNG cho top che do thanh ghi (basys3_top_reg)
## Dung CUNG voi basys3.xdc (build.tcl tu doc ca hai khi chay voi tham so "reg").
## Chan lay theo file Basys-3-Master.xdc cua Digilent
## =============================================================================

## ---- Nut nhan them: BTNL chot dia chi thanh ghi, BTNR ghi 8 byte mau ----
set_property -dict { PACKAGE_PIN W19 IOSTANDARD LVCMOS33 } [get_ports btnL]
set_property -dict { PACKAGE_PIN T17 IOSTANDARD LVCMOS33 } [get_ports btnR]

## Nut nhan cham, qua bo dong bo 2 FF trong debounce.v -> khong phan tich timing
set_false_path -from [get_ports {btnL btnR}]
