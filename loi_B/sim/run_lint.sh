#!/usr/bin/env bash
# ============================================================================
# Lint every RTL file with Verilator -Wall (tops: i2c_master_top and
# i2c_master_pad_wrapper). Log: sim/out/lint.log. Exit code != 0 on warnings.
# ============================================================================
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
mkdir -p "$HERE/out"
R="$ROOT/rtl"
SRC="$R/i2c_pkg.sv $R/i2c_sync_filter.sv $R/i2c_bit_ctrl.sv $R/i2c_byte_ctrl.sv $R/i2c_regs_apb.sv $R/i2c_master_top.sv $R/i2c_master_pad_wrapper.sv"
LOG="$HERE/out/lint.log"
verilator --version > "$LOG"
rc=0
for top in i2c_master_top i2c_master_pad_wrapper; do
  echo "== verilator --lint-only -Wall --top-module $top" >> "$LOG"
  verilator --lint-only -Wall --top-module "$top" $SRC >> "$LOG" 2>&1 || rc=1
done
# also every leaf module on its own
for m in i2c_sync_filter i2c_bit_ctrl i2c_byte_ctrl i2c_regs_apb; do
  echo "== verilator --lint-only -Wall --top-module $m" >> "$LOG"
  verilator --lint-only -Wall --top-module "$m" $SRC >> "$LOG" 2>&1 || rc=1
done
NW=$(grep -c "%Warning\|%Error" "$LOG")
echo "lint: $NW warnings/errors (log: $LOG)"
grep "%Warning\|%Error" "$LOG" | head -20
exit $rc
