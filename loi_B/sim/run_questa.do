# ============================================================================
# QuestaSim / ModelSim flow with code + functional coverage.
#   cd sim; vsim -c -do "do run_questa.do t15_random_regression"
#   (argument 1 = test name, default t03_write_1byte)
# Coverage: statements, branches, conditions, expressions, FSM, toggles
#           (+cover=bcesft) and the covergroups of tb/i2c_coverage.sv.
# STATUS: NOT RUN - Questa/ModelSim is not installed on the development
# machine (the Intel FPGA Lite install found there is incomplete).
# ============================================================================
if {[info exists 1]} { set TEST $1 } else { set TEST t03_write_1byte }
set R ../rtl
set T ../tb

if {[file exists work]} { vdel -lib work -all }
vlib work
vlog -sv +cover=bcesft +define+COVERAGE +incdir+$T \
    $R/i2c_pkg.sv $R/i2c_sync_filter.sv $R/i2c_bit_ctrl.sv $R/i2c_byte_ctrl.sv \
    $R/i2c_regs_apb.sv $R/i2c_master_top.sv
vlog -sv +define+COVERAGE +incdir+$T \
    $T/tb_pkg.sv $T/apb_bfm.sv $T/i2c_slave_model.sv $T/i2c_bus_monitor.sv \
    $T/i2c_scoreboard.sv $T/i2c_assertions.sv $T/i2c_coverage.sv $T/tb_top.sv

vsim -coverage -assertdebug -c work.tb_top +TEST=$TEST
run -all
coverage save out_$TEST.ucdb
coverage report -details -cvg -assert -code bcesft -file out_${TEST}_coverage.txt
quit -f
