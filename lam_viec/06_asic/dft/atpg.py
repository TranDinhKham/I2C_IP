#!/usr/bin/env python3
"""
atpg.py - ATPG stuck-at cho netlist sky130 full-scan cua i2c_master

  python 06_asic/dft/atpg.py <netlist.v> <liberty.lib> <scan_chain.txt> <thu_muc_ra> [seed]

Mo hinh full-scan: moi FF la dau vao gia (nap qua chain) va dau ra gia (do qua
chain) -> bai toan to hop. Dau vao: cong vao (tru clk, rst_n - rst_n chi noi
chan reset cua FF va bi khoa khi test_mode = 1) + Q cua 76 FF. Quan sat: cong ra
+ D cua 76 FF (chup bang 1 xung clk, do ra qua chain).

Loi: stuck-at-0 / stuck-at-1 tren moi chan tin hieu cua moi cell to hop (chan vao
= loi nhanh, chan ra = loi goc), chan D cua FF va net Q/PI (goc). Khong gom loi
tuong duong (so "uncollapsed").

Pha 1 - mau ngau nhien song song bit (W mau/so nguyen), fault dropping.
Pha 2 - PODEM cho loi con lai: muc tieu kich hoat -> backtrace toi 1 dau vao ->
        gan + suy dien 3 tri (0/1/X) cho mach tot va mach loi -> day loi qua
        D-frontier -> quay lui. Het khong gian tim kiem ma khong co vector ->
        loi DU THUA (khong the kiem). Vuot gioi han quay lui -> BO DO.
        Moi vector PODEM (X dien ngau nhien) duoc mo phong de bo them loi khac.
Pha 3 - nen: giu mau dau tien phat hien moi loi, mo phong lai bo mau da nen.
Ham logic tung cell dich tu thuoc tinh 'function' cua liberty.

Fault coverage = phat hien / tong.  Test coverage = phat hien / (tong - du thua).
Dat khi test coverage >= 95 % va khong con loi bo do.
Ra: atpg.md, atpg.json, patterns.txt (cho TB 06_asic/dft/tb_scan_atpg.sv)
"""
import json
import random
import re
import sys
import time
from collections import defaultdict
from pathlib import Path

NET, LIB, CHAIN, OUT = (Path(a) for a in sys.argv[1:5])
SEED = int(sys.argv[5]) if len(sys.argv) > 5 else 2026
W = 1024
RANDOM_BATCHES = 4
BT_LIMIT = 2000
OUT.mkdir(parents=True, exist_ok=True)
X = 2

# ---------------------------------------------------------------- netlist
txt = NET.read_text(encoding="utf-8")
ports = {"input": [], "output": []}
for d, rng_, name in re.findall(r"^\s*(input|output)\s+(?:\[(\d+):0\]\s+)?(\w+);", txt, re.M):
    ports[d] += [f"{name}[{i}]" for i in range(int(rng_) + 1)] if rng_ else [name]


def norm(n):
    return n.replace("\\", "").replace(" ", "")


cells = []
for typ, inst, body in re.findall(r"^\s*(sky130_fd_sc_hd__\w+) (\S+) \((.*?)\n\s*\);", txt, re.M | re.S):
    cells.append({"type": typ, "inst": inst,
                  "pins": {p: norm(n.strip()) for p, n in re.findall(r"\.(\w+)\(([^()]*)\)", body)}})

# ---------------------------------------------------------------- liberty
lib = LIB.read_text(encoding="utf-8", errors="replace")
need = {c["type"] for c in cells}
info = {}
for m in re.finditer(r'\n\s*cell\s*\(\s*"(sky130_fd_sc_hd__\w+)"\s*\)\s*\{', lib):
    name = m.group(1)
    if name not in need or name in info:
        continue
    nxt = re.search(r'\n\s*cell\s*\(', lib[m.end():])
    seg = lib[m.end(): m.end() + (nxt.start() if nxt else 400000)]
    pins = {}
    for pm in re.finditer(r'\n\s*pin\s*\(\s*"(\w+)"\s*\)\s*\{', seg):
        body = seg[pm.end(): pm.end() + 4000]
        dm = re.search(r'direction\s*:\s*"?(\w+)"?', body)
        fm = re.search(r'\n\s*function\s*:\s*"([^"]*)"', body)
        pins[pm.group(1)] = (dm.group(1) if dm else "?", fm.group(1) if fm else None)
    info[name] = {"pins": pins, "seq": bool(re.search(r"\n\s*ff\s*\(", seg))}
