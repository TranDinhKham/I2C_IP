"""Tom tat coverage cua Verilator (coverage.dat) cho mot file RTL.

Dung: python cov_summary.py <coverage.dat> [<coverage.dat> ...] --file i2c_master.v [--hier tb_i2c_master.dut]
In ra so diem phu / tong theo tung loai (line, branch, toggle, expr, user)
va liet ke cac diem chua phu (count = 0).
Nhieu file .dat -> gop (cong don count theo khoa diem).
"""
import argparse
import collections
import re
import sys

ap = argparse.ArgumentParser()
ap.add_argument("dat", nargs="+")
ap.add_argument("--file", required=True, help="duoi ten file RTL, vd i2c_master.v")
ap.add_argument("--hier", default=None, help="chi lay diem co hier bat dau bang chuoi nay")
ap.add_argument("--list", action="store_true", help="liet ke diem chua phu")
a = ap.parse_args()

pat = re.compile(r"^C '(.*)' (\d+)$")
points = collections.OrderedDict()
for path in a.dat:
    with open(path, encoding="utf-8", errors="replace") as fh:
        for raw in fh:
            m = pat.match(raw.rstrip("\n"))
            if not m:
                continue
            body, cnt = m.group(1), int(m.group(2))
            kv = {}
            for item in body.split("\x01"):
                if "\x02" in item:
                    k, v = item.split("\x02", 1)
                    kv[k] = v
            f = kv.get("f", "").replace("\\", "/")
            if not f.endswith(a.file):
                continue
            if a.hier and not kv.get("h", "").startswith(a.hier):
                continue
            key = (kv.get("t", kv.get("page", "?")), f, kv.get("l"), kv.get("o", ""), kv.get("h", ""))
            points[key] = points.get(key, 0) + cnt

by_type = collections.OrderedDict()
for (t, f, l, o, h), c in points.items():
    t = t.split("/")[-1]
    tot, hit = by_type.get(t, (0, 0))
    by_type[t] = (tot + 1, hit + (1 if c > 0 else 0))

print(f"Coverage cho {a.file}" + (f" (hier {a.hier})" if a.hier else "") + f", gop {len(a.dat)} lan chay")
print(f"{'loai':<10}{'phu':>8}{'tong':>8}{'ti le':>9}")
all_tot = all_hit = 0
for t, (tot, hit) in by_type.items():
    all_tot += tot
    all_hit += hit
    print(f"{t:<10}{hit:>8}{tot:>8}{100.0 * hit / tot:>8.1f}%")
if all_tot:
    print(f"{'TONG':<10}{all_hit:>8}{all_tot:>8}{100.0 * all_hit / all_tot:>8.1f}%")
if a.list:
    print("\nDiem chua phu (count = 0):")
    for (t, f, l, o, h), c in points.items():
        if c == 0:
            print(f"  {t.split('/')[-1]:<7} dong {l:>4}  {o}  [{h}]")
