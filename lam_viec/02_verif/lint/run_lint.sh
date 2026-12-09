#!/usr/bin/env bash
# =============================================================================
# run_lint.sh - Kiem tra chat luong code (lint) loi A
#   ./02_verif/lint/run_lint.sh [file_log]   (mac dinh 02_verif/lint/lint.log)
# 1) Verilator --lint-only -Wall:
#    a) loi IP dung rieng, KHONG waiver           -> phai 0 canh bao
#    b) loi IP + SVA, va 2 top Basys 3, co waiver.vlt (giai thich tung muc)
# 2) Yosys: check -assert (net khong lai, nhieu nguon lai, vong to hop),
#    khong co latch, cho ca 3 cau hinh QDIV = 250 / 2 / 1.
# Log: 02_verif/lint/lint.log. Exit != 0 neu co canh bao chua duoc giai thich.
# =============================================================================
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
LOG="$(realpath -m "${1:-$ROOT/02_verif/lint/lint.log}")"
cd "$ROOT"
W=02_verif/lint/waiver.vlt
IP=01_rtl/i2c_master.v
rc=0

{
echo "# $(verilator --version)"
echo "# $(yosys -V)"
echo "# SHA256 $IP: $(sha256sum $IP | cut -d' ' -f1)"
} > "$LOG"

lint() {   # ten | lenh verilator
  local name="$1"; shift
  echo "== [$name] verilator --lint-only -Wall $*" >> "$LOG"
  if verilator --lint-only -Wall "$@" >> "$LOG" 2>&1; then
    echo "PASS  lint $name: 0 canh bao" | tee -a "$LOG"
  else
    echo "FAIL  lint $name" | tee -a "$LOG"; rc=1
  fi
}

lint "IP (khong waiver)"     --top-module i2c_master $IP
for p in "8 1" "800000 100000" "400000 100000"; do
  set -- $p
  lint "IP SYS=$1 I2C=$2"    --top-module i2c_master -GSYS_CLK_HZ=$1 -GI2C_HZ=$2 $IP
done
lint "IP + SVA (waiver)"     $W -DI2C_ASSERT --top-module i2c_master $IP 01_rtl/i2c_master_sva.sv
lint "basys3_top (waiver)"     $W --top-module basys3_top     $IP 04_synth/src/debounce.v 04_synth/src/basys3_top.v
lint "basys3_top_reg (waiver)" $W --top-module basys3_top_reg $IP 04_synth/src/debounce.v 04_synth/src/basys3_top_reg.v

for p in "100000000 100000" "800000 100000" "400000 100000"; do
  set -- $p
  echo "== [yosys check SYS=$1 I2C=$2]" >> "$LOG"
  if yosys -p "read_verilog $IP; chparam -set SYS_CLK_HZ $1 -set I2C_HZ $2 i2c_master; \
      hierarchy -check -top i2c_master; proc; check -assert; \
      select -assert-none t:\$dlatch t:\$adlatch t:\$dlatchsr; stat" >> "$LOG" 2>&1; then
    echo "PASS  yosys check SYS=$1 I2C=$2: khong loi ket noi, khong latch" | tee -a "$LOG"
  else
    echo "FAIL  yosys check SYS=$1 I2C=$2" | tee -a "$LOG"; rc=1
  fi
done

[ $rc -eq 0 ] && echo "LINT PASSED" | tee -a "$LOG" || echo "LINT FAILED" | tee -a "$LOG"
exit $rc
