#!/usr/bin/env bash
# ============================================================================
# Vivado XSim flow for the system-level testbench.
#   sim/run_xsim.sh [test] [extra xsim -testplusarg ...]
#   e.g. sim/run_xsim.sh t15_random_regression
# STATUS: NOT RUN - Vivado/XSim is not installed on the development machine.
# The same sources run on Verilator and Icarus (sim/run_verilator.sh,
# sim/run_icarus.sh). Covergroups and SVA are compiled (COVERAGE defined).
# ============================================================================
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
TEST="${1:-t03_write_1byte}"
OUT="$HERE/out/xsim"; mkdir -p "$OUT"; cd "$OUT"
R="$ROOT/rtl"; T="$ROOT/tb"
xvlog -sv -d COVERAGE -i "$T" \
    "$R/i2c_pkg.sv" "$R/i2c_sync_filter.sv" "$R/i2c_bit_ctrl.sv" "$R/i2c_byte_ctrl.sv" \
    "$R/i2c_regs_apb.sv" "$R/i2c_master_top.sv" \
    "$T/tb_pkg.sv" "$T/apb_bfm.sv" "$T/i2c_slave_model.sv" "$T/i2c_bus_monitor.sv" \
    "$T/i2c_scoreboard.sv" "$T/i2c_assertions.sv" "$T/i2c_coverage.sv" "$T/tb_top.sv"
xelab -debug typical -top tb_top -snapshot tb_top_sim
xsim tb_top_sim -R -testplusarg "TEST=$TEST" -log "$TEST.log"
grep -E "TEST (PASSED|FAILED)" "$TEST.log"