if need - set(info):
    sys.exit(f"thieu cell trong liberty: {need - set(info)}")


def to_py(expr):
    e = expr.strip()
    if e in ("1", "0"):
        return "M" if e == "1" else "0"
    e = e.replace("!", " ~").replace("+", "|").replace("*", "&")
    e = re.sub(r"\b([A-Za-z_]\w*)\b", r"v['\1']", e)
    return f"(({e}) & M)"


fn = {}
cell_in, cell_out = {}, {}
for t, d in info.items():
    cell_in[t] = sorted(p for p, (dr, _) in d["pins"].items() if dr == "input")
    cell_out[t] = []
    if d["seq"]:
        continue
    for p, (dr, f) in d["pins"].items():
        if dr == "output" and f:
            fn[(t, p)] = compile(to_py(f), f"{t}.{p}", "eval")
            cell_out[t].append(p)

# ---------------------------------------------------------------- do thi
chain = [ln.split() for ln in CHAIN.read_text(encoding="utf-8").splitlines() if ln and not ln.startswith("#")]
chain_q = [norm(c[3]) for c in chain]
ff_by_q, comb = {}, []
for c in cells:
    (ff_by_q.__setitem__(c["pins"]["Q"], c) if info[c["type"]]["seq"] else comb.append(c))
assert set(ff_by_q) == set(chain_q), "scan_chain.txt khong khop FF trong netlist"
# Mang reset: cell to hop ma MOI dau ra chi lai chan reset cua FF (hoac cell
# mang reset khac) - vd cay buffer rst_n do repair.py chen. Khi test_mode = 1
# reset bi khoa nen khong quan sat duoc qua scan -> loai khoi tap loi, bao rieng
# (kiem bang test reset rieng, ngoai pham vi stuck-at scan).
reset_pins = {(c["inst"], p) for c in ff_by_q.values() for p in ("RESET_B", "SET_B") if p in c["pins"]}
sinks_of = {}
for c in cells:
    for p, n in c["pins"].items():
        if info[c["type"]]["pins"].get(p, ("?",))[0] == "input":
            sinks_of.setdefault(n, []).append((c["inst"], p))
reset_tree = set()
changed_ = True
while changed_:
    changed_ = False
    for c in comb:
        if c["inst"] in reset_tree:
            continue
        outs = [c["pins"][p] for p in cell_out[c["type"]]]
        if outs and all(sinks_of.get(n) and all(s_ in reset_pins or s_[0] in reset_tree for s_ in sinks_of[n]) for n in outs):
            reset_tree.add(c["inst"])
            changed_ = True
comb = [c for c in comb if c["inst"] not in reset_tree]
PI = [p for p in ports["input"] if p not in ("clk", "rst_n")]
PO = ports["output"]
srcs = list(PI) + list(chain_q)
src_set = set(srcs)

order, known, pending = [], set(srcs), list(comb)
while pending:
    rest = []
    for c in pending:
        if all(c["pins"][p] in known or c["pins"][p] in ("1'b0", "1'b1") for p in cell_in[c["type"]]):
            order.append(c)
            known.update(c["pins"][p] for p in cell_out[c["type"]])
        else:
            rest.append(c)
    if len(rest) == len(pending):
        sys.exit("vong to hop / net khong nguon")
    pending = rest
driver = {c["pins"][p]: (c, p) for c in order for p in cell_out[c["type"]]}
ffd_net = [ff_by_q[q]["pins"]["D"] for q in chain_q]
obs = PO + ffd_net
ffd_inst = {i + len(PO): ff_by_q[q]["inst"] for i, q in enumerate(chain_q)}


# ---------------------------------------------------------------- mo phong song song bit
def simulate(vals, M, fault=None):
    net = dict(vals)
    if fault and fault[0] == "src":
        net[fault[3]] = M if fault[4] else 0
    for c in order:
        t = c["type"]
        v = {}
        for p in cell_in[t]:
            n = c["pins"][p]
            x = M if n == "1'b1" else 0 if n == "1'b0" else net[n]
            if fault and fault[0] == "in" and fault[1] == c["inst"] and fault[2] == p:
                x = M if fault[4] else 0
            v[p] = x
        for p in cell_out[t]:
            r = eval(fn[(t, p)], {"M": M}, {"v": v})
            if fault and fault[0] == "out" and fault[1] == c["inst"] and fault[2] == p:
                r = M if fault[4] else 0
            net[c["pins"][p]] = r
    res = [net[o] for o in obs]
    if fault and fault[0] == "ffd":
        for i, inst in ffd_inst.items():
            if inst == fault[1]:
                res[i] = M if fault[4] else 0
    return res


