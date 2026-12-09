#!/usr/bin/env python3
"""
repair.py - Sua thoi gian / luat thiet ke sau tong hop (truoc layout) cho netlist sky130

  python 06_asic/sta/repair.py <netlist_vao.v> <sdc> <netlist_ra.v> <bao_cao.md> \
         tt=<lib> ss=<lib> ff=<lib>

Dung STA trong 06_asic/sta/sta.py lam bo danh gia. Hai buoc:
1. Buffer net fanout cao: moi net (tru clk - clock ly tuong, de CTS lo) co fanout
   > set_max_fanout duoc chia thanh nhom <= max_fanout, moi nhom 1 buffer
   sky130_fd_sc_hd__buf_8 (dien hinh: rst_n -> 76 chan reset). Day la viec cong
   cu tong hop/layout lam (repair_design); Yosys khong lam.
2. Nuoc di tham lam (moi nuoc thu tren BAN SAO, cham bang STA 3 corner):
   a) doi co: cell -> co lon hon CUNG ho (vd or4_1 -> or4_2 / or4_4, cung chan);
   b) doi FF co set (dfstp, gia tri reset 1) -> inv -> dfrtp -> inv: FF luu gia
      tri DAO, reset ve 0, dau ra qua inverter lai = 1. Chuc nang trung tung chu
      ky; o ss canh len clk->Q cua dfstp ~2.6 ns, dfrtp ~1.4 ns. Ky thuat ma cong
      cu tong hop thuong mai van dung. LEC o buoc sau chung minh lai.
   c) phan ra cong nhieu dau vao (or/and/nor/nand 3-4 dau vao) thanh cay cong 2
      dau vao cung ham: o ss, or4 mat ~2.9 ns du o co lon nhat (chong 4 PMOS o
      dien ap thap), 2 tang or2 nhanh hon nhieu.
   Lay cac cell tren duong setup/recovery vi pham o
   corner cham (ss) va driver cua net vi pham DRV; thu thay tung cell bang co lon
   hon CUNG ho (vd or4_1 -> or4_2 / or4_4, cung chan); giu thay doi tot nhat
   (WNS setup ss + so DRV), voi dieu kien hold / removal o MOI corner khong xau
   di duoi 0. Dung khi het vi pham hoac khong cai thien duoc.
Ra: netlist da sua (chuc nang khong doi: chi them buffer va doi co cell cung
ham - LEC kiem lai o buoc sau) + bao cao truoc/sau.
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sta  # noqa: E402

NIN, SDCF, NOUT, REP = (Path(a) for a in sys.argv[1:5])
CORN = dict(a.split("=", 1) for a in sys.argv[5:])
SLOW = "ss"

txt = NIN.read_text(encoding="utf-8")
# tat ca co cua cac ho cell dang dung (de co the doi co)
PER = {c: sta.split_corner(v)[1] for c, v in CORN.items()}      # chu ky rieng tung corner (lib@ns)
CORN = {c: sta.split_corner(v)[0] for c, v in CORN.items()}
lib_txt = Path(CORN[SLOW]).read_text(encoding="utf-8", errors="replace")
all_cells = set(re.findall(r'\n\s*cell\s*\(\s*"(sky130_fd_sc_hd__\w+)"\s*\)', lib_txt))
sta.init(NIN, SDCF)
used = {c["type"] for c in sta.insts}


def family(t):
    m = re.match(r"(sky130_fd_sc_hd__\w+?)_(\d+)$", t)
    return (m.group(1), int(m.group(2))) if m else (t, 0)


sizes = {}
for t in all_cells:
    b, n = family(t)
    sizes.setdefault(b, []).append(n)
extra = set()
for t in used:
    b, n = family(t)
    extra |= {f"{b}_{k}" for k in sizes.get(b, []) if k > n}
extra.add("sky130_fd_sc_hd__buf_8")
extra = {e for e in extra if e in all_cells and "lpflow" not in e and "probe" not in e}
sta.init(NIN, SDCF, extra_cells=extra)
LIBS = {c: sta.load_liberty(p, sta.need) for c, p in CORN.items()}


def pin_names(t, lib):
    return set(lib[0][t]["pins"])


def evaluate(cells):
    r = {c: sta.run_corner(c, CORN[c], cells=cells, libv=LIBS[c], write=False, period=PER[c]) for c in CORN}
    setup = min(r[c]["res"]["setup"]["wns"] for c in r)
    rec = min((r[c]["res"]["recovery"]["wns"] for c in r if r[c]["res"]["recovery"]), default=0)
    hold = min(r[c]["res"]["hold"]["wns"] for c in r)
    rem = min((r[c]["res"]["removal"]["wns"] for c in r if r[c]["res"]["removal"]), default=0)
    drv = sum(len(r[c]["drv"]) for c in r)
    tns = sum(r[c]["res"][k]["tns"] for c in r for k in ("setup", "recovery") if r[c]["res"][k])
    return r, {"setup": min(setup, rec), "hold": min(hold, rem), "drv": drv, "tns": tns}


def score(m):
    # uu tien: khong vi pham hold; roi DRV; roi WNS setup; roi TNS (de tien khi nhieu duong cung slack)
    return (round(min(m["hold"], 0), 4), -m["drv"], round(min(m["setup"], 0), 4), round(m["tns"], 4))


cells = [dict(c, pins=dict(c["pins"])) for c in sta.insts]
r0, m0 = evaluate(cells)
log = [f"Ban dau: setup/recovery WNS {m0['setup']:.3f} ns, hold/removal WNS {m0['hold']:.3f} ns, DRV {m0['drv']}"]

# ---------------------------------------------------------------- 1. fanout
maxfo = sta.SDC.get("max_fanout", 16)
sinks = {}
for c in cells:
    for p, n in c["pins"].items():
        pm = LIBS[SLOW][0][c["type"]]["pins"].get(p)
        if pm and pm["dir"] == "input":
            sinks.setdefault(n, []).append((c, p))
new_bufs = []
k = 0
used_inst = {c["inst"] for c in cells}
used_net = {n_ for c in cells for n_ in c["pins"].values()}


def fresh(base, used):
    """Ten chua dung trong netlist (netlist scan co the da chua rpr_* tu lan repair truoc)."""
    name, i = base, 0
    while name in used:
        i += 1
        name = f"{base}_r{i}"
    used.add(name)
    return name


for net, sk in sorted(sinks.items()):
    if net == "clk" or len(sk) <= maxfo:
        continue
    groups = [sk[i:i + maxfo] for i in range(0, len(sk), maxfo)]
    for gi, grp in enumerate(groups):
        nn = fresh(f"{net.replace('[', '_').replace(']', '')}_fo{gi}", used_net)
        b = {"type": "sky130_fd_sc_hd__buf_8", "inst": fresh(f"rpr_fo{k}", used_inst), "pins": {"A": net, "X": nn}}
        k += 1
        for c, p in grp:
            c["pins"][p] = nn
        new_bufs.append((b, nn))
    log.append(f"Buffer fanout: net {net} co {len(sk)} tai -> {len(groups)} buffer buf_8 (<= {maxfo} tai/buffer)")
cells += [b for b, _ in new_bufs]
r1, m1 = evaluate(cells)
log.append(f"Sau buffer fanout: setup {m1['setup']:.3f}, hold {m1['hold']:.3f}, DRV {m1['drv']}")

# ---------------------------------------------------------------- 2. nuoc di
for x in ("sky130_fd_sc_hd__inv_1", "sky130_fd_sc_hd__inv_2", "sky130_fd_sc_hd__inv_4"):
    sta.need.add(x)
for nn_ in [f"sky130_fd_sc_hd__{t_}_{k}" for t_ in ("dfrtp", "sdfrtp") for k in (1, 2, 4)]:
    sta.need.add(nn_)
LIBS = {c: sta.load_liberty(p_, sta.need) for c, p_ in CORN.items()}


def clone(cl):
    return [dict(c, pins=dict(c["pins"])) for c in cl]


def mv_size(cl, inst, t2):
    n = clone(cl)
    for c in n:
        if c["inst"] == inst:
            c["type"] = t2
    return n


s2r_count = [0]


def mv_set2reset(cl, inst):
    n = clone(cl)
    c = next(x for x in n if x["inst"] == inst)
    q, d = c["pins"]["Q"], c["pins"]["D"]
    base = re.sub(r"\W", "_", q).strip("_")
    ui = {x["inst"] for x in n}
    un = {v for x in n for v in x["pins"].values()}
    qn, dn = fresh(f"{base}_rn", un), fresh(f"{base}_dn", un)
    drive = family(c["type"])[1]
    scan = c["type"].startswith("sky130_fd_sc_hd__sdfstp_")
    newp = {"CLK": c["pins"]["CLK"], "D": dn, "Q": qn, "RESET_B": c["pins"]["SET_B"]}
    if scan:                    # scan FF: dao ca SCD de chuoi scan van thay dung gia tri qua inverter Q
        scdn = fresh(f"{base}_scdn", un)
        newp.update({"SCD": scdn, "SCE": c["pins"]["SCE"]})
        n.append({"type": "sky130_fd_sc_hd__inv_1", "inst": fresh(f"rpr_s2r_{base}_scd", ui), "pins": {"A": c["pins"]["SCD"], "Y": scdn}})
    c["type"] = f"sky130_fd_sc_hd__{'sdfrtp' if scan else 'dfrtp'}_{drive}"
    c["pins"] = newp
    n.append({"type": "sky130_fd_sc_hd__inv_1", "inst": fresh(f"rpr_s2r_{base}_d", ui), "pins": {"A": d, "Y": dn}})
    n.append({"type": "sky130_fd_sc_hd__inv_2", "inst": fresh(f"rpr_s2r_{base}_q", ui), "pins": {"A": qn, "Y": q}})
    return n


DEC = {"or": ("or2", "or2", "X"), "and": ("and2", "and2", "X"),
       "nor": ("or2", "nor2", "Y"), "nand": ("and2", "nand2", "Y")}
for x in ("or2", "and2", "nor2", "nand2"):
    for k in (1, 2, 4):
        if f"sky130_fd_sc_hd__{x}_{k}" in all_cells:
            sta.need.add(f"sky130_fd_sc_hd__{x}_{k}")
LIBS = {c: sta.load_liberty(p_, sta.need) for c, p_ in CORN.items()}


def mv_decompose(cl, inst):
    """or3/or4/and3/and4/nor3/nor4/nand3/nand4 -> cay cong 2 dau vao cung ham."""
    n = clone(cl)
    c = next(x for x in n if x["inst"] == inst)
    m = re.match(r"sky130_fd_sc_hd__(or|and|nor|nand)([34])_(\d+)$", c["type"])
    inner, last, outp = DEC[m.group(1)]
    ins = [c["pins"][p_] for p_ in "ABCD"[: int(m.group(2))]]
    out = c["pins"][outp]
    ui = {x["inst"] for x in n}
    un = {v for x in n for v in x["pins"].values()}
    k = 0
    while len(ins) > 2:
        nxt = []
        for i in range(0, len(ins) - 1, 2):
            nn = fresh(f"{inst.strip('_')}_dec{k}", un)
            n.append({"type": f"sky130_fd_sc_hd__{inner}_2", "inst": fresh(f"rpr_dec_{inst.strip('_')}_{k}", ui),
                      "pins": {"A": ins[i], "B": ins[i + 1], "X": nn}})
            nxt.append(nn)
            k += 1
        if len(ins) % 2:
            nxt.append(ins[-1])
        ins = nxt
    c["type"] = f"sky130_fd_sc_hd__{last}_2"
    c["pins"] = {"A": ins[0], "B": ins[1], outp: out}
    return n


cur_r, cur_m = r1, m1
nsize, ns2r, ndec = 0, 0, 0
for it in range(80):
    if cur_m["setup"] >= 0 and cur_m["hold"] >= 0 and cur_m["drv"] == 0:
        break
    by_inst = {c["inst"]: c for c in cells}
    cand = []
    for c in CORN:
        cand += cur_r[c]["viol_insts"] + cur_r[c]["drv_insts"]
    cand = [x for x in dict.fromkeys(cand) if x in by_inst]
    best = None
    for inst in cand:
        c = by_inst[inst]
        trials = []
        b_, n_ = family(c["type"])
        for k2 in sorted(x for x in sizes.get(b_, []) if x > n_):
            t2 = f"{b_}_{k2}"
            if t2 in sta.need and pin_names(t2, LIBS[SLOW]) == pin_names(c["type"], LIBS[SLOW]):
                trials.append((f"{inst} {c['type'][16:]} -> {t2[16:]}", "size", lambda cl, i=inst, t=t2: mv_size(cl, i, t)))
        if re.match(r"sky130_fd_sc_hd__(or|and|nor|nand)[34]_\d+$", c["type"]):
            trials.append((f"{inst} {c['type'][16:]} -> cay cong 2 dau vao", "dec",
                           lambda cl, i=inst: mv_decompose(cl, i)))
        if re.match(r"sky130_fd_sc_hd__s?dfstp_", c["type"]):
            trials.append((f"{inst} {c['type'][16:]} -> inv+dfrtp+inv (Q {c['pins']['Q']})", "s2r",
                           lambda cl, i=inst: mv_set2reset(cl, i)))
        for desc, kind, fn_ in trials:
            tcells = fn_(cells)
            rr, mm = evaluate(tcells)
            if score(mm) > score(cur_m) and (best is None or score(mm) > score(best[2])):
                best = (desc, kind, mm, rr, tcells)
    if best is None:
        log.append(f"Vong {it}: khong con cai thien")
        break
    desc, kind, mm, rr, tcells = best
    log.append(f"Vong {it}: {desc}: setup WNS {mm['setup']:.3f} TNS {mm['tns']:.3f}, hold {mm['hold']:.3f}, DRV {mm['drv']}")
    nsize += kind == "size"
    ns2r += kind == "s2r"
    ndec += kind == "dec"
    cells, cur_r, cur_m = tcells, rr, mm

ok = cur_m["setup"] >= 0 and cur_m["hold"] >= 0 and cur_m["drv"] == 0

# ---------------------------------------------------------------- ghi netlist (sinh lai tu danh sach cell)
head = txt[: re.search(r"^\s*sky130_fd_sc_hd__\w+ \S+ \(", txt, re.M).start()]
known_nets = set(re.findall(r"^\s*(?:wire|input|output)\s+(?:\[\d+:0\]\s+)?(\S+);", head, re.M))
new_nets = []
for c in cells:
    for n in c["pins"].values():
        base = n.split("[")[0]
        if base not in known_nets and n not in new_nets and not n.startswith("1'b"):
            new_nets.append(n)


def vname(n):
    return n if re.fullmatch(r"[A-Za-z_]\w*(\[\d+\])?", n) else "\\" + n + " "


body = ["// Sau repair.py (buffer fanout + doi co + doi FF set->reset) - KHONG sua tay"]
body.append(head.rstrip("\n"))
body += [f"  wire {vname(n)};" for n in new_nets]
for c in cells:
    pins = ",\n".join(f"    .{p}({vname(n)})" for p, n in c["pins"].items())
    body.append(f"  {c['type']} {c['inst']} (\n{pins}\n  );")
body.append("endmodule")
NOUT.write_text("\n".join(body) + "\n", encoding="utf-8")

L = ["# Timing repair truoc layout (repair.py)", "",
     f"| Giai doan | Setup/recovery WNS (min 3 corner) | Hold/removal WNS | DRV |", "|---|---|---|---|",
     f"| Sau tong hop | {m0['setup']:.3f} ns | {m0['hold']:.3f} ns | {m0['drv']} |",
     f"| Sau buffer fanout | {m1['setup']:.3f} ns | {m1['hold']:.3f} ns | {m1['drv']} |",
     f"| Sau {nsize} lan doi co + {ns2r} FF set->reset + {ndec} phan ra cong | {cur_m['setup']:.3f} ns | {cur_m['hold']:.3f} ns | {cur_m['drv']} |",
     "", "## Nhat ky", ""] + [f"- {x}" for x in log] + ["", "REPAIR_PASSED" if ok else "REPAIR_FAILED"]
REP.write_text("\n".join(L) + "\n", encoding="utf-8")
print("\n".join(log))
print("REPAIR_PASSED" if ok else "REPAIR_FAILED")
sys.exit(0 if ok else 1)
