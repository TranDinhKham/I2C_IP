#!/usr/bin/env bash
# =============================================================================
# run_code_cov.sh - Code coverage (line / branch / toggle) cua loi i2c_master
#                   bang Verilator --coverage
#   ./02_verif/coverage/run_code_cov.sh <thu_muc_ket_qua>
# Chay: tb_i2c_master (3 seed) + tb_i2c_cov_extra (reset/stretch tung trang thai).
# Gop file .dat -> lcov info -> chi tinh cho 01_rtl/i2c_master.v.
# Can: OSS CAD Suite (verilator) + GCC portable (tools/mingw64: g++, mingw32-make).
# Ket qua: <thu_muc>/code_cov.md, code_cov_annotate/ (ma nguon co danh dau).
# Nguong dat (ghi trong spec): line >= 95 %, branch >= 90 %, toggle >= 90 %.
# =============================================================================
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
GCC="${GCC_DIR:-$ROOT/../tools/mingw64}"
# GCC dung TRUOC: lib/ cua OSS CAD Suite co libstdc++-6.dll cu -> chuong trinh Verilator crash
export PATH="$GCC/bin:$OSS/bin:$OSS/lib:$PATH"
export MAKE=mingw32-make
OUT="$(realpath -m "${1:?Can thu muc ket qua}")"
JOBS="${JOBS:-4}"
mkdir -p "$OUT"
cd "$ROOT"
TB=02_verif/tb
COMMON="01_rtl/i2c_master.v 01_rtl/i2c_master_sva.sv $TB/i2c_slave_model.sv $TB/i2c_ref_model.sv $TB/i2c_func_cov.sv"
# -CFLAGS -O2: GCC 16 MinGW (winlibs) link loi std::string(&&) khi bien dich -Os o C++20
#   (Verilator mac dinh -Os cho runtime) -> ep -O2 dat sau de ghi de.
VFLAGS="--binary --timing --coverage -CFLAGS -O2 -j $JOBS -DI2C_ASSERT -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD -Wno-MULTIDRIVEN"
LOG="$OUT/code_cov_build.log"
: > "$LOG"
rc=0

build() {  # ten | top | file TB
  local name="$1" top="$2" tbf="$3"
  echo "== build $name" >> "$LOG"
  verilator $VFLAGS --top-module "$top" -Mdir "$OUT/obj_$name" $COMMON "$tbf" >> "$LOG" 2>&1 \
    || { echo "FAIL build $name (xem code_cov_build.log)"; rc=1; return 1; }
}

build ip    tb_i2c_master   $TB/tb_i2c_master.sv
build extra cov_extra_probe $TB/tb_i2c_cov_extra.sv

DATS=""
run_one() {  # ten_chay | ten_build | plusargs | dau hieu dat
  local r="$1" b="$2" args="$3" pass="$4"
  mkdir -p "$OUT/run_$r"
  ( cd "$OUT/run_$r" && "$OUT/obj_$b/V$( [ $b = ip ] && echo tb_i2c_master || echo cov_extra_probe ).exe" \
      $args +verilator+coverage+file+coverage.dat ) > "$OUT/run_$r.log" 2>&1
  if grep -q "$pass" "$OUT/run_$r.log"; then echo "PASS $r : $(grep -m1 "$pass" "$OUT/run_$r.log")"
  else echo "FAIL $r (xem run_$r.log)"; return 1; fi
}
if [ $rc -eq 0 ]; then
  pids=""
  for s in 1 42 2026; do run_one seed$s ip "+SEED=$s" "ALL TESTS PASSED" > "$OUT/res_seed$s.txt" & pids="$pids $!"; done
  run_one extra extra "" "COV_EXTRA_PASSED" > "$OUT/res_extra.txt" & pids="$pids $!"
  for p in $pids; do wait $p || rc=1; done
  cat "$OUT"/res_*.txt
  for d in "$OUT"/run_*/coverage.dat; do [ -f "$d" ] && DATS="$DATS $d"; done
fi

if [ -n "$DATS" ]; then
  verilator_coverage --write "$OUT/coverage_merged.dat" $DATS >> "$LOG" 2>&1
  verilator_coverage --write-info "$OUT/coverage.info" "$OUT/coverage_merged.dat" >> "$LOG" 2>&1
  rm -rf "$OUT/code_cov_annotate"
  verilator_coverage --annotate "$OUT/code_cov_annotate" --annotate-min 1 "$OUT/coverage_merged.dat" >> "$LOG" 2>&1
  python 02_verif/coverage/code_cov_report.py "$OUT/coverage.info" "$OUT/code_cov.md" "$OUT/code_cov_annotate" || rc=1
else
  echo "CODE_COV_FAILED: khong co file coverage.dat"; rc=1
fi
exit $rc
