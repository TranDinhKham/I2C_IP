#!/usr/bin/env bash
# =============================================================================
# run_sta.sh - STA truoc layout 3 corner cho netlist cuoi va netlist scan
#   ./06_asic/sta/run_sta.sh <netlist_chuc_nang.v> <netlist_scan.v> <thu_muc_ket_qua>
#
# sta.py (tu viet, khong co OpenSTA tren Windows): NLDM liberty, tai that, setup /
# hold / recovery / removal, cong ra, DRV, uoc luong cong suat; SDC
# 06_asic/constraints/i2c_master.sdc. Corner: tt_025C_1v80, ss_n40C_1v40 (dung
# nhu corner cham trong bo test cua OpenROAD), ff_100C_1v95.
#   func/ : netlist sau tong hop + repair (che do chuc nang)
#   scan/ : netlist co scan chain (Ngay 5) - netlist signoff that; co them duong
#           shift Q -> SCD (de vi pham hold o ff) va cong scan_*.
# Kiem tra them: cong suat dong (tt, netlist scan) <= muc tieu trong ppa_targets.json.
#   Hoat dong chuyen mach do bang GLS: netlist scan o che do chuc nang
#   (<netlist_scan>_func.v cua run_dft.sh) + act_probe.sv (gen_act_probe.py) dem so
#   lan doi cua tung net qua luot TB seed 42 +CORE_ONLY (~7 trieu chu ky) -> act/act.txt
#   -> sta.py (STA_ACT). Van bao cao truong hop xau alpha 0.1 moi net.
# Ket qua: <thu_muc>/sta.md (STA_PASSED / STA_FAILED)
# =============================================================================
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
NET="$(realpath -m "${1:?Can netlist chuc nang}")"
SCAN="$(realpath -m "${2:?Can netlist scan}")"
OUT="$(realpath -m "${3:?Can thu muc ket qua}")"
LIBDIR="$(realpath -m "${LIBDIR:-../tools/sky130hd}")"
SDC=06_asic/constraints/i2c_master.sdc
C="$(bash 06_asic/corners.sh "$LIBDIR")"      # liberty@chu_ky theo ppa_targets.json
SCANF="${SCAN%.v}_func.v"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
mkdir -p "$OUT/act"
rc=0
act() {   # GLS dem hoat dong tung net tren netlist scan (che do chuc nang)
  local A="$OUT/act" TB=02_verif/tb
  [ -f "$SCANF" ] || { echo "khong co $SCANF" > "$A/sim.log"; return 1; }
  python 06_asic/sta/gen_act_probe.py "$SCANF" "$A/act_probe.sv" > "$A/gen.log" 2>&1 || return 1
  PATH="$OSS/bin:$OSS/lib:$PATH" iverilog -g2012 -DGLS -DFUNCTIONAL -s tb_i2c_master -s act_probe -o "$A/act.vvp"      "$SCANF" "$LIBDIR/primitives.v" "$LIBDIR/sky130_fd_sc_hd.v"      $TB/i2c_slave_model.sv $TB/i2c_ref_model.sv $TB/tb_i2c_master.sv "$A/act_probe.sv" > "$A/compile.log" 2>&1 || return 1
  ( cd "$A" && PATH="$OSS/bin:$OSS/lib:$PATH" vvp -n act.vvp +SEED=42 +CORE_ONLY +VCD=act_tb.vcd +ACT=act.txt ) > "$A/sim.log" 2>&1
  rm -f "$A/act_tb.vcd" "$A/act.vvp"
  grep -q "ALL TESTS PASSED" "$A/sim.log" && grep -q "REF_MODEL_PASSED" "$A/sim.log" && [ -s "$A/act.txt" ]
}
act & APID=$!
python 06_asic/sta/sta.py "$NET" "$SDC" "$OUT/func" $C > "$OUT/func.log" 2>&1 || rc=1
aok=1; wait $APID || aok=0
[ $aok = 1 ] || rc=1
if [ $aok = 1 ]; then
  STA_ACT="$(cygpath -m "$OUT/act/act.txt")" python 06_asic/sta/sta.py "$SCAN" "$SDC" "$OUT/scan" $C > "$OUT/scan.log" 2>&1 || rc=1
else
  python 06_asic/sta/sta.py "$SCAN" "$SDC" "$OUT/scan" $C > "$OUT/scan.log" 2>&1 || rc=1
fi
PMAX=$(python -c "import json;print(json.load(open('00_doc/ppa_targets.json'))['asic_sky130hd']['dynamic_tt_mw_max'])")
J="$(cygpath -m "$OUT/scan/sta.json")"
PTT=$(python -c "import json;d=json.load(open(r'$J'));p=d['tt']['power_w'];print(round((p['internal_w']+p['switch_w'])*1e3,4))")
PW01=$(python -c "import json;d=json.load(open(r'$J'));p=d['tt']['power_w']['alpha01'];print(round((p['internal_w']+p['switch_w'])*1e3,4))")
NMISS=$(python -c "import json;d=json.load(open(r'$J'));print(d['tt']['power_w']['act_missing_nets'])")
CYC=$(head -1 "$OUT/act/act.txt" 2>/dev/null | cut -d' ' -f2)
pok=$(python -c "print(1 if $PTT <= $PMAX else 0)")
[ "$pok" = 1 ] || rc=1
{
  echo "# STA truoc layout - 3 corner (sta.py)"
  echo
  echo "## Netlist chuc nang (sau tong hop + repair)"
  sed -n '/^| Corner/,/^$/p' "$OUT/func/sta.md"
  echo "## Netlist scan (signoff)"
  sed -n '/^| Corner/,/^$/p' "$OUT/scan/sta.md"
  if [ $aok = 1 ]; then
    echo "Hoat dong chuyen mach: GLS netlist scan (che do chuc nang), seed 42 +CORE_ONLY, ${CYC} chu ky, TB dat (act/sim.log); $NMISS net khong co so lieu -> alpha 0.1"
  else
    echo "Hoat dong chuyen mach: **LOI** luot GLS dem hoat dong (act/) -> dung alpha 0.1"
  fi
  echo
  echo "Cong suat dong (tt, netlist scan, theo hoat dong mo phong): $PTT mW, muc tieu <= $PMAX mW -> $([ "$pok" = 1 ] && echo DAT || echo KHONG DAT)"
  echo "Truong hop xau, alpha 0.1 moi net (chi tham khao): $PW01 mW"
  echo
  echo "Ham ly: clock ly tuong (truoc CTS), khong tai day (truoc layout); STA tu viet, chua doi chieu OpenSTA."
  echo "Chi tiet duong: func/sta_<corner>.rpt, scan/sta_<corner>.rpt"
  echo
  [ $rc -eq 0 ] && echo "STA_PASSED" || echo "STA_FAILED"
} > "$OUT/sta.md"
cat "$OUT/func.log" "$OUT/scan.log" | grep -E "^\[|STA_"
tail -1 "$OUT/sta.md"
exit $rc
