@echo off
REM ============================================================
REM  Chay mo phong bang Icarus Verilog
REM    run_sim.bat            -> testbench loi IP (tb_i2c_master)
REM    run_sim.bat board      -> mo phong muc board Basys 3
REM    run_sim.bat reg        -> mo phong top che do thanh ghi (basys3_top_reg)
REM    them "wave" o cuoi de mo GTKWave, vd: run_sim.bat ip wave
REM ============================================================
setlocal
cd /d "%~dp0"

where iverilog >nul 2>nul
if errorlevel 1 set "PATH=C:\iverilog\bin;C:\iverilog\gtkwave\bin;%PATH%"

if not exist sim_out mkdir sim_out

set MODE=%1
if "%MODE%"=="" set MODE=ip

REM Bo kiem tra SVA (01_rtl\i2c_master_sva.sv) luon duoc bat khi mo phong
set IP=..\..\01_rtl\i2c_master.v ..\..\01_rtl\i2c_master_sva.sv

if /I "%MODE%"=="board" (
    set TOP=tb_basys3_top
    set SRC=%IP% ..\..\04_synth\src\debounce.v ..\..\04_synth\src\basys3_top.v ..\tb\i2c_slave_model.sv ..\tb\tb_basys3_top.sv
) else if /I "%MODE%"=="reg" (
    set TOP=tb_basys3_top_reg
    set SRC=%IP% ..\..\04_synth\src\debounce.v ..\..\04_synth\src\basys3_top_reg.v ..\tb\i2c_slave_model.sv ..\tb\tb_basys3_top_reg.sv
) else (
    set TOP=tb_i2c_master
    set SRC=%IP% ..\tb\i2c_slave_model.sv ..\tb\tb_i2c_master.sv
)

echo [1] Bien dich %TOP% ...
iverilog -g2012 -Wall -DI2C_ASSERT -o sim_out\%TOP%.vvp %SRC%
if errorlevel 1 (
    echo Loi bien dich!
    exit /b 1
)

echo [2] Chay mo phong ...
vvp -n sim_out\%TOP%.vvp +VCD=sim_out/%TOP%.vcd
if errorlevel 1 (
    echo MO PHONG FAILED
    exit /b 1
)

if /I "%2"=="wave" start gtkwave sim_out\%TOP%.vcd
endlocal
exit /b 0
