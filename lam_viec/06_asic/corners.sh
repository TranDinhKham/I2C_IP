#!/usr/bin/env bash
# corners.sh - in tham so corner cho sta.py / repair.py: ten=liberty@chu_ky_ns
#   chu ky moi corner doc tu 00_doc/ppa_targets.json (clock_mhz_by_corner)
#   dung: C=$(bash 06_asic/corners.sh <thu_muc_liberty>)
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LIBDIR="$(realpath -m "${1:-$ROOT/../tools/sky130hd}")"
python - "$ROOT/00_doc/ppa_targets.json" "$LIBDIR" <<'PY'
import json, sys
f = json.load(open(sys.argv[1], encoding="utf-8"))["asic_sky130hd"]["clock_mhz_by_corner"]
lib = {"tt": "sky130_fd_sc_hd__tt_025C_1v80.lib", "ss": "sky130_fd_sc_hd__ss_n40C_1v40.lib",
       "ff": "sky130_fd_sc_hd__ff_100C_1v95.lib"}
print(" ".join(f"{c}={sys.argv[2]}/{lib[c]}@{1000.0 / f[c]:.4f}" for c in ("tt", "ss", "ff")))
PY
