#!/usr/bin/env bash
# =============================================================================
# run_lec.sh - Kiem tra tuong duong logic (LEC) RTL <-> netlist sky130
#   ./06_asic/lec/run_lec.sh <netlist.v> <thu_muc_ket_qua>
#
# gold = 01_rtl/i2c_master.v (prep, flatten)
# gate = netlist cong sky130_fd_sc_hd; logic cua tung cell lay tu thuoc tinh
#        'function' va nhom 'ff' cua file liberty (read_liberty khong -lib),
#        tuc la dung dinh nghia cell cua thu vien, khong viet tay.
# Reset bat dong bo -> async2sync o ca hai phia (cung cach doi xu).
# equiv_make ghep trang thai theo TEN thanh ghi (netlist giu ten: run_syn_sky130.sh
# khong dung opt_clean -purge), equiv_simple + equiv_induct chung minh tung diem.
# Doi chung am: cai loi vao 1 cell cua netlist (doi a21oi dau tien thanh a21o)
#        -> LEC PHAI bao khong tuong duong.
# Ket qua: <thu_muc>/lec.log, lec_mutant.log, lec.md (LEC_PASSED / LEC_FAILED)
# =============================================================================
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
cd "$ROOT"
NET="$(realpath -m "${1:?Can netlist}")"
OUT="$(realpath -m "${2:?Can thu muc ket qua}")"
mkdir -p "$OUT"
LIB="$(cygpath -m "$(realpath -m "${LIBDIR:-../tools/sky130hd}")/sky130_fd_sc_hd__tt_025C_1v80.lib")"

lec() {  # netlist | log
  yosys -p "
    read_verilog 01_rtl/i2c_master.v
    prep -top i2c_master -flatten
    async2sync
    rename i2c_master gold
    design -stash gold
    read_liberty -ignore_miss_func $LIB
    read_verilog $(cygpath -m "$1")
    hierarchy -top i2c_master
    flatten
    proc; opt_clean
    async2sync
    rename i2c_master gate
    design -stash gate
    design -copy-from gold -as gold gold
    design -copy-from gate -as gate gate
    equiv_make gold gate equiv
    hierarchy -top equiv
    equiv_simple -seq 5
    equiv_induct -seq 5
    equiv_status -assert
  " > "$2" 2>&1
}

rc=0
lec "$NET" "$OUT/lec.log"
if grep -q "Equivalence successfully proven" "$OUT/lec.log"; then
  res="$(grep 'Of those cells' "$OUT/lec.log" | tail -1 | sed 's/^ *//')"
  echo "PASS  LEC RTL <-> netlist: $res"
else
  res="KHONG chung minh duoc ($(grep -E 'unproven|ERROR' "$OUT/lec.log" | tail -1))"
  echo "FAIL  LEC RTL <-> netlist: $res"; rc=1
fi

# ---- doi chung am ----
MUT="$OUT/netlist_mutant.v"
python - "$NET" "$MUT" <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"sky130_fd_sc_hd__a21oi_1 ", s)
if not m:
    sys.exit("khong tim thay a21oi_1 de cai loi")
# a21oi = !((A1&A2)|B1) -> a21o = (A1&A2)|B1 (dao dau ra), cung chan A1 A2 B1, dau ra Y -> X
seg_end = s.index(");", m.start())
cell = s[m.start():seg_end].replace("sky130_fd_sc_hd__a21oi_1 ", "sky130_fd_sc_hd__a21o_1 ", 1).replace(".Y(", ".X(")
open(sys.argv[2], "w", encoding="utf-8").write(s[:m.start()] + cell + s[seg_end:])
PY
lec "$MUT" "$OUT/lec_mutant.log"
if grep -q "Equivalence successfully proven" "$OUT/lec_mutant.log"; then
  mres="FAIL - netlist cai loi van 'tuong duong' -> LEC khong dang tin"; rc=1
else
  mres="PASS - netlist cai loi bi bao khong tuong duong ($(grep -oE '[0-9]+ are unproven' "$OUT/lec_mutant.log" | tail -1))"
fi
echo "$mres"

{
  echo "# LEC RTL <-> netlist sky130"
  echo
  echo "Netlist: \`$(realpath --relative-to="$ROOT" "$NET")\`"
  echo
  echo "| Kiem tra | Ket qua |"
  echo "|---|---|"
  echo "| RTL (01_rtl/i2c_master.v) <-> netlist | $res |"
  echo "| Doi chung am (a21oi_1 -> a21o_1 trong netlist) | $mres |"
  echo
  [ $rc -eq 0 ] && echo "LEC_PASSED" || echo "LEC_FAILED"
} > "$OUT/lec.md"
tail -1 "$OUT/lec.md"
exit $rc