def detects(vals, M, good, fault):
    bad = simulate(vals, M, fault)
    d = 0
    for g, b in zip(good, bad):
        d |= g ^ b
    return d


# ---------------------------------------------------------------- danh sach loi
faults = []
for c in order:
    for p in cell_in[c["type"]]:
        if c["pins"][p] not in ("1'b0", "1'b1"):
            faults += [("in", c["inst"], p, c["pins"][p], s) for s in (0, 1)]
    for p in cell_out[c["type"]]:
        faults += [("out", c["inst"], p, c["pins"][p], s) for s in (0, 1)]
for q in chain_q:
    f = ff_by_q[q]
    faults += [("ffd", f["inst"], "D", f["pins"]["D"], s) for s in (0, 1)]
    faults += [("src", f["inst"], "Q", q, s) for s in (0, 1)]
for p in PI:
    faults += [("src", "PI", p, p, s) for s in (0, 1)]

# ---------------------------------------------------------------- pha 1: ngau nhien
t0 = time.time()
rng = random.Random(SEED)
undet = set(range(len(faults)))
kept = []
MW = (1 << W) - 1
for b in range(RANDOM_BATCHES):
    vals = {s: rng.getrandbits(W) for s in srcs}
    good = simulate(vals, MW)
    bits = set()
    for fi in list(undet):
        d = detects(vals, MW, good, faults[fi])
        if d:
            bits.add((d & -d).bit_length() - 1)
            undet.discard(fi)
    kept += [{s: (vals[s] >> bit) & 1 for s in srcs} for bit in sorted(bits)]
    print(f"[ngau nhien] lo {b}: {len(faults) - len(undet)}/{len(faults)}, {len(kept)} mau")
n_random = len(faults) - len(undet)

# ---------------------------------------------------------------- pha 2: PODEM
tt1, tt3 = {}, {}


def ev1(t, p, bits):
    k = (t, p, bits)
    r = tt1.get(k)
    if r is None:
        r = eval(fn[(t, p)], {"M": 1}, {"v": dict(zip(cell_in[t], bits))}) & 1
        tt1[k] = r
    return r


def ev3(t, p, vals3):
    k = (t, p, vals3)
    r = tt3.get(k)
    if r is None:
        xs = [i for i, x in enumerate(vals3) if x == X]
        seen = set()
        for m in range(1 << len(xs)):
            bb = list(vals3)
            for j, i in enumerate(xs):
                bb[i] = (m >> j) & 1
            seen.add(ev1(t, p, tuple(bb)))
            if len(seen) == 2:
                break
        r = seen.pop() if len(seen) == 1 else X
        tt3[k] = r
    return r


def imply(assign, fault):
    g, f = {}, {}
    for s in srcs:
        g[s] = f[s] = assign.get(s, X)
    if fault[0] == "src":
        f[fault[3]] = fault[4]
    for c in order:
        t = c["type"]
        gv, fv = [], []
        for p in cell_in[t]:
            n = c["pins"][p]
            a = b = 1 if n == "1'b1" else 0 if n == "1'b0" else None
            if a is None:
                a, b = g[n], f[n]
            if fault[0] == "in" and fault[1] == c["inst"] and fault[2] == p:
                b = fault[4]
            gv.append(a)
            fv.append(b)
        gv, fv = tuple(gv), tuple(fv)
        for p in cell_out[t]:
            n = c["pins"][p]
            g[n] = ev3(t, p, gv)
            fo = ev3(t, p, fv)
            if fault[0] == "out" and fault[1] == c["inst"] and fault[2] == p:
                fo = fault[4]
            f[n] = fo
    return g, f


def obs_pairs(g, f, fault):
    out = []
    for i, o in enumerate(obs):
        a, b = g[o], f[o]
        if fault[0] == "ffd" and ffd_inst.get(i) == fault[1]:
            b = fault[4]
        out.append((a, b))
    return out


def d_frontier(g, f, fault):
    fr = []
    for c in reversed(order):            # gan dau ra truoc
        t = c["type"]
        if not any(g[c["pins"][p]] == X or f[c["pins"][p]] == X for p in cell_out[t]):
            continue
        for p in cell_in[t]:
            n = c["pins"][p]
            if n in ("1'b0", "1'b1"):
                continue
            a, b = g[n], f[n]
            if fault[0] == "in" and fault[1] == c["inst"] and fault[2] == p:
                b = fault[4]
            if a != X and b != X and a != b:
                fr.append(c)
                break
    return fr


