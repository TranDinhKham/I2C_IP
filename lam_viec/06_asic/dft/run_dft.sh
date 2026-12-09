#!/usr/bin/env bash
# =============================================================================
# run_dft.sh - DFT cho loi i2c_master: chen scan + ATPG + kiem chung
#   ./06_asic/dft/run_dft.sh <netlist_sky130.v> <thu_muc_ket_qua>
#
# 1. scan_insert.py  : 76 FF -> scan FF sky130 (sdfrtp/sdfstp), 1 chain,
#                      cong scan_en/scan_in/scan_out/test_mode, reset khoa khi test.
# 1b. repair.py tren netlist scan (flow chuan: toi uu thoi gian SAU khi chen DFT)
#     + scan_to_func.py sinh ban che do chuc nang tu netlist scan CUOI cho LEC.
# 2. Kiem netlist scan bang Yosys (check -assert) + dien tich theo liberty tt.
# 3. LEC: netlist scan o che do chuc nang (scan tat) <-> RTL (06_asic/lec/run_lec.sh).
# 4. atpg.py         : stuck-at full-scan (ngau nhien + PODEM), fault/test coverage.
# 5. gen_tb_scan.py + Icarus voi mo hinh cell sky130: chain test + chay MOI vector
#    ATPG qua shift/capture/shift tren netlist scan -> ket qua phai khop du doan.
# 6. Doi chung am: cai loi vao netlist scan (a21oi_1 -> a21o_1) -> vector ATPG
#    PHAI phat hien (TB bao loi).
# Ket qua: <thu_muc>/dft.md (DFT_PASSED / DFT_FAILED)
# =============================================================================
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
cd "$ROOT"
NET="$(realpath -m "${1:?Can netlist}")"
OUT="$(realpath -m "${2:?Can thu muc ket qua}")"
LIBDIR="$(realpath -m "${LIBDIR:-../tools/sky130hd}")"
LIB="$LIBDIR/sky130_fd_sc_hd__tt_025C_1v80.lib"
mkdir -p "$OUT"
rc=0
declare -a R=()
add() { R+=("| $1 | $2 |"); }

# ---- 1. chen scan ----
if ins=$(python 06_asic/dft/scan_insert.py "$NET" "$OUT/scan" 2>&1); then add "Chen scan" "$ins"
else add "Chen scan" "**LOI** $ins"; rc=1; fi
# ---- 1b. timing repair TREN NETLIST SCAN (scan FF cham hon: mux o dau vao, scan_en
#          fanout 76) -> netlist scan cuoi = netlist signoff ----
mv "$OUT/scan/i2c_master_scan.v" "$OUT/scan/i2c_master_scan_raw.v"
if python 06_asic/sta/repair.py "$OUT/scan/i2c_master_scan_raw.v" 06_asic/constraints/i2c_master.sdc      "$OUT/scan/i2c_master_scan.v" "$OUT/scan/repair.md"      $(bash 06_asic/corners.sh "$LIBDIR") > "$OUT/scan/repair.log" 2>&1; then
  add "Timing repair netlist scan" "dat - $(grep -E '^\| Sau [0-9]' "$OUT/scan/repair.md" | sed 's/|/ /g' | xargs)"
else add "Timing repair netlist scan" "**LOI** (scan/repair.md)"; rc=1; fi
python 06_asic/dft/scan_to_func.py "$OUT/scan/i2c_master_scan.v" "$OUT/scan/i2c_master_scan_func.v" > /dev/null || rc=1
SCAN="$OUT/scan/i2c_master_scan.v"

# ---- 2. kiem netlist scan ----
LIBM="$(cygpath -m "$LIB")"
yosys -p "read_liberty -lib $LIBM; read_verilog $(cygpath -m "$SCAN"); hierarchy -check -top i2c_master_scan; check -assert; tee -o $(cygpath -m "$OUT/scan/stat.rpt") stat -liberty $LIBM" > "$OUT/scan/check.log" 2>&1 \
  && area=$(grep -oE "Chip area for module '.i2c_master_scan': [0-9.]+" "$OUT/scan/stat.rpt" | awk '{print $NF}') \
  && add "Netlist scan sach (check -assert)" "dat - dien tich $(printf '%.1f' "$area") um2" \
  || { add "Netlist scan sach" "**LOI** (scan/check.log)"; rc=1; }
