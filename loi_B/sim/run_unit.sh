#!/usr/bin/env bash
# Run every unit test of tb/unit with Icarus Verilog; logs in sim/out/unit/.
# Usage: sim/run_unit.sh            (from the i2c_master directory or anywhere)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
OUT="$HERE/out/unit"; mkdir -p "$OUT"; cd "$OUT"
R="$ROOT/rtl"; T="$ROOT/tb"
RTL="$R/i2c_pkg.sv $R/i2c_sync_filter.sv $R/i2c_bit_ctrl.sv $R/i2c_byte_ctrl.sv $R/i2c_regs_apb.sv $R/i2c_master_top.sv $R/i2c_master_pad_wrapper.sv"
declare -A FILES=(
  [tb_i2c_sync_filter]="$R/i2c_sync_filter.sv"
  [tb_i2c_bit_ctrl]="$R/i2c_pkg.sv $R/i2c_sync_filter.sv $R/i2c_bit_ctrl.sv"
  [tb_i2c_byte_ctrl]="$R/i2c_pkg.sv $R/i2c_sync_filter.sv $R/i2c_bit_ctrl.sv $R/i2c_byte_ctrl.sv"
  [tb_i2c_regs_apb]="$R/i2c_regs_apb.sv $T/apb_bfm.sv"
  [tb_i2c_master_top]="$RTL $T/apb_bfm.sv $T/i2c_slave_model.sv"
)
fail=0
for t in tb_i2c_sync_filter tb_i2c_bit_ctrl tb_i2c_byte_ctrl tb_i2c_regs_apb tb_i2c_master_top; do
  if iverilog -g2012 -Wall -o "$t.vvp" ${FILES[$t]} "$T/unit/$t.sv" > "$t.compile.log" 2>&1 && vvp -n "$t.vvp" > "$t.log" 2>&1; then :; fi
  if grep -q "TEST PASSED" "$t.log" 2>/dev/null; then res=PASS; else res=FAIL; fail=1; fi
  printf "%-22s %s  (%s)\n" "$t" "$res" "$(grep -m1 'checks' "$t.log" 2>/dev/null)"
done
exit $fail
