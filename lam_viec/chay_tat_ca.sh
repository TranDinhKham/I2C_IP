#!/usr/bin/env bash
# =============================================================================
# chay_tat_ca.sh - Chay TOAN BO kiem chung loi A mot mach, khong can trong
#
#   bash chay_tat_ca.sh [thu_muc_ket_qua]
#   (mac dinh: ket_qua/<ngay-gio>; chay tu Git Bash, thu muc lam_viec)
#
# Cac buoc (buoc loi KHONG dung cac buoc sau, tong ket o cuoi):
#   1. Kiem tra cong cu               -> cong_cu.txt
#   2. Lint Verilator + Yosys check   -> lint.log
#   3. Tuong duong RTL goc vs moi     -> equiv.log, equiv_mutant_control.log
#   4. Tong hop Yosys Artix-7 goc/moi -> yosys/
#   5. Tong hop ASIC sky130_fd_sc_hd + timing repair theo STA, doi chieu PPA -> asic_syn/
#   6. LEC RTL <-> netlist sky130 (+ doi chung am)        -> lec/
#   7. Regression song song tren RTL goc (01_rtl_goc) va RTL moi (01_rtl),
#      moi TB loi co mo hinh chuan + functional coverage -> regress_goc/, regress_moi/
#      + GLS netlist sky130 chay cung luc               -> gls/
#      + DFT: scan chain + ATPG + chay vector (Ngay 5)   -> dft/
#   8. STA truoc layout 3 corner (sta.py) tren netlist chuc nang + netlist scan -> sta/
#   9. Mutation: 8 loi cai vao, mo hinh chuan phai bat het -> mutants/
#  10. Functional coverage gop tu regression RTL moi       -> fcov.md
#  11. Code coverage Verilator (line/branch/expr/toggle)   -> code_cov/
#  12. Review tu dong, doi chieu voi log ban nop -> BAO_CAO_REVIEW.md
# Exit 0 khi moi buoc va moi muc review deu DAT.
# Bien moi truong: OSS (OSS CAD Suite), GCC_DIR (GCC portable, cho Verilator),
#                  JOBS (so tien trinh/RTL, mac dinh 4)
# =============================================================================
set -u
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
export OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
export JOBS="${JOBS:-4}"
OUT="$(realpath -m "${1:-ket_qua/$(date +%Y%m%d-%H%M%S)}")"
mkdir -p "$OUT"
REL="$(realpath --relative-to="$ROOT" "$OUT")"
REF="$ROOT/../23200086_NgoVietHoang-23200044_TranDinhKham/23200086_NgoVietHoang-23200044_TranDinhKham/02_verif/sim_result"
MAIN="$OUT/chay_tat_ca.log"
: > "$MAIN"
T0=$SECONDS
declare -a STEP_RES=()

say()  { echo "[$(date +%H:%M:%S)] $*" | tee -a "$MAIN"; }
step() {  # ten | lenh...
  local name="$1"; shift
  local _t0=$SECONDS
  say ">>> $name"
  if "$@" >> "$MAIN" 2>&1; then
    STEP_RES+=("DAT   $name ($((SECONDS - _t0))s)"); say "    DAT ($((SECONDS - _t0))s)"
  else
    STEP_RES+=("LOI   $name ($((SECONDS - _t0))s)"); say "    LOI ($((SECONDS - _t0))s) - xem $REL/chay_tat_ca.log"
  fi
}

# ---- 1. Cong cu -------------------------------------------------------------
tools() {
  local ok=0 x
  for x in yosys iverilog vvp verilator verilator_coverage python; do command -v $x > /dev/null || { echo "THIEU $x"; ok=1; }; done
  {
    echo "Yosys     : $(yosys -V)"
    echo "Icarus    : $(iverilog -V 2>&1 | head -1)"
    echo "Verilator : $(verilator --version)"
    echo "Python    : $(python --version 2>&1)"
    echo "GCC       : $("${GCC_DIR:-$ROOT/../tools/mingw64}/bin/g++" --version 2>&1 | head -1)"
  } > "$OUT/cong_cu.txt"
  cat "$OUT/cong_cu.txt"
  [ -d "$REF" ] || { echo "KHONG thay log ban nop: $REF"; ok=1; }
  [ -f "$ROOT/../tools/sky130hd/sky130_fd_sc_hd__ss_n40C_1v40.lib" ] || { echo "THIEU thu vien sky130hd (tools/sky130hd)"; ok=1; }
  [ -x "${GCC_DIR:-$ROOT/../tools/mingw64}/bin/g++" ] || { echo "THIEU GCC portable (tools/mingw64) cho code coverage"; ok=1; }
  return $ok
}

