#!/usr/bin/env bash
# Synthesize i2c_master with Yosys for Xilinx 7-series and print resource usage.
#   syn/run_syn.sh            -> syn/out/stat.txt
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
[ -d "$OSS/bin" ] && export PATH="$OSS/bin:$OSS/lib:$PATH"
WROOT="$(cd "$ROOT" && (pwd -W 2>/dev/null || pwd))"   # Windows-style path for yosys -p
mkdir -p "$HERE/out"
yosys -q -l "$WROOT/syn/out/yosys.log" \
      -p "read_verilog $WROOT/rtl/i2c_master.v; synth_xilinx -top i2c_master -flatten; tee -q -o $WROOT/syn/out/stat.txt stat"
grep -E "FDCE|FDPE|LUT[1-6]|CARRY4|IOBUF" "$HERE/out/stat.txt"
