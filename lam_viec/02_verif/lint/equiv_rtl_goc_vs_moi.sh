#!/usr/bin/env bash
# =============================================================================
# equiv_rtl_goc_vs_moi.sh - Chung minh RTL sau khi sua lint TUONG DUONG RTL goc
#   (01_rtl_goc/i2c_master.v = ban da nop, SHA f7b87e1f...)
#   (01_rtl/i2c_master.v     = ban sua lint)
# Dung Yosys: equiv_make -> equiv_simple -> equiv_induct -> equiv_status -assert
# cho 3 cau hinh tham so QDIV = 250 / 2 / 1.
# Doi chung am: cai loi ack_err <= ~sda_in vao ban sao -> phep kiem PHAI bao loi.
#   ./02_verif/lint/equiv_rtl_goc_vs_moi.sh [thu_muc_log]  (mac dinh 02_verif/lint)
# Log: equiv.log, equiv_mutant_control.log
# =============================================================================
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
D="$(realpath -m "${1:-$ROOT/02_verif/lint}")"; mkdir -p "$D"
cd "$ROOT"
LOG="$D/equiv.log"
: > "$LOG"
rc=0
for p in "100000000 100000" "800000 100000" "400000 100000"; do
  set -- $p
  echo "== SYS_CLK_HZ=$1 I2C_HZ=$2" >> "$LOG"
  if out=$(yosys -p "
    read_verilog 01_rtl_goc/i2c_master.v; chparam -set SYS_CLK_HZ $1 -set I2C_HZ $2 i2c_master
    prep -top i2c_master -flatten; async2sync; rename i2c_master gold; design -stash gold
    read_verilog 01_rtl/i2c_master.v;     chparam -set SYS_CLK_HZ $1 -set I2C_HZ $2 i2c_master
    prep -top i2c_master -flatten; async2sync; rename i2c_master gate; design -stash gate
    design -copy-from gold -as gold gold; design -copy-from gate -as gate gate
    equiv_make gold gate equiv; hierarchy -top equiv
    equiv_simple -seq 5; equiv_induct -seq 5; equiv_status -assert" 2>&1); then
    echo "$out" >> "$LOG"
    echo "PASS  SYS_CLK_HZ=$1 I2C_HZ=$2: $(echo "$out" | grep 'Of those cells' | tail -1 | sed 's/^ *//')" | tee -a "$LOG"
  else
    echo "$out" >> "$LOG"
    echo "FAIL  SYS_CLK_HZ=$1 I2C_HZ=$2" | tee -a "$LOG"; rc=1
  fi
done

# ---- Doi chung am ----
MUT="$D/i2c_master_mut_ack.v"
sed 's/ack_err  <= sda_in;          \/\/ 0 = ACK, 1 = NACK/ack_err  <= ~sda_in;/' 01_rtl/i2c_master.v > "$MUT"
if cmp -s 01_rtl/i2c_master.v "$MUT"; then
  echo "FAIL  doi chung am: khong cai duoc loi (mau sed khong khop)" | tee -a "$LOG"; rc=1
else
  yosys -p "
    read_verilog 01_rtl_goc/i2c_master.v; prep -top i2c_master -flatten; async2sync; rename i2c_master gold; design -stash gold
    read_verilog $(cygpath -m "$MUT"); prep -top i2c_master -flatten; async2sync; rename i2c_master gate; design -stash gate
    design -copy-from gold -as gold gold; design -copy-from gate -as gate gate
    equiv_make gold gate equiv; hierarchy -top equiv; equiv_simple -seq 5; equiv_induct -seq 5; equiv_status -assert" > "$D/equiv_mutant_control.log" 2>&1
  if grep -q -E "[1-9][0-9]* are unproven" "$D/equiv_mutant_control.log"; then
    echo "PASS  doi chung am: ban cai loi bi bat ($(grep -m1 'Of those' "$D/equiv_mutant_control.log" | sed 's/^ *//'))" | tee -a "$LOG"
  else
    echo "FAIL  doi chung am: ban cai loi KHONG bi bat" | tee -a "$LOG"; rc=1
  fi
fi
[ $rc -eq 0 ] && echo "EQUIV PASSED: RTL moi tuong duong RTL goc" | tee -a "$LOG" || echo "EQUIV FAILED" | tee -a "$LOG"
exit $rc
