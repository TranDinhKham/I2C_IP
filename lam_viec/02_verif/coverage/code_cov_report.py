#!/usr/bin/env python3
"""
code_cov_report.py - Tong hop code coverage Verilator (lcov .info) cho 01_rtl/i2c_master.v

  python 02_verif/coverage/code_cov_report.py <coverage.info> <ra.md> [thu_muc_annotate]

Phan loai diem coverage cua Verilator 5:
  branch : if / else / elsif / case / cond_then / cond_else
  expr   : dieu kien con (ten co "=>"), vd "(qtick==1) => 1"
  toggle : moi bit 0->1 va 1->0 (ten co "->")
  line   : dong lenh co diem branch; dong dat neu lenh tren dong duoc thuc thi
           (it nhat 1 diem branch tren dong >= 1 lan)
Cung mot diem (dong, ten) xuat hien o nhieu instance DUT (TB chinh, TB bo sung)
-> CONG so lan qua moi instance (coverage cua thiet ke, khong phai cua tung instance).
Waiver: 02_verif/coverage/waiver_code_cov.txt, moi dong "<so_dong>|<ten_diem>|<ly do>"
(ten_diem = '*' -> ca dong). Diem duoc waiver KHONG tinh vao mau so, nhung van in ra.
Nguong (theo dac ta): line >= 95 %, branch >= 90 %, expr >= 90 %, toggle >= 90 %.
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
INFO, OUT = Path(sys.argv[1]), Path(sys.argv[2])
SRC = (ROOT / "01_rtl" / "i2c_master.v").read_text(encoding="utf-8").splitlines()
WAIVER = ROOT / "02_verif" / "coverage" / "waiver_code_cov.txt"
TH = {"line": 95.0, "branch": 90.0, "expr": 90.0, "toggle": 90.0}
BR = {"if", "else", "elsif", "case", "cond_then", "cond_else"}

# --- doc diem cua dung file i2c_master.v
agg = {}  # (dong, ten) -> tong so lan qua moi instance
cur = None
for ln in INFO.read_text(encoding="utf-8", errors="replace").splitlines():
    if ln.startswith("SF:"):
        f = ln[3:].replace("\\", "/")
        cur = f.endswith("01_rtl/i2c_master.v")
    elif cur and ln.startswith("BRDA:"):
        body = ln[5:]
        line, _blk, rest = body.split(",", 2)
        name, hits = rest.rsplit(",", 1)
        key = (int(line), name)
        agg[key] = agg.get(key, 0) + (int(hits) if hits.strip() not in ("-", "") else 0)
pts = [(ln_, nm_, h_) for (ln_, nm_), h_ in sorted(agg.items())]

waive = {}
if WAIVER.exists():
    for w in WAIVER.read_text(encoding="utf-8").splitlines():
        w = w.strip()
        if not w or w.startswith("#"):
            continue
        ln_, nm, why = (x.strip() for x in w.split("|", 2))
        waive[(int(ln_), nm)] = why


def kind(name):
    if "->" in name:
        return "toggle"
    if "=>" in name:
        return "expr"
    return "branch" if re.sub(r"_\d+$", "", name) in BR else "other"


def waived(line, name):
    return waive.get((line, name)) or waive.get((line, "*"))


stat = defaultdict(lambda: [0, 0])     # kind -> [hit, total]
miss = defaultdict(list)
wv = []
by_line = defaultdict(list)
for line, name, hits in pts:
    k = kind(name)
    why = waived(line, name)
    if why:
        wv.append((line, k, name, hits, why))
        continue
    stat[k][1] += 1
    stat[k][0] += hits > 0
    if hits == 0:
        miss[k].append((line, name))
    if k == "branch":
        by_line[line].append(hits)
for line, hs in by_line.items():
    stat["line"][1] += 1
    stat["line"][0] += any(h > 0 for h in hs)
    if not any(h > 0 for h in hs):
        miss["line"].append((line, "lenh chua duoc thuc thi"))


def pct(k):
    h, t = stat[k]
    return 100.0 * h / t if t else 100.0


ok = all(pct(k) >= TH[k] for k in TH) and len(pts) > 0
L = ["# Code coverage - 01_rtl/i2c_master.v (Verilator)", "",
     "| Loai | Dat | Tong | Ty le | Nguong | Ket qua |", "|---|---|---|---|---|---|"]
for k in ("line", "branch", "expr", "toggle"):
    h, t = stat[k]
    L.append(f"| {k} | {h} | {t} | {pct(k):.1f} % | >= {TH[k]:.0f} % | {'DAT' if pct(k) >= TH[k] else '**CHUA DAT**'} |")
L += ["", f"Diem duoc waiver (khong tinh vao mau so): {len(wv)}", ""]
if wv:
    L += ["| Dong | Loai | Diem | So lan | Ly do |", "|---|---|---|---|---|"]
    for line, k, name, hits, why in sorted(wv):
        L.append(f"| {line} | {k} | `{name}` | {hits} | {why} |")
L += ["", "## Diem chua phu", ""]
for k in ("line", "branch", "expr", "toggle"):
    if miss[k]:
        L.append(f"### {k} ({len(miss[k])})")
        for line, name in sorted(set(miss[k])):
            src = SRC[line - 1].strip() if 0 < line <= len(SRC) else ""
            L.append(f"- dong {line}: `{name}` — `{src[:90]}`")
        L.append("")
L.append("CODE_COV_PASSED" if ok else "CODE_COV_FAILED")
OUT.write_text("\n".join(L) + "\n", encoding="utf-8")
for k in ("line", "branch", "expr", "toggle"):
    print(f"CODE_COV {k:<6} {stat[k][0]}/{stat[k][1]} = {pct(k):.1f} % (nguong {TH[k]:.0f} %)")
print(f"waiver: {len(wv)} diem")
print("CODE_COV_PASSED" if ok else "CODE_COV_FAILED")
sys.exit(0 if ok else 1)
