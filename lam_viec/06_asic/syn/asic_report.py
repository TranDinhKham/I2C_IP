#!/usr/bin/env python3
"""
asic_report.py - Bao cao tong hop sky130_fd_sc_hd cho i2c_master, doi chieu muc tieu PPA

  python 06_asic/syn/asic_report.py <thu_muc_ket_qua> <lib_tt> <lib_ss> <lib_ff>

Doc: stat_tt.rpt (dien tich, cell), ff_count.txt, check_netlist.log,
     abc_delay_corners.txt, va 00_doc/ppa_targets.json (muc tieu).
Ro ri (leakage) = tong cell_leakage_power cua cac cell dung, theo tung liberty.
Ghi <thu_muc>/syn_sky130.md + syn_sky130.json. Exit 0 khi moi muc tieu dat.
"""
import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1])
LIBS = {"tt": Path(sys.argv[2]), "ss": Path(sys.argv[3]), "ff": Path(sys.argv[4])}
T = json.loads((ROOT / "00_doc" / "ppa_targets.json").read_text(encoding="utf-8"))["asic_sky130hd"]


def read(p):
    p = Path(p)
    return p.read_text(encoding="utf-8", errors="replace") if p.exists() else ""


# ---- dien tich + danh sach cell (bang stat cuoi cung)
st = read(OUT / "stat_tt.rpt")
area = float(re.findall(r"Chip area for module '\\?i2c_master': ([\d.]+)", st)[-1]) if "Chip area" in st else None
cells = Counter()
for n, name in re.findall(r"^\s+(\d+)\s+\S+\s+(sky130_fd_sc_hd__\w+)\s*$", st, re.M):
    cells[name] += int(n)
n_cells = sum(cells.values())

ffm = re.search(r"(\d+) objects", read(OUT / "ff_count.txt"))
n_ff = int(ffm.group(1)) if ffm else None
chk = read(OUT / "check_netlist.log")
check_ok = "Found and reported 0 problems" in chk and "ERROR" not in chk


# ---- ro ri theo corner
def leakage(lib, used):
    """cell_leakage_power cua tung cell (don vi theo leakage_power_unit)."""
    txt = lib.read_text(encoding="utf-8", errors="replace")
    unit = re.search(r'leakage_power_unit\s*:\s*"?([\d.]+)\s*(\w+)"?', txt)
    leak = {}
    for m in re.finditer(r'\n\s*cell\s*\(\s*"?(sky130_fd_sc_hd__\w+)"?\s*\)\s*\{', txt):
        name = m.group(1)
        if name not in used:
            continue
        seg = txt[m.end(): m.end() + 200000]
        lm = re.search(r"cell_leakage_power\s*:\s*([\d.eE+-]+)", seg)
        if lm:
            leak[name] = float(lm.group(1))
    scale = float(unit.group(1)) if unit else 1.0
    total = scale * sum(used[c] * leak.get(c, 0.0) for c in used)
    missing = [c for c in used if c not in leak]
    return total, unit.group(2) if unit else "?", missing


leak = {c: leakage(p, cells) for c, p in LIBS.items()}

# ---- tre ABC theo corner
delay = {}
for ln in read(OUT / "abc_delay_corners.txt").splitlines():
    m = re.match(r"(\w+) .*Delay =\s*([\d.]+) ps", ln)
    if m:
        delay[m.group(1)] = float(m.group(2))

# ---- duong gang cua netlist chinh (anh xa ss)
cp = read(OUT / "critical_path_ss.txt")
dm = re.findall(r"Delay =\s*([\d.]+) ps", cp)
main_delay = float(dm[-1]) if dm else None
sp = re.search(r"Start-point = (\S+) \((.*?)\)\.\s+End-point = (\S+) \((.*?)\)", cp)
start_name = sp.group(2) if sp else "?"
ports = set(re.findall(r"^\s*(?:input|output)\s+(?:wire|reg)?\s*(?:\[[^\]]+\])?\s*(\w+)",
                       (ROOT / "01_rtl" / "i2c_master.v").read_text(encoding="utf-8"), re.M))
from_input = re.sub(r"[\\s]|\[\d+\]", "", start_name) in ports
budget = T["comb_input_ss_ps_max"] if from_input else T["comb_reg2reg_ss_ps_max"]
path_cells = re.findall(r"ABC: Path\s+\d+ --.*?(sky130_fd_sc_hd__\w+|pi)\s", cp)