AMAX=$(python -c "import json;print(json.load(open('00_doc/ppa_targets.json'))['asic_sky130hd']['area_um2_max'])")
python -c "import sys; sys.exit(0 if float('${area:-1e9}') <= $AMAX else 1)" \
  && add "Dien tich co scan <= muc tieu $AMAX um2" "dat" || { add "Dien tich co scan <= $AMAX um2" "**LOI**"; rc=1; }

# ---- 3. LEC che do chuc nang ----
if lec=$(bash 06_asic/lec/run_lec.sh "$OUT/scan/i2c_master_scan_func.v" "$OUT/lec_func" 2>&1) && echo "$lec" | grep -q LEC_PASSED; then
  add "LEC RTL <-> netlist scan (scan tat)" "dat - $(echo "$lec" | head -1 | sed 's/^PASS  LEC RTL <-> netlist: //')"
else add "LEC RTL <-> netlist scan" "**LOI** (lec_func/)"; rc=1; fi

# ---- 4. ATPG ----
python 06_asic/dft/atpg.py "$NET" "$LIB" "$OUT/scan/scan_chain.txt" "$OUT/atpg" > "$OUT/atpg.log" 2>&1 || rc=1
add "ATPG" "$(tail -2 "$OUT/atpg.log" | head -1)"

# ---- 5. chay vector tren netlist scan ----
sim_scan() {  # netlist | log
  ( cd "$OUT/atpg" && iverilog -g2012 -DFUNCTIONAL -s tb_scan_atpg -o scan.vvp "$1" \
      "$LIBDIR/primitives.v" "$LIBDIR/sky130_fd_sc_hd.v" tb_scan_atpg.sv > "$2.compile" 2>&1 && vvp -n scan.vvp > "$2" 2>&1 )
}
python 06_asic/dft/gen_tb_scan.py "$SCAN" "$OUT/atpg" > /dev/null || rc=1
sim_scan "$SCAN" "$OUT/atpg/scan_atpg.log"
if grep -q "SCAN_ATPG_PASSED" "$OUT/atpg/scan_atpg.log"; then
  add "Chain test + vector ATPG tren netlist scan (mo hinh cell sky130)" "dat - $(grep -h CHAIN_TEST "$OUT/atpg/scan_atpg.log"); $(grep -h 'SCAN_ATPG patterns' "$OUT/atpg/scan_atpg.log")"
else add "Vector ATPG tren netlist scan" "**LOI** (atpg/scan_atpg.log)"; rc=1; fi

# ---- 6. doi chung am ----
python - "$SCAN" "$OUT/atpg/scan_mutant.v" <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"sky130_fd_sc_hd__a21oi_1 ", s)
e = s.index(");", m.start())
cell = s[m.start():e].replace("sky130_fd_sc_hd__a21oi_1 ", "sky130_fd_sc_hd__a21o_1 ", 1).replace(".Y(", ".X(")
open(sys.argv[2], "w", encoding="utf-8").write(s[:m.start()] + cell + s[e:])
PY
sim_scan "$OUT/atpg/scan_mutant.v" "$OUT/atpg/scan_mutant.log"
if grep -q "SCAN_ATPG_FAILED" "$OUT/atpg/scan_mutant.log"; then
  add "Doi chung am: netlist scan cai loi (a21oi_1 -> a21o_1)" "dat - vector ATPG phat hien ($(grep -oE 'errors=[0-9]+' "$OUT/atpg/scan_mutant.log" | tail -1))"
else add "Doi chung am" "**LOI** - vector ATPG KHONG phat hien loi cai vao"; rc=1; fi

{
  echo "# DFT - scan chain + ATPG (i2c_master, sky130_fd_sc_hd)"
  echo
  echo "| Buoc | Ket qua |"
  echo "|---|---|"
  printf '%s\n' "${R[@]}"
  echo
  sed -n '/^| Muc/,/^$/p' "$OUT/atpg/atpg.md"
  [ $rc -eq 0 ] && echo "DFT_PASSED" || echo "DFT_FAILED"
} > "$OUT/dft.md"
printf '%s\n' "${R[@]}"
tail -1 "$OUT/dft.md"
exit $rc
