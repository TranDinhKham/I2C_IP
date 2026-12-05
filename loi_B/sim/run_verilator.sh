#!/usr/bin/env bash
# ============================================================================
# Verilator flow (primary RTL simulator): SVA (--assert), functional coverage
# (covergroups, -DCOVERAGE) and code coverage (--coverage).
#   sim/run_verilator.sh [-j N] [test ...]       (default: all tests T01..T19)
#     extra plusargs: PLUSARGS="+SEED=5 +VCD"
# Logs: sim/out/verilator/<test>.log, coverage: sim/out/verilator/cov/<test>.dat,
# merged coverage: sim/out/verilator/coverage_merged.dat,
# summary: sim/out/regress_verilator.txt
# Needs a C++ compiler + make (MSYS2 ucrt64 g++ / make on this machine).
# ============================================================================
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
MSYS="${MSYS:-/c/msys64}"
export PATH="$OSS/bin:$OSS/lib:$MSYS/ucrt64/bin:$MSYS/usr/bin:$PATH"

JOBS=4; TESTS=()
while [ $# -gt 0 ]; do
  case "$1" in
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

OUT="$HERE/out/verilator"
mkdir -p "$OUT/cov" "$OUT/tmp"
cd "$OUT"
# g++ needs a writable temp directory (TMP may be unset in some shells)
TMPW="$(cygpath -w "$OUT/tmp" 2>/dev/null || echo "$OUT/tmp")"
ENVTMP=(env TMP="$TMPW" TEMP="$TMPW" TMPDIR="$TMPW")

R="$ROOT/rtl"; T="$ROOT/tb"
SRC="$R/i2c_pkg.sv $R/i2c_sync_filter.sv $R/i2c_bit_ctrl.sv $R/i2c_byte_ctrl.sv $R/i2c_regs_apb.sv $R/i2c_master_top.sv
     $T/tb_pkg.sv $T/apb_bfm.sv $T/i2c_slave_model.sv $T/i2c_bus_monitor.sv $T/i2c_scoreboard.sv
     $T/i2c_assertions.sv $T/i2c_coverage.sv $T/tb_top.sv"

if [ "${NOBUILD:-0}" = "1" ]; then echo "[verilator] NOBUILD=1: reusing obj_dir"; else
echo "[verilator] building"
# 1) generate C++ (Verilator from OSS CAD Suite)
"${ENVTMP[@]}" verilator --cc --exe --main --timing --assert --coverage -DCOVERAGE     -Wno-fatal -Wno-lint -Wno-style -Wno-PROCASSINIT -Wno-INITIALDLY     -I"$T" --top-module tb_top --Mdir obj_dir -o simv $SRC > build.log 2>&1     || { grep -E "%Error" build.log | head -30; echo "[verilator] verilation failed"; exit 2; }
# 2) compile + link with the MSYS2 toolchain first in PATH (the OSS CAD Suite
#    DLLs in front of it break ld.exe on this machine), retried because the
#    Windows link step can fail when the output file is still locked.
MSYSPATH="$MSYS/ucrt64/bin:$MSYS/usr/bin:$PATH"
for try in 1 2 3; do
  rm -f obj_dir/simv.exe obj_dir/simv
  (cd obj_dir && env PATH="$MSYSPATH" TMP="$TMPW" TEMP="$TMPW" TMPDIR="$TMPW" make -j 8 -f Vtb_top.mk >> ../build.log 2>&1)
  if [ -s obj_dir/simv.exe ] || [ -s obj_dir/simv ]; then break; fi
  sleep 3
done
fi
SIMV=obj_dir/simv.exe; [ -s "$SIMV" ] || SIMV=obj_dir/simv
if [ ! -s "$SIMV" ]; then grep -E "%Error|error" build.log | head -30; echo "[verilator] build failed"; exit 2; fi

run_one() {
  local t="$1"
  local start=$(date +%s)
  env PATH="$MSYS/ucrt64/bin:$PATH" timeout 3600 "./$SIMV" +TEST="$t" ${PLUSARGS:-} +verilator+coverage+file+cov/$t.dat > "$t.log" 2>&1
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
for t in "${TESTS[@]}"; do cat "$t.res"; done | sort > "$HERE/out/regress_verilator.txt"
cat "$HERE/out/regress_verilator.txt"
verilator_coverage --write coverage_merged.dat cov/*.dat > /dev/null 2>&1 && echo "[verilator] merged coverage: $OUT/coverage_merged.dat"
NPASS=$(grep -c " PASS " "$HERE/out/regress_verilator.txt")
echo "[verilator] $NPASS / ${#TESTS[@]} tests passed"
[ "$NPASS" -eq "${#TESTS[@]}" ]
