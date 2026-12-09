#!/usr/bin/env bash
# =============================================================================
# run_regress.sh - Regression day du loi A, chay SONG SONG
#   RTL_DIR=01_rtl JOBS=4 ./02_verif/scripts/run_regress.sh <thu_muc_log>
# Gom: 3 seed tb_i2c_master (+ mo hinh chuan, functional coverage),
#      3 probe (param/stretch/reset), TB bo sung coverage, 2 board (Icarus),
#      monitor thoi gian (1 doi chung tot + 5 doi chung am), formal k-induction.
# Moi muc ghi 1 dong vao <thu_muc_log>/ket_qua/<ten>.txt:  PASS|FAIL <ten> : ...
# Tong hop o <thu_muc_log>/tom_tat.txt. Exit != 0 neu co muc FAIL.
# Mot muc loi KHONG dung cac muc khac.
# =============================================================================
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
OUT="${1:?Can thu muc log}"
RTL_DIR="${RTL_DIR:-01_rtl}"
JOBS="${JOBS:-4}"
cd "$ROOT"
mkdir -p "$OUT/build" "$OUT/ket_qua"
OUT="$(cd "$OUT" && pwd)"
RTL="$RTL_DIR/i2c_master.v $RTL_DIR/i2c_master_sva.sv"
TB=02_verif/tb
# Mo hinh chuan + functional coverage (Ngay 2) bien dich kem moi TB loi
VERIF="$TB/i2c_slave_model.sv $TB/i2c_ref_model.sv $TB/i2c_func_cov.sv"

# ten | top | nguon | plusargs | dau hieu dat (phai co) | 1=mong doi that bai (doi chung am)
sim_job() {
  local name="$1" top="$2" src="$3" args="$4" pass="$5" neg="${6:-0}" res="$OUT/ket_qua/$1.txt"
  local log="$OUT/$name.log" defs="-DI2C_ASSERT"
  [ "$neg" = 1 ] && defs=""
  if ! iverilog -g2012 -Wall $defs -s "$top" -o "$OUT/build/$name.vvp" $src > "$OUT/build/$name.compile.log" 2>&1; then
    echo "FAIL $name : loi bien dich (build/$name.compile.log)" > "$res"; return
  fi
  local t0=$SECONDS
  ( cd "$OUT/build" && vvp -n "$name.vvp" $args ) > "$log" 2>&1
  local dt=$((SECONDS - t0))
  if [ "$neg" = 1 ]; then
    if grep -q "$pass" "$log"; then echo "PASS $name : monitor bat duoc loi cai vao (${dt}s)" > "$res"
    else echo "FAIL $name : monitor KHONG bat duoc loi cai vao" > "$res"; fi
  elif grep -q "$pass" "$log" && ! grep -q -E "\[FAIL\]|TESTS FAILED|TEST FAILED|FATAL" "$log"; then
    echo "PASS $name : $(grep -m1 "$pass" "$log") (${dt}s)" > "$res"
  else
    echo "FAIL $name : khong thay '$pass' hoac co [FAIL] (xem $name.log)" > "$res"
  fi
}

formal_job() {
  local res="$OUT/ket_qua/formal.txt"
  sed "s#01_rtl/#$RTL_DIR/#g" 03_formal/i2c_formal.ys > "$OUT/build/i2c_formal.ys"
  yosys -s "$OUT/build/i2c_formal.ys" > "$OUT/formal.log" 2>&1
  if grep -q "Induction step proven: SUCCESS" "$OUT/formal.log"; then
    echo "PASS formal : 15 assertion, Induction step proven: SUCCESS" > "$res"
  else
    echo "FAIL formal : khong chung minh duoc (xem formal.log)" > "$res"
  fi
}

throttle() { while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do wait -n; done; }

# Muc chay lau nhat dua vao truoc
for seed in 1 42 2026; do
  throttle; sim_job ip_seed$seed tb_i2c_master "$RTL $VERIF $TB/tb_i2c_master.sv" "+SEED=$seed" "ALL TESTS PASSED" &
done
throttle; sim_job probe_param   param_probe   "$RTL $VERIF $TB/tb_i2c_param.sv"   "" "PARAM_FUNCTIONAL_PROBE_PASSED" &
throttle; sim_job probe_stretch stretch_probe "$RTL $VERIF $TB/tb_i2c_stretch.sv" "" "STRETCH_PROBE_PASSED" &
throttle; sim_job probe_reset   reset_probe   "$RTL $VERIF $TB/tb_i2c_reset.sv"   "" "RESET_PROBE_PASSED" &
throttle; sim_job cov_extra cov_extra_probe "$RTL $VERIF $TB/tb_i2c_cov_extra.sv" "" "COV_EXTRA_PASSED" &
throttle; sim_job board     tb_basys3_top     "$RTL 04_synth/src/debounce.v 04_synth/src/basys3_top.v $TB/i2c_slave_model.sv $TB/tb_basys3_top.sv" "" "BOARD TEST PASSED" &
throttle; sim_job board_reg tb_basys3_top_reg "$RTL 04_synth/src/debounce.v 04_synth/src/basys3_top_reg.v $TB/i2c_slave_model.sv $TB/tb_basys3_top_reg.sv" "" "BOARD REG TEST PASSED" &
throttle; formal_job &
throttle; sim_job timing_monitor_good tb_i2c_timing_control "$TB/tb_i2c_master.sv $TB/tb_i2c_timing_control.sv" "+TARGET=GOOD" "TIMING_GOOD_CONTROL_PASSED" &
for t in PERIOD SETUP HOLD VD_DAT VD_ACK; do
  throttle; sim_job control_timing_$t tb_i2c_timing_control "$TB/tb_i2c_master.sv $TB/tb_i2c_timing_control.sv" "+TARGET=$t" "TIMING_CONTROL_DETECTED target=$t" 1 &
done
wait

ORDER="ip_seed1 ip_seed42 ip_seed2026 probe_param probe_stretch probe_reset cov_extra board board_reg timing_monitor_good control_timing_PERIOD control_timing_SETUP control_timing_HOLD control_timing_VD_DAT control_timing_VD_ACK formal"
SUM="$OUT/tom_tat.txt"
{
  echo "RTL_DIR=$RTL_DIR  SHA256 i2c_master.v=$(sha256sum $RTL_DIR/i2c_master.v | cut -d' ' -f1)"
  for n in $ORDER; do
    if [ -f "$OUT/ket_qua/$n.txt" ]; then cat "$OUT/ket_qua/$n.txt"; else echo "FAIL $n : khong co ket qua"; fi
  done
} > "$SUM"
nfail=$(grep -c "^FAIL" "$SUM")
[ "$nfail" -eq 0 ] && echo "TAT CA DAT" >> "$SUM" || echo "CO $nfail MUC KHONG DAT" >> "$SUM"
cat "$SUM"
[ "$nfail" -eq 0 ]