def backtrace(net, val, g):
    seen = 0
    while net not in src_set:
        if net not in driver or seen > 10000:
            return None
        seen += 1
        c, op = driver[net]
        t = c["type"]
        cur = [1 if c["pins"][p] == "1'b1" else 0 if c["pins"][p] == "1'b0" else g[c["pins"][p]] for p in cell_in[t]]
        best = None
        for i, p in enumerate(cell_in[t]):
            if cur[i] != X:
                continue
            for b in (val, 1 - val):
                trial = list(cur)
                trial[i] = b
                o = ev3(t, op, tuple(trial))
                if o == val:
                    best = (c["pins"][p], b)
                    break
                if o == X and best is None:
                    best = (c["pins"][p], b)
            if best and ev3(t, op, tuple(cur[:i] + [best[1]] + cur[i + 1:])) == val:
                break
        if best is None:
            return None
        net, val = best
    return net, val


def site(fault):
    return fault[3]


def podem(fault):
    assign, stack, bts = {}, [], 0
    while True:
        g, f = imply(assign, fault)
        status = "cont"
        if any(a != X and b != X and a != b for a, b in obs_pairs(g, f, fault)):
            return "det", assign
        sv = fault[4]
        s_good = g[site(fault)]
        if s_good == sv:
            status = "fail"
        obj = None
        if status == "cont":
            if s_good == X:
                obj = (site(fault), 1 - sv)
            else:
                for c in d_frontier(g, f, fault):
                    t = c["type"]
                    for p in cell_in[t]:
                        n = c["pins"][p]
                        if n in ("1'b0", "1'b1") or g[n] != X:
                            continue
                        obj = (n, None)
                        break
                    if obj:
                        break
                if obj is None:
                    status = "fail"
        if status == "cont":
            n, v = obj
            tries = [v] if v is not None else [1, 0]
            bt = None
            for vv in tries:
                bt = backtrace(n, vv, g)
                if bt and bt[0] not in assign:
                    break
                bt = None
            if bt:
                assign[bt[0]] = bt[1]
                stack.append([bt[0], bt[1], False])
                continue
            status = "fail"
        # quay lui
        while stack and stack[-1][2]:
            s_, _, _ = stack.pop()
            del assign[s_]
        if not stack:
            return "redundant", None
        bts += 1
        if bts > BT_LIMIT:
            return "abort", None
        top = stack[-1]
        top[1] = 1 - top[1]
        top[2] = True
        assign[top[0]] = top[1]


redundant, aborted = [], []
pend = []                     # mau PODEM cho mo phong bo loi


def flush():
    global pend
    if not pend:
        return
    M = (1 << len(pend)) - 1
    vals = {s: sum(p[s] << i for i, p in enumerate(pend)) for s in srcs}
    good = simulate(vals, M)
    bits = set()
    for fi in list(undet):
        d = detects(vals, M, good, faults[fi])
        if d:
            bits.add((d & -d).bit_length() - 1)
            undet.discard(fi)
    kept.extend(pend[b] for b in sorted(bits))
    pend = []


targets = sorted(undet)
for k, fi in enumerate(targets):
    if fi not in undet:
        continue
    res, assign = podem(faults[fi])
    if res == "det":
        pend.append({s: assign.get(s, rng.getrandbits(1)) for s in srcs})
        if len(pend) >= 32:
            flush()
    else:
        undet.discard(fi)
        (redundant if res == "redundant" else aborted).append(fi)
    if k % 100 == 0:
        print(f"[PODEM] {k}/{len(targets)} con {len(undet)} chua xu ly, du thua {len(redundant)}, bo do {len(aborted)}")
flush()
for fi in list(undet):        # mau PODEM da nhap nhung chua bo duoc (hiem)
    undet.discard(fi)
    aborted.append(fi)

# ---------------------------------------------------------------- pha 3: nen + mo phong cuoi
P = len(kept)
M = (1 << P) - 1
vals = {s: sum(k[s] << i for i, k in enumerate(kept)) for s in srcs}
good = simulate(vals, M)
first = {}
det_idx = []
for fi, f in enumerate(faults):
    d = detects(vals, M, good, f)
    if d:
        det_idx.append(fi)
        first[fi] = (d & -d).bit_length() - 1
