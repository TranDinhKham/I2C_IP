#!/usr/bin/env bash
# ============================================================================
# Icarus Verilog flow for the system-level testbench.
#   sim/run_icarus.sh [-g] [-j N] [test ...]     (default: all tests T01..T19)
#     -g      simulate the post-synthesis netlist (syn/out/i2c_master_top_netlist.v,
#             define GATE_SIM) instead of the RTL
#     -j N    run N tests in parallel (default 4)
#     extra plusargs can be passed with PLUSARGS="+SEED=5 +VCD"
# Logs: sim/out/icarus[_gate]/<test>.log, summary: sim/out/regress_icarus[_gate].txt
# ============================================================================
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"

GATE=0; JOBS=4; TESTS=()
while [ $# -gt 0 ]; do
  case "$1" in
    -g) GATE=1 ;;
    -j) shift; JOBS="$1" ;;
    *)  TESTS+=("$1") ;;
  esac
  shift
done
ALL="t01_reset_check t02_reg_rw t03_write_1byte t04_write_multi t05_read_1byte t06_read_multi
t07_repeated_start t08_addr_nack t09_data_nack t10_clock_stretch t11_speed_100k_400k
t12_arbitration_lost t13_reset_mid_transfer t14_interrupt t15_random_regression
t16_en_abort t17_illegal_cmd t18_glitch_filter t19_bus_busy_external"
[ ${#TESTS[@]} -eq 0 ] && TESTS=($ALL)

R="$ROOT/rtl"; T="$ROOT/tb"
if [ $GATE -eq 1 ]; then
  OUT="$HERE/out/icarus_gate"; TAG=icarus_gate
  CELLS="$OSS/share/yosys/xilinx/cells_sim.v"
  DUT="-DGATE_SIM $ROOT/syn/out/i2c_master_top_netlist.v $CELLS"
  [ -f "$ROOT/syn/out/i2c_master_top_netlist.v" ] || { echo "netlist missing: run syn/run_syn.sh first"; exit 2; }
else
  OUT="$HERE/out/icarus"; TAG=icarus
  DUT="$R/i2c_pkg.sv $R/i2c_sync_filter.sv $R/i2c_bit_ctrl.sv $R/i2c_byte_ctrl.sv $R/i2c_regs_apb.sv $R/i2c_master_top.sv"
fi
mkdir -p "$OUT"; cd "$OUT"

echo "[icarus] compiling ($TAG)"
if ! iverilog -g2012 -Wall -I "$T" -o tb_top.vvp -s tb_top $DUT \
      "$T/tb_pkg.sv" "$T/apb_bfm.sv" "$T/i2c_slave_model.sv" "$T/i2c_bus_monitor.sv" \
      "$T/i2c_scoreboard.sv" "$T/i2c_assertions.sv" "$T/i2c_coverage.sv" "$T/tb_top.sv" \
      > compile.log 2>&1; then
  cat compile.log; exit 2
fi

run_one() {
  local t="$1"
  local start=$(date +%s)
  timeout 3600 vvp -n tb_top.vvp +TEST="$t" ${PLUSARGS:-} > "$t.log" 2>&1
  local end=$(date +%s)
  local res="FAIL"
  grep -q "^ TEST PASSED" "$t.log" && res="PASS"
  printf "%-24s %s  %4ds  %s\n" "$t" "$res" $((end-start)) "$(grep -m1 'scoreboard checks' "$t.log" | sed 's/^ *TEST [a-z0-9_]* : //')"
}
# run the tests in parallel (bash job control, JOBS at a time)
for t in "${TESTS[@]}"; do
  run_one "$t" > "$t.res" &
  while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do wait -n; done
done
wait
for t in "${TESTS[@]}"; do cat "$t.res"; done | sort > "$HERE/out/regress_$TAG.txt"
cat "$HERE/out/regress_$TAG.txt"
NPASS=$(grep -c " PASS " "$HERE/out/regress_$TAG.txt")
echo "[icarus] $NPASS / ${#TESTS[@]} tests passed ($TAG)"
[ "$NPASS" -eq "${#TESTS[@]}" ]
