#!/usr/bin/env python3
"""Coverage report from a (merged) Verilator coverage.dat file.

  python sim/cov_report.py sim/out/verilator/coverage_merged.dat [out.txt]

1) Functional coverage: every covergroup bin (type 'covergroup'), grouped by
   covergroup and coverpoint, with the list of bins that were never hit.
2) Code coverage of the RTL (files under rtl/): line (block), toggle and
   expression points, hit / total per file and in total.
"""
import re
import sys
from collections import defaultdict, OrderedDict


def parse(path):
    points = []
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            if not line.startswith("C '"):
                continue
            m = re.match(r"C '(.*)' (\d+)\s*$", line)
            if not m:
                continue
            body, cnt = m.group(1), int(m.group(2))
            kv = {}
            for field in body.split("\x01"):
                if not field:
                    continue
                if "\x02" in field:
                    k, v = field.split("\x02", 1)
                    kv[k] = v
            points.append((kv, cnt))
    return points


def main():
    path = sys.argv[1]
    out = open(sys.argv[2], "w", encoding="utf-8") if len(sys.argv) > 2 else sys.stdout
    pts = parse(path)

    # ---------------- functional coverage ----------------
    cg = OrderedDict()
    for kv, cnt in pts:
        if kv.get("t") != "covergroup":
            continue
        hier = kv.get("h", "")                      # e.g. tb_top.u_cov.cg_txn.cp_len.len_1
        parts = hier.split(".")
        if len(parts) < 3:
            continue
        group = parts[-3] if len(parts) >= 3 else "?"
        point = parts[-2]
        binname = kv.get("B", parts[-1])
        key = (group, point)
        cg.setdefault(key, {})
        cg[key][binname] = cg[key].get(binname, 0) + cnt

    print("=" * 72, file=out)
    print("FUNCTIONAL COVERAGE (covergroups, merged over all tests)", file=out)
    print("=" * 72, file=out)
    groups = OrderedDict()
    for (g, p), bins in cg.items():
        groups.setdefault(g, []).append((p, bins))
    tot_hit = tot_all = 0
    for g, plist in groups.items():
        g_hit = sum(1 for _, b in plist for c in b.values() if c > 0)
        g_all = sum(len(b) for _, b in plist)
        tot_hit += g_hit
        tot_all += g_all
        print(f"{g:16s} {g_hit:4d}/{g_all:<4d} bins  {100.0 * g_hit / g_all:6.2f} %", file=out)
        for p, bins in plist:
            hit = sum(1 for c in bins.values() if c > 0)
            print(f"    {p:20s} {hit:4d}/{len(bins):<4d}", file=out)
            missed = [b for b, c in bins.items() if c == 0]
            if missed:
                print(f"        MISSED: {', '.join(missed)}", file=out)
    if tot_all:
        print(f"{'TOTAL':16s} {tot_hit:4d}/{tot_all:<4d} bins  {100.0 * tot_hit / tot_all:6.2f} %", file=out)

    # ---------------- code coverage of rtl/ ----------------
    print("", file=out)
    print("=" * 72, file=out)
    print("CODE COVERAGE OF rtl/ (Verilator line/block, toggle, expression)", file=out)
    print("=" * 72, file=out)
    stats = defaultdict(lambda: defaultdict(lambda: [0, 0]))
    uncovered = defaultdict(list)
    seen = set()
    for kv, cnt in pts:
        t = kv.get("t")
        f = kv.get("f", "").replace("\\", "/")
        if t not in ("line", "toggle", "expr", "branch") or "/rtl/" not in f and not f.startswith("rtl/"):
            continue
        h = kv.get("h", "")
        if "u_assert" in h or "u_cov" in h:
            continue
        key = (t, f, kv.get("l"), kv.get("n"), kv.get("o"), h)
        if key in seen:
            continue
        seen.add(key)
        fname = f.split("/rtl/")[-1] if "/rtl/" in f else f
        s = stats[fname][t]
        s[1] += 1
        if cnt > 0:
            s[0] += 1
        else:
            uncovered[fname].append(f"{t} line {kv.get('l')}: {kv.get('o', '')}")
    totals = defaultdict(lambda: [0, 0])
    print(f"{'file':24s} {'line':>16s} {'toggle':>16s} {'expr':>16s}", file=out)
    for fname in sorted(stats):
        row = []
        for t in ("line", "toggle", "expr"):
            h, a = stats[fname][t]
            totals[t][0] += h
            totals[t][1] += a
            row.append(f"{h}/{a} ({100.0 * h / a:5.1f}%)" if a else "-")
        print(f"{fname:24s} {row[0]:>16s} {row[1]:>16s} {row[2]:>16s}", file=out)
    row = []
    for t in ("line", "toggle", "expr"):
        h, a = totals[t]
        row.append(f"{h}/{a} ({100.0 * h / a:5.1f}%)" if a else "-")
    print(f"{'TOTAL':24s} {row[0]:>16s} {row[1]:>16s} {row[2]:>16s}", file=out)
    print("", file=out)
    print("Uncovered RTL points:", file=out)
    for fname in sorted(uncovered):
        for u in uncovered[fname]:
            print(f"  {fname}: {u}", file=out)


if __name__ == "__main__":
    main()
