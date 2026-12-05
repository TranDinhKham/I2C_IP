#!/usr/bin/env bash
# ============================================================================
# Logic synthesis with Yosys (synth_xilinx, 7-series) - Vivado not available.
#   syn/run_syn.sh
# Outputs: syn/reports/*.txt, syn/out/i2c_master_top_netlist.v, syn/out/yosys.log
# Fmax: Yosys has no timing analysis for 7-series devices; the number of
# logic levels of the mapped netlist is reported instead (syn/logic_levels.py).
# ============================================================================
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OSS="${OSS:-$ROOT/../tools/oss-cad-suite}"
export PATH="$OSS/bin:$OSS/lib:$PATH"
cd "$ROOT"
mkdir -p syn/reports syn/out
yosys -V | tee syn/reports/tool_version.txt
yosys -l syn/out/yosys.log -s syn/synth.ys > /dev/null
echo "---- utilization (flattened) ----"
sed -n '/Number of cells\|cells$/,$p' syn/reports/utilization.txt | head -40
echo "---- latch check ----"
cat syn/reports/latch_check.txt
echo "---- logic levels (structural) ----"
python syn/logic_levels.py syn/out/i2c_master_top.json > syn/reports/logic_levels.txt
head -20 syn/reports/logic_levels.txt
echo "netlist: syn/out/i2c_master_top_netlist.v"
