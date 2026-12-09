@echo off
REM ============================================================================
REM run_timesim.bat - Mo phong CO TIMING sau place & route (post-route timesim)
REM                   top Basys 3 bang Vivado XSim, netlist + SDF tu build.tcl
REM
REM CAN: Vivado 2023.2 (xvlog/xelab/xsim trong PATH, bien XILINX_VIVADO).
REM      Chay build.tcl truoc de co 04_synth\build\basys3_top_timesim.v va .sdf
REM Chay (tu thu muc goc goi nop, duong dan KHONG dau / KHONG cach):
REM      04_synth\scripts\run_timesim.bat
REM Ket qua: 04_synth\build\timesim\xsim.log - phai co dong BOARD_XSIM_PASSED
REM
REM Testbench: 02_verif\tb\tb_board_xsim.sv (giong mo phong RTL muc board, bam
REM nut that voi chong doi 10 ms). Dat: cung 17 phep kiem nhu ban RTL, nhung
REM day la netlist da route voi tre thuc te tu SDF (max delay, Artix-7 -1).
REM ============================================================================
setlocal
set ROOT=%~dp0..\..
set B=%ROOT%\04_synth\build
set W=%B%\timesim
if not exist "%B%\basys3_top_timesim.v" (
    echo THIEU %B%\basys3_top_timesim.v - chay build.tcl truoc
    exit /b 1
)
if "%XILINX_VIVADO%"=="" (
    echo THIEU bien XILINX_VIVADO - mo "Vivado Tcl Shell" hoac chay settings64.bat
    exit /b 1
)
if not exist "%W%" mkdir "%W%"
copy /y "%B%\basys3_top_timesim.sdf" "%W%\" >nul
cd /d "%W%"

call xvlog --sv "%ROOT%\02_verif\tb\tb_board_xsim.sv" "%ROOT%\02_verif\tb\i2c_slave_model.sv" > xvlog_tb.log 2>&1 || goto :fail
call xvlog "%B%\basys3_top_timesim.v" > xvlog_net.log 2>&1 || goto :fail
call xvlog "%XILINX_VIVADO%\data\verilog\src\glbl.v" > xvlog_glbl.log 2>&1 || goto :fail
REM -sdfmax: tre lon nhat (worst) cho instance dut; transport delay cho day noi
call xelab -L simprims_ver -L unisims_ver -transport_int_delays -pulse_r 0 -pulse_int_r 0 ^
     -sdfmax /tb_board_xsim/dut=basys3_top_timesim.sdf ^
     -timescale 1ns/1ps -s timesim tb_board_xsim glbl > xelab.log 2>&1 || goto :fail
call xsim timesim -R > xsim.log 2>&1
findstr /c:"BOARD_XSIM_PASSED" xsim.log >nul || goto :fail
findstr /i /c:"sdf" xelab.log
echo TIMESIM_PASSED - xem %W%\xsim.log
exit /b 0

:fail
echo TIMESIM_FAILED - xem log trong %W%
exit /b 1
