#!/usr/bin/env python3
"""
cov_merge.py - Gop functional coverage (dong "FCOV ...") tu nhieu log mo phong.

  python 02_verif/scripts/cov_merge.py <file_ra.md> <log1> [log2 ...]

Moi bin duoc tinh la PHU neu tong so lan (cong moi TB, moi instance) >= 1.
Bao cao: % bin phu theo nhom, bin chua phu, TB nao dong gop, cung chuyen
khong hop le (phai = 0). Exit 0 khi 100 % bin phu va khong co cung khong hop le.
"""
import re
import sys
from collections import OrderedDict, defaultdict
from pathlib import Path

out = Path(sys.argv[1])
logs = [Path(p) for p in sys.argv[2:]]
hits = OrderedDict()                       # (stt, ten) -> tong
by_tb = defaultdict(lambda: defaultdict(int))
illegal = defaultdict(int)
seen_logs = []
for lg in logs:
    if not lg.exists():
        continue
    txt = lg.read_text(encoding="utf-8", errors="replace")
    found = False
    for m in re.finditer(r"^FCOV (\S+) (\d+) (\S+) (\d+)\s*$", txt, re.M):
        tag, idx, name, n = m.group(1), int(m.group(2)), m.group(3), int(m.group(4))
        hits[(idx, name)] = hits.get((idx, name), 0) + n
        by_tb[(idx, name)][f"{lg.stem}"] += n
        found = True
    for m in re.finditer(r"^FCOV_ILLEGAL (\S+) (\d+)", txt, re.M):
        illegal[lg.stem] += int(m.group(2))
    if found:
        seen_logs.append(lg.stem)

bins = sorted(hits.items())
groups = OrderedDict()
for (idx, name), n in bins:
    g = name.split("_")[0]
    groups.setdefault(g, []).append((name, n))
total = len(bins)
covered = sum(1 for _, n in bins if n > 0)
pct = 100.0 * covered / total if total else 0.0
n_illegal = sum(illegal.values())

L = ["# Functional coverage", "",
     f"Gop tu {len(seen_logs)} log: {', '.join(seen_logs)}", "",
     f"**Tong: {covered}/{total} bin = {pct:.1f} %**  |  cung chuyen khong hop le: {n_illegal}", "",
     "| Nhom | Phu | Ty le |", "|---|---|---|"]
for g, items in groups.items():
    c = sum(1 for _, n in items if n > 0)
    L.append(f"| {g} | {c}/{len(items)} | {100.0 * c / len(items):.0f} % |")
L += ["", "## Chi tiet tung bin", "", "| Bin | So lan | Dong gop tu |", "|---|---|---|"]
for (idx, name), n in bins:
    src = ", ".join(f"{k}:{v}" for k, v in by_tb[(idx, name)].items() if v > 0)
    L.append(f"| {name} | {n if n else '**0**'} | {src} |")
miss = [name for (idx, name), n in bins if n == 0]
L += ["", "Bin chua phu: " + (", ".join(miss) if miss else "khong co"), ""]
ok = total > 0 and covered == total and n_illegal == 0
L.append("FCOV_PASSED" if ok else "FCOV_FAILED")
out.write_text("\n".join(L) + "\n", encoding="utf-8")
print(f"FCOV {covered}/{total} = {pct:.1f} %  illegal={n_illegal}  chua phu: {', '.join(miss) if miss else '-'}")
print("FCOV_PASSED" if ok else "FCOV_FAILED")
sys.exit(0 if ok else 1)