use = sorted(set(first.values()))           # chi giu mau la "lan dau phat hien" cua it nhat 1 loi
kept2 = [kept[i] for i in use]
P2 = len(kept2)
M2 = (1 << P2) - 1
vals2 = {s: sum(k[s] << i for i, k in enumerate(kept2)) for s in srcs}
good2 = simulate(vals2, M2)
det = [fi for fi, f in enumerate(faults) if detects(vals2, M2, good2, f)]
red_set = set(redundant)
undet_final = [fi for fi in range(len(faults)) if fi not in set(det)]
fc = 100.0 * len(det) / len(faults)
tc = 100.0 * len(det) / (len(faults) - len(red_set))
elapsed = time.time() - t0

with open(OUT / "patterns.txt", "w", encoding="utf-8") as fh:
    fh.write(f"# PI: {' '.join(PI)}\n# PO: {' '.join(PO)}\n# chain: {len(chain_q)} FF, chi so 0 gan scan_in\n")
    for i in range(P2):
        pi = "".join(str((vals2[p] >> i) & 1) for p in PI)
        ld = "".join(str((vals2[q] >> i) & 1) for q in chain_q)
        po = "".join(str((good2[j] >> i) & 1) for j in range(len(PO)))
        cap = "".join(str((good2[len(PO) + j] >> i) & 1) for j in range(len(chain_q)))
        fh.write(f"{pi}_{ld}_{po}_{cap}\n")
(OUT / "patterns_meta.txt").write_text(f"{P2} {len(PI)} {len(chain_q)} {len(PO)}\n", encoding="utf-8")

ok = tc >= 95.0 and not [fi for fi in undet_final if fi not in red_set]
L = ["# ATPG stuck-at (full-scan) - i2c_master sky130", "",
     "| Muc | Gia tri |", "|---|---|",
     f"| Cell to hop / FF | {len(comb)} / {len(chain_q)} |",
     f"| Cell mang reset (loai khoi tap loi scan, kiem bang test reset) | {len(reset_tree)} |",
     f"| Dau vao (PI + Q cua FF) / quan sat (PO + D cua FF) | {len(PI)} + {len(chain_q)} / {len(PO)} + {len(chain_q)} |",
     f"| Tong loi stuck-at (chua gom) | {len(faults)} |",
     f"| Phat hien bang mau ngau nhien ({RANDOM_BATCHES} x {W}) | {n_random} |",
     f"| Phat hien sau PODEM (bo mau cuoi) | {len(det)} |",
     f"| Du thua - PODEM duyet het, khong the kiem | {len(red_set)} |",
     f"| Bo do (vuot {BT_LIMIT} lan quay lui) / con lai | {len([fi for fi in undet_final if fi not in red_set])} |",
     f"| **Fault coverage** (phat hien / tong) | **{fc:.2f} %** |",
     f"| **Test coverage** (phat hien / (tong - du thua)) | **{tc:.2f} %** |",
     f"| So mau sau nen | {P2} |",
     f"| Thoi gian | {elapsed:.0f} s, seed {SEED} |", "",
     f"## Loi du thua ({len(red_set)})", ""]
for fi in sorted(red_set):
    f = faults[fi]
    L.append(f"- `{f[1]}.{f[2]}` (net `{f[3]}`) stuck-at-{f[4]}")
rest = [fi for fi in undet_final if fi not in red_set]
if rest:
    L += ["", f"## Loi chua phat hien, khong chung minh du thua ({len(rest)})", ""]
    L += [f"- `{faults[fi][1]}.{faults[fi][2]}` stuck-at-{faults[fi][4]}" for fi in rest]
L += ["", "ATPG_PASSED" if ok else "ATPG_FAILED"]
(OUT / "atpg.md").write_text("\n".join(L) + "\n", encoding="utf-8")
(OUT / "atpg.json").write_text(json.dumps({"reset_tree_cells": len(reset_tree), "faults": len(faults), "detected": len(det), "random_detected": n_random,
                                          "redundant": len(red_set), "aborted": len(rest), "fault_coverage": fc,
                                          "test_coverage": tc, "patterns": P2, "seconds": elapsed}, indent=1),
                               encoding="utf-8")
print(f"ATPG: phat hien {len(det)}/{len(faults)} (FC {fc:.2f} %), du thua {len(red_set)}, TC {tc:.2f} %, {P2} mau, {elapsed:.0f} s")
print("ATPG_PASSED" if ok else "ATPG_FAILED")
sys.exit(0 if ok else 1)