# ---- doi chieu muc tieu
rows = []


def chk_row(name, value, target, ok, unit=""):
    rows.append((name, value, target, ok, unit))


chk_row("Dien tich cell (tt)", f"{area:.1f}" if area else "-", f"<= {T['area_um2_max']}",
        area is not None and area <= T["area_um2_max"], "um2")
chk_row("So flip-flop", n_ff, f"= {T['ff_count']} (bang RTL)", n_ff == T["ff_count"])
chk_row(f"Tre duong gang netlist chinh o ss ({'tu cong vao' if from_input else 'thanh ghi -> thanh ghi'}, bat dau {start_name.strip()})",
        f"{main_delay:.0f}" if main_delay else "-", f"<= {budget}",
        main_delay is not None and main_delay <= budget, "ps")
chk_row("Ro ri (tt)", f"{leak['tt'][0]:.2f}", f"<= {T['leakage_tt_nw_max']}",
        leak["tt"][2] == [] and leak["tt"][0] <= T["leakage_tt_nw_max"], leak["tt"][1])
chk_row("Netlist sach (khong cell generic, khong latch, khong cell cam, check)", "co" if check_ok else "khong",
        "co", check_ok)
ok = all(r[3] for r in rows)

L = ["# Tong hop ASIC - sky130_fd_sc_hd", "",
     f"Netlist: `i2c_master_sky130.v` (anh xa theo corner ss_n40C_1v40, muc tieu ABC 6,75 ns, driver buf_2, tai 17,5 fF)", "",
     "## Doi chieu muc tieu PPA (00_doc/ppa_targets.json)", "",
     "| Chi tieu | Do duoc | Muc tieu | Ket qua |", "|---|---|---|---|"]
for name, v, t, good, unit in rows:
    L.append(f"| {name} | {v} {unit} | {t} {unit} | {'DAT' if good else '**CHUA DAT**'} |")
L += ["", "## Duong gang (ABC stime -p, netlist chinh, corner ss)", "",
      f"Bat dau: `{start_name.strip()}` ({'cong vao' if from_input else 'thanh ghi'}) - tong tre to hop {main_delay} ps", "",
      "Chuoi cell: " + " -> ".join(path_cells), "",
      "## Theo corner (anh xa lai doc lap moi corner, uoc luong)", "",
      "| Corner | Thu vien | Tre ABC (uoc luong) | Ro ri |", "|---|---|---|---|"]
for c in ("tt", "ss", "ff"):
    L.append(f"| {c} | `{LIBS[c].name}` | {delay.get(c, float('nan')):.0f} ps | {leak[c][0]:.2f} {leak[c][1]}{' (thieu ' + ','.join(leak[c][2]) + ')' if leak[c][2] else ''} |")
L += ["", "Dien tich giong nhau o 3 corner (cung bo cell). Tre ABC la do sau to hop lon nhat sau anh xa,",
      "chua tinh setup cua FF, skew, tai day that -> chi la uoc luong; STA day du o Ngay 6.", "",
      f"## Cell dung ({n_cells} cell, {len(cells)} loai)", "", "| Cell | So luong |", "|---|---|"]
for name, n in cells.most_common():
    L.append(f"| {name} | {n} |")
L.append("")
L.append("ASIC_SYN_PASSED" if ok else "ASIC_SYN_FAILED")
(OUT / "syn_sky130.md").write_text("\n".join(L) + "\n", encoding="utf-8")
(OUT / "syn_sky130.json").write_text(json.dumps({
    "area_um2": area, "cells": n_cells, "cell_types": len(cells), "ff": n_ff,
    "abc_delay_ps": delay, "critical_path_ss_ps": main_delay, "critical_start": start_name, "from_input": from_input, "leakage": {c: {"value": leak[c][0], "unit": leak[c][1]} for c in leak},
    "netlist_clean": check_ok, "passed": ok}, indent=2), encoding="utf-8")
for name, v, t, good, unit in rows:
    print(f"{'DAT ' if good else 'LOI '} {name}: {v} {unit} (muc tieu {t})")
print("ASIC_SYN_PASSED" if ok else "ASIC_SYN_FAILED")
sys.exit(0 if ok else 1)
