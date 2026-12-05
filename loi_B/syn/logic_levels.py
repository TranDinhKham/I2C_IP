#!/usr/bin/env python3
"""Logic-level report for a Yosys synth_xilinx netlist (JSON).

Counts, for every register-to-register / input-to-register / register-to-
output path, the number of combinational primitives traversed:
  LUT1..LUT6, MUXF7, MUXF8 -> 1 level each
  CARRY4                   -> 1 level per CARRY4 cell in the chain
  INV                      -> 0 (absorbed into LUTs by Vivado)
Sequential / boundary cells (FDCE, FDPE, FDRE, FDSE, IBUF, OBUF, BUFG) start
and end paths. This is a structural metric similar to Vivado's "logic levels";
it is NOT a timing analysis (no delays, no routing).

usage: python syn/logic_levels.py syn/out/i2c_master_top.json > syn/reports/logic_levels.txt
"""
import json
import sys
from collections import defaultdict
from functools import lru_cache

SEQ = {"FDCE", "FDPE", "FDRE", "FDSE", "IBUF", "OBUF", "BUFG"}
WEIGHT = {"MUXF7": 1, "MUXF8": 1, "CARRY4": 1, "INV": 0}


def main(path):
    data = json.load(open(path))
    top = next(m for m in data["modules"].values() if m.get("attributes", {}).get("top"))
    cells = top["cells"]
    drivers = {}                       # net bit -> cell name
    loads = defaultdict(list)          # cell name -> input net bits
    for name, c in cells.items():
        dirs = c.get("port_directions", {})
        for port, bits in c["connections"].items():
            for b in bits:
                if isinstance(b, str):
                    continue
                if dirs.get(port) == "output":
                    drivers[b] = name
                else:
                    loads[name].append(b)

    def weight(t):
        if t.startswith("LUT"):
            return 1
        return WEIGHT.get(t, 0)

    sys.setrecursionlimit(100000)

    @lru_cache(maxsize=None)
    def depth(cell):
        """levels from any sequential/boundary start point to the output of cell"""
        t = cells[cell]["type"]
        best, best_from = 0, None
        for b in loads[cell]:
            d = drivers.get(b)
            if d is None or cells[d]["type"] in SEQ:
                continue
            v = depth(d)[0]
            if v > best:
                best, best_from = v, d
        return (best + weight(t), best_from)

    worst, worst_end = 0, None
    hist = defaultdict(int)
    for name, c in cells.items():
        if c["type"] not in SEQ:
            continue
        for b in loads[name]:
            d = drivers.get(b)
            if d is None or cells[d]["type"] in SEQ:
                continue
            v = depth(d)[0]
            hist[v] += 1
            if v > worst:
                worst, worst_end = v, (name, d)

    print("Logic levels of synth_xilinx netlist (structural, no timing)")
    print("endpoints by number of levels:")
    for k in sorted(hist):
        print(f"  {k:2d} levels : {hist[k]} endpoint inputs")
    print(f"worst path: {worst} levels, ending at {worst_end[0]} ({cells[worst_end[0]]['type']})")
    chain, cur = [], worst_end[1]
    while cur is not None:
        chain.append(f"{cells[cur]['type']}:{cur}")
        cur = depth(cur)[1]
    print("path (end -> start):")
    for x in chain:
        print("   ", x)


if __name__ == "__main__":
    main(sys.argv[1])