# ---- 4. Tong hop Yosys goc / moi -------------------------------------------
synth() {
  mkdir -p "$OUT/yosys"
  local rc=0 v d
  for v in goc moi; do
    local d=01_rtl; [ $v = goc ] && d=01_rtl_goc
    sed -e "s#01_rtl/#$d/#g" -e "s#04_synth/report/yosys/chay_lai_#$REL/yosys/${v}_#g" \
        04_synth/scripts/yosys_estimate.ys > "$OUT/yosys/estimate_$v.ys"
    yosys -q -s "$OUT/yosys/estimate_$v.ys" > "$OUT/yosys/estimate_$v.log" 2>&1 || rc=1
  done
  ls "$OUT/yosys"/*_stat.rpt
  return $rc
}

# ---- 5. Regression song song goc + moi --------------------------------------
regress() {
  RTL_DIR=01_rtl_goc bash 02_verif/scripts/run_regress.sh "$OUT/regress_goc" > "$OUT/regress_goc.out" 2>&1 & local pg=$!
  RTL_DIR=01_rtl     bash 02_verif/scripts/run_regress.sh "$OUT/regress_moi" > "$OUT/regress_moi.out" 2>&1 & local pm=$!
  # GLS netlist sky130 chay song song (nang nhat, ~25-30 phut)
  bash 06_asic/gls/run_gls.sh "$OUT/asic_syn/i2c_master_sky130.v" "$OUT/gls" > "$OUT/gls.out" 2>&1 & local pl=$!
  # DFT: chen scan + ATPG + chay vector tren netlist scan (~5 phut)
  bash 06_asic/dft/run_dft.sh "$OUT/asic_syn/i2c_master_sky130.v" "$OUT/dft" > "$OUT/dft.out" 2>&1 & local pd=$!
  local rc=0
  wait $pg || rc=1
  wait $pm || rc=1
  wait $pl || rc=1
  wait $pd || rc=1
  echo "--- RTL goc";  cat "$OUT/regress_goc/tom_tat.txt"
  echo "--- RTL moi";  cat "$OUT/regress_moi/tom_tat.txt"
  echo "--- GLS";      cat "$OUT/gls.out"
  echo "--- DFT";      cat "$OUT/dft.out"
  return $rc
}

say "Ket qua ghi vao: $REL  (JOBS=$JOBS moi RTL)"
step "1. Kiem tra cong cu"                 tools
step "2. Lint (Verilator -Wall + Yosys)"   bash 02_verif/lint/run_lint.sh "$OUT/lint.log"
step "3. Tuong duong RTL goc vs moi"       bash 02_verif/lint/equiv_rtl_goc_vs_moi.sh "$OUT"
step "4. Tong hop Yosys Artix-7"           synth
step "5. Tong hop ASIC sky130 + PPA"      bash 06_asic/syn/run_syn_sky130.sh "$OUT/asic_syn"
step "6. LEC RTL <-> netlist sky130"     bash 06_asic/lec/run_lec.sh "$OUT/asic_syn/i2c_master_sky130.v" "$OUT/lec"
step "7. Regression + GLS + DFT"        regress
step "8. STA 3 corner (chuc nang + scan)"  bash 06_asic/sta/run_sta.sh "$OUT/asic_syn/i2c_master_sky130.v" "$OUT/dft/scan/i2c_master_scan.v" "$OUT/sta"
step "9. Mutation (mo hinh chuan bat loi)" python 02_verif/mutants/run_mutants.py "$OUT/mutants" "$((JOBS * 2))"
step "10. Functional coverage"              python 02_verif/scripts/cov_merge.py "$OUT/fcov.md" \
    "$OUT"/regress_moi/ip_seed*.log "$OUT"/regress_moi/probe_*.log "$OUT"/regress_moi/cov_extra.log
step "11. Code coverage (Verilator)"        bash 02_verif/coverage/run_code_cov.sh "$OUT/code_cov"
step "12. Review tu dong"                   python 02_verif/scripts/review.py "$OUT" "$REF"

{
  echo
  echo "================ TONG KET ($((SECONDS - T0))s) ================"
  printf '%s\n' "${STEP_RES[@]}"
  grep -E "^REVIEW" "$MAIN" | tail -1
  echo "Bao cao review: $REL/BAO_CAO_REVIEW.md"
} | tee -a "$MAIN" | tee "$OUT/TONG_KET.txt"

if printf '%s\n' "${STEP_RES[@]}" | grep -q "^LOI"; then
  echo "KET QUA CUOI: CO BUOC LOI" | tee -a "$MAIN" "$OUT/TONG_KET.txt"; exit 1
fi
echo "KET QUA CUOI: TAT CA DAT" | tee -a "$MAIN" "$OUT/TONG_KET.txt"
exit 0
