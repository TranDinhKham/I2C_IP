#!/usr/bin/env bash
# ============================================================================
# Regression of the RTL-review reproduction testbenches (tb/unit/review/).
# Each one sweeps the timing of a corner case that exposed a real RTL bug
# (see doc/04_bug_log.md B08..B11) and must now report zero violations.
#   sim/run_review_regress.sh        logs: sim/out/review/
# ============================================================================
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
OUT="$HERE/out/review"; mkdir -p "$OUT"; cd "$OUT"
R="$ROOT/rtl"; T="$ROOT/tb"; V="$T/unit/review"
RTL="$R/i2c_pkg.sv $R/i2c_sync_filter.sv $R/i2c_bit_ctrl.sv $R/i2c_byte_ctrl.sv $R/i2c_regs_apb.sv $R/i2c_master_top.sv $R/i2c_master_pad_wrapper.sv"
fail=0

report() {   # name, bug, result, detail
  printf "%-20s %-4s %s  %s\n" "$1" "$2" "$3" "$4"
  [ "$3" = PASS ] || fail=1
}

build() { iverilog -g2012 -o "$1.vvp" $RTL "$T/apb_bfm.sv" "$T/i2c_slave_model.sv" "$V/$1.sv" > "$1.compile.log" 2>&1; }

# B08: orphan bit command after AL (two scenarios + pin-level sweep)
build tb_race_orphan && vvp -n tb_race_orphan.vvp > tb_race_orphan.log 2>&1
grep -q "offsets with orphan/P2 violation: 0" tb_race_orphan.log && r=PASS || r=FAIL
report tb_race_orphan B08 $r "$(grep 'offsets with' tb_race_orphan.log)"

build tb_race_go && vvp -n tb_race_go.vvp > tb_race_go.log 2>&1
grep -q "offsets with orphan bit_ctrl activity: 0" tb_race_go.log && r=PASS || r=FAIL
report tb_race_go B08 $r "$(grep 'offsets with' tb_race_go.log)"

build tb_orphan; : > tb_orphan.log; bad=0
for o in 0 1 2 3 4 5 6 7 8 9 10 11; do
  vvp -n tb_orphan.vvp +OFFS=$o | grep RESULT >> tb_orphan.log
done
bad=$(grep -vc "orphan_cycles=0 P1_viol=0 P2_viol=0" tb_orphan.log)
[ "$bad" -eq 0 ] && [ "$(grep -c RESULT tb_orphan.log)" -eq 12 ] && r=PASS || r=FAIL
report tb_orphan B08 $r "12 offsets, $bad with orphan/P1/P2 violations"

# B09: completion/AL committed after the EN-clear edge
for tb in tb_en_inflight tb_en_inflight_al; do
  build $tb && vvp -n $tb.vvp > $tb.log 2>&1
  grep -q "violating offsets: 0" $tb.log && r=PASS || r=FAIL
  report $tb B09 $r "$(grep 'violating offsets' $tb.log)"
done

# B10: foreign START in the cycle bit_ctrl accepts a START (PRER=9 and PRER=49)
for tb in tb_missed_start tb_missed_start_fm; do
  build $tb && vvp -n $tb.vvp > $tb.log 2>&1
  n=$(grep -c "^k=" $tb.log)
  ok=$(grep "^k=" $tb.log | grep -c "pulls SDA @-1 .*A: AL=1 TIP=0 IF=1 owner=0")
  [ "$n" -gt 0 ] && [ "$n" -eq "$ok" ] && r=PASS || r=FAIL
  report $tb B10 $r "$ok/$n offsets: AL at once, no SDA pull"
done

# B11: own START still in the filter re-sets BUSY after EN 1->0
build tb_busy_enfall && vvp -n tb_busy_enfall.vvp > tb_busy_enfall.log 2>&1
n=$(grep -c "EN-clear offset" tb_busy_enfall.log)
ok=$(grep "EN-clear offset" tb_busy_enfall.log | grep -c "EN-clear = 0 | STATUS just after re-issued STA|WR|STO = 02")
[ "$n" -gt 0 ] && [ "$n" -eq "$ok" ] && r=PASS || r=FAIL
report tb_busy_enfall B11 $r "$ok/$n offsets: BUSY=0, re-issued command accepted"

exit $fail
