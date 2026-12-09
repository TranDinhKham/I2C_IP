#!/usr/bin/env bash
# =============================================================================
# run_syn_sky130.sh - Tong hop loi i2c_master len thu vien cell chuan ASIC
#                     SkyWater sky130_fd_sc_hd bang Yosys + ABC
#   ./06_asic/syn/run_syn_sky130.sh <thu_muc_ket_qua>
#
# 1. Netlist chinh: anh xa voi corner CHAM NHAT ss (-40 C, 1.40 V) - tong hop
#    theo truong hop xau nhat; driver/load theo SDC (abc.constr); muc tieu tre
#    ABC 6.75 ns (= ngan sach duong cong vao: 10 - 3 (I/O 30 %) - 0.25). Bo cell khong dung:
#    *lpflow* (cell nguon thap can mien nguon rieng), *probe* (cell do kiem).
#    insbuf + hilomap de netlist khong con lenh assign / hang so tran
#    (OpenSTA va mo phong netlist doc de dang).
# 2. Uoc luong tre to hop (ABC stime) bang cach anh xa lai doc lap voi TUNG
#    corner tt / ss / ff (cung muc tieu 6.75 ns). Day chi la uoc luong; STA that (setup/hold) o Ngay 6.
# 1b. repair.py: sua thoi gian / DRV theo STA 3 corner -> netlist cuoi.
# 3. Kiem netlist CUOI (sau repair): khong con cell generic cua Yosys, dung so FF = 76,
#    khong co latch, khong dung cell cam, check -assert sach.
# 4. 06_asic/syn/asic_report.py: dien tich, so cell, ro ri theo corner,
#    doi chieu muc tieu PPA trong 00_doc/spec.md -> syn_sky130.md
# Thu vien: ../tools/sky130hd (xem NGUON.txt), doi bang bien LIBDIR.
# =============================================================================
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
cd "$ROOT"
OUT="$(realpath -m "${1:?Can thu muc ket qua}")"
mkdir -p "$OUT"
REL="$(realpath --relative-to="$ROOT" "$OUT")"
LIBDIR="${LIBDIR:-../tools/sky130hd}"
declare -A LIB=(
  [tt]="$LIBDIR/sky130_fd_sc_hd__tt_025C_1v80.lib"
  [ss]="$LIBDIR/sky130_fd_sc_hd__ss_n40C_1v40.lib"
  [ff]="$LIBDIR/sky130_fd_sc_hd__ff_100C_1v95.lib"
)
DONT="-dont_use *lpflow* -dont_use *probe*"
rc=0
for c in tt ss ff; do [ -f "${LIB[$c]}" ] || { echo "THIEU thu vien ${LIB[$c]}"; exit 1; }; done

# ---- 1. Netlist chinh (anh xa theo ss) ----
yosys -p "
  read_verilog 01_rtl/i2c_master.v
  synth -top i2c_master -flatten
  dfflibmap -liberty ${LIB[ss]}
  abc -liberty ${LIB[ss]} -D 6750 -constr 06_asic/syn/abc.constr $DONT
  opt_clean
  hilomap -singleton -hicell sky130_fd_sc_hd__conb_1 HI -locell sky130_fd_sc_hd__conb_1 LO
  insbuf -buf sky130_fd_sc_hd__buf_1 A X
  opt_clean
  tee -o $REL/stat_syn_tt.rpt stat -liberty ${LIB[tt]}
  write_verilog -noattr -noexpr $REL/i2c_master_sky130_syn.v
" > "$OUT/syn_main.log" 2>&1 || { echo "FAIL tong hop chinh (xem syn_main.log)"; rc=1; }

# ---- 1b. Timing repair theo STA 3 corner (06_asic/sta/repair.py) ----
#   buffer net fanout cao (rst_n -> 76 chan reset), doi co cell, doi FF set->reset
#   -> netlist cuoi i2c_master_sky130.v (LEC / GLS / DFT / STA dung netlist nay)
python 06_asic/sta/repair.py "$OUT/i2c_master_sky130_syn.v" 06_asic/constraints/i2c_master.sdc   "$OUT/i2c_master_sky130.v" "$OUT/repair.md" $(bash 06_asic/corners.sh "$LIBDIR")   > "$OUT/repair.log" 2>&1 || { echo "FAIL timing repair (xem repair.md)"; rc=1; }
# tre + duong gang (stime -p cua ABC) cua netlist chinh
grep -E "ABC: .*Delay =|ABC: Path |ABC: Start-point" "$OUT/syn_main.log" > "$OUT/critical_path_ss.txt"

# ---- 2. Uoc luong tre theo tung corner ----
for c in tt ss ff; do
  yosys -p "
    read_verilog 01_rtl/i2c_master.v
    synth -top i2c_master -flatten
    dfflibmap -liberty ${LIB[$c]}
    abc -liberty ${LIB[$c]} -D 6750 -constr 06_asic/syn/abc.constr $DONT
  " > "$OUT/syn_corner_$c.log" 2>&1 || { echo "FAIL anh xa corner $c"; rc=1; }
  echo "$c $(grep -E 'ABC: .*Delay =' "$OUT/syn_corner_$c.log" | tail -1)" >> "$OUT/abc_delay_corners.txt"
done

# ---- 3. Kiem netlist doc lai ----
yosys -p "
  read_liberty -lib ${LIB[tt]}
  read_verilog $REL/i2c_master_sky130.v
  hierarchy -check -top i2c_master
  check -assert
  select -assert-none t:\$*
  select -assert-none t:*lpflow* t:*probe* t:sky130_fd_sc_hd__dl*
  tee -o $REL/ff_count.txt select -count t:sky130_fd_sc_hd__df*
  tee -o $REL/stat_tt.rpt stat -liberty ${LIB[tt]}
  tee -o $REL/stat_ss.rpt stat -liberty ${LIB[ss]}
  tee -o $REL/stat_ff.rpt stat -liberty ${LIB[ff]}
  write_json $REL/i2c_master_sky130.json
" > "$OUT/check_netlist.log" 2>&1 || { echo "FAIL kiem netlist (xem check_netlist.log)"; rc=1; }

# ---- 4. Bao cao ----
python 06_asic/syn/asic_report.py "$OUT" "${LIB[tt]}" "${LIB[ss]}" "${LIB[ff]}" || rc=1
exit $rc
