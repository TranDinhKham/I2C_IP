#!/usr/bin/env bash
# ============================================================================
# Run the I2C master simulation with Icarus Verilog.
#
#   sim/run.sh            normal run, 100 kHz (Standard-mode)
#   sim/run.sh fast       380 kHz (Fast-mode limits)
#   sim/run.sh bug1       inject BUG_LSB_FIRST  -> the testbench must FAIL
#   sim/run.sh bug2       inject BUG_NO_STRETCH -> the testbench must FAIL
#   sim/run.sh all        all four runs + summary
#
# Extra plusargs: PLUSARGS="+SEED=7 +VCD" sim/run.sh
# Logs: sim/out/<run>.log    Waveform (+VCD): sim/out/wave.vcd
# ============================================================================
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
[ -d "$OSS/bin" ] && export PATH="$OSS/bin:$OSS/lib:$PATH"
OUT="$HERE/out"; mkdir -p "$OUT"

SRC="$ROOT/rtl/i2c_master.v $ROOT/tb/i2c_slave_model.v $ROOT/tb/i2c_monitor.v $ROOT/tb/tb_i2c_master.sv"

run_one() {   # name  freq  defines
    local name=$1 freq=$2 defs=$3
    iverilog -g2012 -Wall -Wno-timescale -o "$OUT/$name.vvp" \
        -P tb_i2c_master.I2C_FREQ=$freq $defs $SRC > "$OUT/$name.build.log" 2>&1 \
        || { cat "$OUT/$name.build.log"; echo "BUILD FAILED"; return 2; }
    ( cd "$OUT" && vvp -n "$name.vvp" ${PLUSARGS:-} ) > "$OUT/$name.log" 2>&1
    grep -v "^VCD info" "$OUT/$name.log"
}

result() { grep -q "RESULT: TEST PASSED" "$OUT/$1.log" && echo PASSED || echo FAILED; }

case "${1:-normal}" in
    normal) run_one normal 100000 "" ;;
    fast)   run_one fast   380000 "" ;;
    bug1)   run_one bug1   100000 "-DBUG_LSB_FIRST" ;;
    bug2)   run_one bug2   100000 "-DBUG_NO_STRETCH" ;;
    all)
        run_one normal 100000 ""                  > /dev/null
        run_one fast   380000 ""                  > /dev/null
        run_one bug1   100000 "-DBUG_LSB_FIRST"   > /dev/null
        run_one bug2   100000 "-DBUG_NO_STRETCH"  > /dev/null
        echo "run      expected  got"
        printf "normal   PASSED    %s\n" "$(result normal)"
        printf "fast     PASSED    %s\n" "$(result fast)"
        printf "bug1     FAILED    %s\n" "$(result bug1)"
        printf "bug2     FAILED    %s\n" "$(result bug2)"
        ;;
    *) echo "usage: sim/run.sh [normal|fast|bug1|bug2|all]"; exit 1 ;;
esac
