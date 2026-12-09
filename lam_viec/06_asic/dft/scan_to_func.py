#!/usr/bin/env python3
"""
scan_to_func.py - Tu netlist scan (module i2c_master_scan) sinh ban CHE DO CHUC NANG
(module i2c_master, cong nhu ban goc; scan_en = scan_in = test_mode = 0, scan_out
bo trong) de chay LEC voi RTL. Dung cho netlist scan SAU repair.

  python 06_asic/dft/scan_to_func.py <i2c_master_scan.v> <i2c_master_scan_func.v>
"""
import re
import sys
from pathlib import Path

s = Path(sys.argv[1]).read_text(encoding="utf-8")
SP = ["scan_en", "scan_in", "test_mode", "scan_out"]
m = re.search(r"module i2c_master_scan\((.*?)\);", s, re.S)
plist = [p.strip() for p in m.group(1).split(",") if p.strip() not in SP]
s = s[:m.start()] + "module i2c_master(" + ", ".join(plist) + ");" + s[m.end():]
for p in ("scan_en", "scan_in", "test_mode"):
    s = re.sub(r"^\s*input " + p + r";\n", "", s, count=1, flags=re.M)
s = re.sub(r"^\s*output scan_out;\n", "", s, count=1, flags=re.M)
tie = "  // che do chuc nang: scan tat\n" + "".join(f"  assign {p} = 1'b0;\n" for p in ("scan_en", "scan_in", "test_mode"))
s = s.replace("\nendmodule", "\n" + tie + "endmodule", 1)
Path(sys.argv[2]).write_text(s, encoding="utf-8")
print("scan_to_func: ok")
