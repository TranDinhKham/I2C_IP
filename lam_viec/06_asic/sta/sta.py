#!/usr/bin/env python3
"""
sta.py - Phan tich thoi gian tinh (STA) truoc layout cho netlist sky130 cua i2c_master

  python 06_asic/sta/sta.py <netlist.v> <sdc> <thu_muc_ra> <ten_corner>=<liberty> [...]

Tu viet (khong co OpenSTA tren Windows). Mo hinh:
- Tre / slew: bang NLDM 2 chieu cua liberty (truc theo lu_table_template), noi suy
  song tuyen, ngoai suy tuyen tinh ngoai bien. Canh len/xuong rieng, theo
  timing_sense (positive / negative / non_unate). Max (setup) va min (hold) rieng.
- Tai cua net = tong 'capacitance' chan vao + set_load cho cong ra. KHONG co tai day
  (truoc layout, khong wire load model) -> ghi ro trong bao cao.
- Clock ly tuong (truoc CTS): toi chan CLK luc 0, slew = set_clock_transition,
  uncertainty setup/hold theo SDC.
- Diem dau: cong vao (input delay + tre/slew cua driving cell buf_2), Q cua FF
  (cung clk->Q 'rising_edge'). Diem cuoi:
    setup/hold   tai chan D (timing_type setup_rising / hold_rising)
    recovery/removal tai RESET_B / SET_B (recovery_rising / removal_rising)
    cong ra voi output delay.
- false path theo SDC (set_false_path -from / -to cong).
- DRV: max transition (SDC va liberty), max capacitance (liberty), max fanout (SDC).
- Cong suat: ro ri (cell_leakage_power) + noi tai (bang internal_power, pJ/chuyen
  trang thai) + chuyen mach (C V^2 f / 2 moi chuyen trang thai). Hoat dong: clock
  2 chuyen/chu ky, du lieu alpha (mac dinh 0.1 chuyen/chu ky) -> chi la UOC LUONG.
SDC: doc dung tap lenh trong 06_asic/constraints/i2c_master.sdc (bien set, expr).
Ra: sta_<corner>.rpt, sta.md, sta.json; exit 0 khi moi corner setup/hold/recovery/
removal WNS >= 0 va khong vi pham DRV.
"""
import json
import os
import math
import re
import sys
from collections import defaultdict
from pathlib import Path

ALPHA = 0.1
ACT = {}                       # net -> chuyen/chu ky, tu file STA_ACT (gen_act_probe.py)


def load_act(path):
    """File cua act_probe: 'CYCLES n' roi '<net> <so_lan_doi>'."""
    lines = Path(path).read_text(encoding="utf-8").splitlines()
    cyc = int(lines[0].split()[1])
    out = {}
    for ln in lines[1:]:
        if ln.strip():
            n, k = ln.split()
            out[n] = int(k) / cyc
    return out, cyc


OUT = Path(".")


# =============================================================== liberty parser
TOK = re.compile(r'\s*(?:(/\*.*?\*/)|(\\\n)|("(?:[^"\\]|\\.)*")|([{}();:,])|([^\s{}();:,"]+))', re.S)


def tokenize(s):
    out, i = [], 0
    while i < len(s):
        m = TOK.match(s, i)
        if not m or m.end() == i:
            break
        i = m.end()
        if m.group(1) or m.group(2):
            continue
        out.append(m.group(3) or m.group(4) or m.group(5))
    return out


def parse_group(tk, i):
    """tk[i] = ten nhom; tra ve (dict, i_moi)."""
    name = tk[i]
    assert tk[i + 1] == "(", (name, tk[i:i + 5])
    j = i + 2
    args = []
    while tk[j] != ")":
        if tk[j] != ",":
            args.append(tk[j].strip('"'))
        j += 1
    j += 1
    g = {"type": name, "args": args, "attrs": {}, "groups": []}
    if tk[j] == ";":
        return g, j + 1
    assert tk[j] == "{"
    j += 1
    while tk[j] != "}":
        key = tk[j]
        if tk[j + 1] == ":":
            val = tk[j + 2].strip('"')
            g["attrs"][key] = val
            j += 3
            if j < len(tk) and tk[j] == ";":
                j += 1
        elif tk[j + 1] == "(":
            k = j + 2
            depth = 1
            while depth:
                depth += tk[k] == "("
                depth -= tk[k] == ")"
                k += 1
            if tk[k] == "{":
                sub, j = parse_group(tk, j)
                g["groups"].append(sub)
            else:
                vals = [t.strip('"') for t in tk[j + 2:k - 1] if t != ","]
                g["attrs"].setdefault(key, vals)
                j = k + (1 if tk[k] == ";" else 0)
        else:
            j += 1
    return g, j + 1


def floats(v):
    if isinstance(v, list):
        v = ",".join(v)
    return [float(x) for x in re.split(r"[,\s]+", v.strip()) if x]


class Table:
    def __init__(self, g, templates):
        tpl = templates.get(g["args"][0] if g["args"] else "", {})
        self.var = [tpl.get("variable_1"), tpl.get("variable_2")]
        self.i1 = floats(g["attrs"].get("index_1", tpl.get("index_1", "0")))
        i2 = g["attrs"].get("index_2", tpl.get("index_2"))
        self.i2 = floats(i2) if i2 else None
        vals = g["attrs"]["values"]
        rows = [floats(r) for r in (vals if isinstance(vals, list) else [vals])]
        self.v = rows

    @staticmethod
    def _seg(ix, x):
        if len(ix) == 1:
            return 0, 0, 0.0
        k = 0
        while k < len(ix) - 2 and x > ix[k + 1]:
            k += 1
        t = (x - ix[k]) / (ix[k + 1] - ix[k])
        return k, k + 1, t

    def lookup(self, **kw):
        a = kw[self.var[0]] if self.var[0] in kw else 0.0
        if self.i2 is None:
            row = self.v[0] if len(self.v) == 1 else [r[0] for r in self.v]
            k0, k1, t = self._seg(self.i1, a)
            return row[k0] + t * (row[k1] - row[k0])
        b = kw[self.var[1]] if self.var[1] in kw else 0.0
        r0, r1, ta = self._seg(self.i1, a)
        c0, c1, tb = self._seg(self.i2, b)
        q00, q01, q10, q11 = self.v[r0][c0], self.v[r0][c1], self.v[r1][c0], self.v[r1][c1]
        return (q00 * (1 - ta) * (1 - tb) + q01 * (1 - ta) * tb + q10 * ta * (1 - tb) + q11 * ta * tb)


def load_liberty(path, need):
    txt = Path(path).read_text(encoding="utf-8", errors="replace")
    head = txt[: txt.find("\n    cell (")]
    templates = {}
    for m in re.finditer(r'(lu_table_template|power_lut_template)\s*\(\s*"?(\w+)"?\s*\)\s*\{(.*?)\n\s*\}', head, re.S):
        body = m.group(3)
        d = {}
        for k in ("variable_1", "variable_2"):
            mm = re.search(k + r'\s*:\s*"?(\w+)"?', body)
            if mm:
                d[k] = mm.group(1)
        for k in ("index_1", "index_2"):
            mm = re.search(k + r'\s*\(\s*"([^"]*)"', body)
            if mm:
                d[k] = mm.group(1)
        templates[m.group(2)] = d
    vdd = float(re.search(r"operating_conditions[^{]*\{[^}]*?voltage\s*:\s*([\d.]+)", txt, re.S).group(1))
    cells = {}
    starts = [(m.group(1), m.start()) for m in re.finditer(r'\n\s*cell\s*\(\s*"(sky130_fd_sc_hd__\w+)"\s*\)', txt)]
    for k, (name, st) in enumerate(starts):
        if name not in need or name in cells:
            continue
        en = starts[k + 1][1] if k + 1 < len(starts) else len(txt)
        tk = tokenize(txt[st:en])
        g, _ = parse_group(tk, 0)
        cells[name] = cell_model(g, templates)
    return cells, vdd


def cell_model(g, templates):
    c = {"pins": {}, "leak": float(g["attrs"].get("cell_leakage_power", 0)), "seq": False,
         "area": float(g["attrs"].get("area", 0))}
    for sub in g["groups"]:
        if sub["type"] == "ff":
            c["seq"] = True
        if sub["type"] != "pin":
            continue
        p = {"dir": sub["attrs"].get("direction"), "cap": float(sub["attrs"].get("capacitance", 0)),
             "max_cap": float(sub["attrs"]["max_capacitance"]) if "max_capacitance" in sub["attrs"] else None,
             "max_tran": float(sub["attrs"]["max_transition"]) if "max_transition" in sub["attrs"] else None,
             "arcs": [], "power": []}
        for t in sub["groups"]:
            if t["type"] == "timing":
                arc = {"from": t["attrs"].get("related_pin"), "type": t["attrs"].get("timing_type", "combinational"),
                       "sense": t["attrs"].get("timing_sense", "non_unate")}
                for tg in t["groups"]:
                    arc[tg["type"]] = Table(tg, templates)
                p["arcs"].append(arc)
            elif t["type"] == "internal_power":
                pw = {"from": t["attrs"].get("related_pin")}
                for tg in t["groups"]:
                    if tg["type"] in ("rise_power", "fall_power"):
                        pw[tg["type"]] = Table(tg, templates)
                p["power"].append(pw)
        c["pins"][sub["args"][0]] = p
    return c


# =============================================================== netlist + SDC
def norm(n):
    return n.replace("\\", "").replace(" ", "")


ports, insts, need, SDC = {}, [], set(), {}


def parse_netlist(path):
    ntxt = Path(path).read_text(encoding="utf-8")
    prt = {"input": [], "output": []}
    for d, r, n in re.findall(r"^\s*(input|output)\s+(?:\[(\d+):0\]\s+)?(\w+);", ntxt, re.M):
        prt[d] += [f"{n}[{i}]" for i in range(int(r) + 1)] if r else [n]
    cl = []
    for typ, inst, body in re.findall(r"^\s*(sky130_fd_sc_hd__\w+) (\S+) \((.*?)\n\s*\);", ntxt, re.M | re.S):
        cl.append({"type": typ, "inst": inst,
                   "pins": {p_: norm(v.strip()) for p_, v in re.findall(r"\.(\w+)\(([^()]*)\)", body)}})
    return prt, cl


def init(netf, sdcf, extra_cells=()):
    """Nap netlist + SDC vao bien toan cuc (dung lai duoc tu repair.py)."""
    global ports, insts, need, SDC
    ports, insts = parse_netlist(netf)
    SDC = sdc_parse(sdcf)
    need = ({c["type"] for c in insts} | {"sky130_fd_sc_hd__buf_2"} | set(extra_cells)
            | set(SDC.get("ff_driven", {}).values()))


def sdc_parse(path):
    var = {}
    out = {"in_delay": {}, "out_delay": {}, "false_from": set(), "false_to": set()}

    def ports_of(expr):
        e = expr.strip()
        m = re.match(r"^\[get_ports\s+(.*)\]$", e)
        if m:
            e = m.group(1)
        names = re.findall(r"[\w\[\]\*]+", e.strip("{} "))
        res = []
        allp = ports["input"] + ports["output"]
        for n in names:
            rx = re.compile("^" + re.escape(n).replace(r"\*", r"\d+") + "$")
            res += [p for p in allp if rx.match(p) or p.split("[")[0] == n]
        return res

    def val(tok):
        tok = tok.strip()
        if tok.startswith("$"):
            return var[tok[1:]]
        m = re.match(r"\[expr\s*\{(.*)\}\]", tok)
        if m:
            e = re.sub(r"\$(\w+)", lambda x: str(var[x.group(1)]), m.group(1))
            return float(eval(e))
        return float(tok)

    out["ff_driven"] = {}
    for raw in Path(path).read_text(encoding="utf-8").splitlines():
        mdir = re.match(r"\s*#\s*STA_DRIVEN_BY_FF\s+(\S+)\s+(\S+)", raw)
        if mdir:            # cong duoc lai boi Q cua 1 FF cung clk (theo tung corner)
            out["ff_driven"][mdir.group(1)] = mdir.group(2)
            continue
        ln = raw.split("#")[0].strip()
        if not ln:
            continue
        m = re.match(r"set (\w+)\s+(.*)$", ln)
        if m and not m.group(2).startswith("[get_ports"):
            try:
                var[m.group(1)] = val(m.group(2))
            except Exception:
                pass
            continue
        if m:
            var[m.group(1)] = ports_of(m.group(2))
            continue
        if ln.startswith("create_clock"):
            out["period"] = val(re.search(r"-period\s+(\S+)", ln).group(1))
        elif ln.startswith("set_clock_uncertainty"):
            k = "unc_setup" if "-setup" in ln else "unc_hold"
            out[k] = float(re.search(r"(-?[\d.]+)\s*\[get_clocks", ln).group(1))
        elif ln.startswith("set_clock_transition"):
            out["clk_tran"] = float(re.search(r"set_clock_transition\s+([\d.]+)", ln).group(1))
        elif ln.startswith(("set_input_delay", "set_output_delay")):
            key = "in_delay" if ln.startswith("set_input") else "out_delay"
            mm = re.search(r"-(max|min)\s+(\S+)\s+(.*)$", ln)
            target = mm.group(3)
            plist = var[target[1:]] if target.startswith("$") else ports_of(target)
            for p in plist:
                out[key].setdefault(p, {})[mm.group(1)] = val(mm.group(2))
        elif ln.startswith("set_false_path"):
            mm = re.search(r"-(from|to)\s+(.*)$", ln)
            out["false_" + mm.group(1)].update(ports_of(mm.group(2)))
        elif ln.startswith("set_driving_cell"):
            out["drive_cell"] = re.search(r"-lib_cell\s+(\S+)", ln).group(1)
            out["drive_pin"] = re.search(r"-pin\s+(\S+)", ln).group(1)
        elif ln.startswith("set_load"):
            out["load"] = float(re.search(r"set_load\s+([\d.]+)", ln).group(1))
        elif ln.startswith("set_max_transition"):
            out["max_tran"] = float(re.search(r"set_max_transition\s+([\d.]+)", ln).group(1))
        elif ln.startswith("set_max_fanout"):
            out["max_fanout"] = int(re.search(r"set_max_fanout\s+(\d+)", ln).group(1))
    return out




# =============================================================== STA mot corner
def split_corner(spec):
    """'liberty@chu_ky' -> (liberty, chu_ky hoac None)."""
    if "@" in spec:
        a, b = spec.rsplit("@", 1)
        return a, float(b)
    return spec, None


def run_corner(cname, libpath, cells=None, libv=None, write=True, period=None):
    insts = cells if cells is not None else globals()["insts"]
    libpath, p2 = split_corner(libpath)
    period = period if period is not None else p2
    LIB, VDD = libv if libv else load_liberty(libpath, need)
    per = period if period is not None else SDC["period"]
    clk_tran = SDC.get("clk_tran", 0.0)
    # tai net + fanout
    load = defaultdict(float)
    fanout = defaultdict(list)
    for c in insts:
        for p, n in c["pins"].items():
            pm = LIB[c["type"]]["pins"].get(p)
            if pm and pm["dir"] == "input":
                load[n] += pm["cap"]
                fanout[n].append((c, p))
    for p in ports["output"]:
        load[p] += SDC.get("load", 0.0)
        fanout[p].append(({"inst": "PORT", "type": "PORT"}, p))
    driver = {}
    for c in insts:
        for p, n in c["pins"].items():
            pm = LIB[c["type"]]["pins"].get(p)
            if pm and pm["dir"] == "output":
                driver[n] = (c, p)
    # gia tri: arr[mode][net][edge] = (thoi_gian, slew, (net_truoc, canh_truoc, mo_ta))
    INF = float("inf")
    arr = {"max": defaultdict(dict), "min": defaultdict(dict)}

    def better(mode, a, b):
        return a > b if mode == "max" else a < b

    def setv(mode, net, edge, t, s, pred):
        cur = arr[mode][net].get(edge)
        if cur is None or better(mode, t, cur[0]):
            arr[mode][net][edge] = (t, s, pred)

    # cong do FF ngoai lai (chi thi STA_DRIVEN_BY_FF): toi = clk->Q cua FF do o CHINH corner nay
    for p, ffcell in SDC.get("ff_driven", {}).items():
        a = next(x for x in LIB[ffcell]["pins"]["Q"]["arcs"] if x["type"] == "rising_edge")
        for mode in ("max", "min"):
            for e, td, ts in (("r", "cell_rise", "rise_transition"), ("f", "cell_fall", "fall_transition")):
                d = a[td].lookup(input_net_transition=clk_tran, total_output_net_capacitance=load[p])
                sl = a[ts].lookup(input_net_transition=clk_tran, total_output_net_capacitance=load[p])
                setv(mode, p, e, d, sl, (None, None, f"cong {p} lai boi {ffcell[16:]}/CLK -> Q (bo dong bo reset ngoai)"))
    # cong vao: input delay + driving cell
    dc = LIB[SDC["drive_cell"]]["pins"][SDC["drive_pin"]]["arcs"][0]
    for p in ports["input"]:
        if p == "clk" or p in SDC["false_from"] or p in SDC.get("ff_driven", {}):
            continue
        idl = SDC["in_delay"].get(p)
        if not idl:
            continue
        for mode in ("max", "min"):
            base = idl.get(mode, idl.get("max", 0.0))
            for e, tbl_d, tbl_s in (("r", "cell_rise", "rise_transition"), ("f", "cell_fall", "fall_transition")):
                d = dc[tbl_d].lookup(input_net_transition=0.0, total_output_net_capacitance=load[p])
                s = dc[tbl_s].lookup(input_net_transition=0.0, total_output_net_capacitance=load[p])
                setv(mode, p, e, base + d, s, (None, None, f"cong vao {p} (input delay {base} + {SDC['drive_cell']})"))
    # FF: clk -> Q
    ffs = [c for c in insts if LIB[c["type"]]["seq"]]
    for c in ffs:
        qp = LIB[c["type"]]["pins"]["Q"]
        for a in qp["arcs"]:
            if a["type"] != "rising_edge":
                continue
            qn = c["pins"]["Q"]
            for mode in ("max", "min"):
                for e, td, ts in (("r", "cell_rise", "rise_transition"), ("f", "cell_fall", "fall_transition")):
                    if td in a:
                        d = a[td].lookup(input_net_transition=clk_tran, total_output_net_capacitance=load[qn])
                        s = a[ts].lookup(input_net_transition=clk_tran, total_output_net_capacitance=load[qn])
                        setv(mode, qn, e, d, s, (None, None, f"{c['inst']}/CLK -> Q ({c['type'][16:]})"))
    # thu tu topo cell to hop
    comb = [c for c in insts if not LIB[c["type"]]["seq"]]
    known = set(arr["max"]) | set(ports["input"])
    order, pend = [], comb
    while pend:
        rest = []
        for c in pend:
            ins = [n for p, n in c["pins"].items() if LIB[c["type"]]["pins"].get(p, {}).get("dir") == "input"]
            if all(n in known for n in ins):
                order.append(c)
                known.update(n for p, n in c["pins"].items() if LIB[c["type"]]["pins"].get(p, {}).get("dir") == "output")
            else:
                rest.append(c)
        if len(rest) == len(pend):
            raise SystemExit("vong to hop")
        pend = rest
    # lan truyen
    for c in order:
        cm = LIB[c["type"]]
        for op, on in c["pins"].items():
            pm = cm["pins"].get(op)
            if not pm or pm["dir"] != "output":
                continue
            for a in pm["arcs"]:
                if a["type"] not in ("combinational",):
                    continue
                inn = c["pins"].get(a["from"])
                if inn is None:
                    continue
                for mode in ("max", "min"):
                    for ie, (it, isl, _) in list(arr[mode].get(inn, {}).items()):
                        outs = {"positive_unate": [ie], "negative_unate": ["f" if ie == "r" else "r"]}.get(a["sense"], ["r", "f"])
                        for oe in outs:
                            td, ts = ("cell_rise", "rise_transition") if oe == "r" else ("cell_fall", "fall_transition")
                            if td not in a:
                                continue
                            d = a[td].lookup(input_net_transition=isl, total_output_net_capacitance=load[on])
                            s = a[ts].lookup(input_net_transition=isl, total_output_net_capacitance=load[on])
                            setv(mode, on, oe, it + d, s, (inn, ie, f"{c['inst']}/{a['from']} -> {op} ({c['type'][16:]})"))

    # ---- kiem tra
    checks = []

    def path_of(mode, net, edge):
        steps = []
        while net is not None:
            t, s, (pn, pe, desc) = arr[mode][net][edge]
            steps.append((desc, net, edge, t, s))
            net, edge = pn, pe
        return list(reversed(steps))

    for c in ffs:
        cm = LIB[c["type"]]
        for pin, pm in cm["pins"].items():
            if pm["dir"] != "input" or pin == "CLK":
                continue
            n = c["pins"].get(pin)
            if n is None or n not in arr["max"]:
                continue
            for a in pm["arcs"]:
                typ = a["type"]
                if typ not in ("setup_rising", "hold_rising", "recovery_rising", "removal_rising"):
                    continue
                is_setup = typ in ("setup_rising", "recovery_rising")
                mode = "max" if is_setup else "min"
                for e, (t, s, _) in arr[mode][n].items():
                    tbl = a.get("rise_constraint" if e == "r" else "fall_constraint")
                    if tbl is None:
                        continue
                    req_c = tbl.lookup(related_pin_transition=clk_tran, constrained_pin_transition=s)
                    if is_setup:
                        slack = per - SDC.get("unc_setup", 0) - req_c - t
                    else:
                        slack = t - req_c - SDC.get("unc_hold", 0)
                    checks.append({"kind": typ.split("_")[0], "end": f"{c['inst']}/{pin} ({c['pins']['Q']})",
                                   "slack": slack, "arr": t, "req": req_c, "mode": mode, "net": n, "edge": e})
    for p in ports["output"]:
        if p in SDC["false_to"] or p not in SDC["out_delay"] or p not in arr["max"]:
            continue
        od = SDC["out_delay"][p]
        for e, (t, s, _) in arr["max"][p].items():
            checks.append({"kind": "setup", "end": f"cong ra {p}", "slack": per - SDC.get("unc_setup", 0) - od.get("max", 0) - t,
                           "arr": t, "req": od.get("max", 0), "mode": "max", "net": p, "edge": e})
        for e, (t, s, _) in arr["min"][p].items():
            checks.append({"kind": "hold", "end": f"cong ra {p}", "slack": t + od.get("min", 0) - SDC.get("unc_hold", 0),
                           "arr": t, "req": -od.get("min", 0), "mode": "min", "net": p, "edge": e})

    def summ(kind):
        cs = [x for x in checks if x["kind"] == kind]
        if not cs:
            return None
        w = min(cs, key=lambda x: x["slack"])
        tns = sum(min(0, x["slack"]) for x in cs)
        return {"n": len(cs), "wns": w["slack"], "tns": tns, "viol": sum(x["slack"] < 0 for x in cs), "worst": w}

    res = {k: summ(k) for k in ("setup", "hold", "recovery", "removal")}
    # DRV
    drv = []
    max_tr = SDC.get("max_tran", 1e9)
    for n, ed in arr["max"].items():
        for e, (t, s, _) in ed.items():
            if s > max_tr:
                drv.append(f"max_transition {n} {s:.3f} ns > {max_tr}")
    for n, (c, p) in driver.items():
        mc = LIB[c["type"]]["pins"][p]["max_cap"]
        if mc is not None and load[n] > mc:
            drv.append(f"max_capacitance {n} {load[n]:.4f} pF > {mc}")
        if len(fanout[n]) > SDC.get("max_fanout", 1e9):
            drv.append(f"max_fanout {n} {len(fanout[n])} > {SDC['max_fanout']}")
    worst_tran = max((s for ed in arr["max"].values() for (t, s, _) in ed.values()), default=0)
    worst_fo = max((len(v) for v in fanout.values()), default=0)
    # cong suat: alpha theo net tu mo phong (STA_ACT) neu co, nguoc lai ALPHA
    f = 1e3 / per
    fhz = f * 1e6
    leak = sum(LIB[c["type"]]["leak"] for c in insts) * 1e-9          # W (leakage_power_unit 1nW)
    clk_nets = {"clk"}

    def dyn(alpha):
        p_sw = 0.0
        p_int = 0.0
        for n, l in load.items():
            act = 2.0 if n in clk_nets else alpha(n)
            p_sw += 0.5 * act * fhz * (l * 1e-12) * VDD ** 2
        for c in insts:
            cm = LIB[c["type"]]
            for p, pm in cm["pins"].items():
                for pw in pm["power"]:
                    n = c["pins"].get(p)
                    if n is None:
                        continue
                    if pm["dir"] == "input":
                        act = 2.0 if n in clk_nets else alpha(n)
                        sl = clk_tran if n in clk_nets else 0.1
                        e_r = pw["rise_power"].lookup(input_transition_time=sl) if "rise_power" in pw else 0
                        e_f = pw["fall_power"].lookup(input_transition_time=sl) if "fall_power" in pw else 0
                    else:
                        act = alpha(n)
                        rin = c["pins"].get(pw["from"])
                        sl = 0.1
                        if rin is not None and rin in arr["max"] and arr["max"][rin]:
                            sl = max(v[1] for v in arr["max"][rin].values())
                        if pw["from"] == "CLK":
                            sl = clk_tran
                        kw = {"input_transition_time": sl, "total_output_net_capacitance": load[n]}
                        e_r = pw["rise_power"].lookup(**kw) if "rise_power" in pw else 0
                        e_f = pw["fall_power"].lookup(**kw) if "fall_power" in pw else 0
                    p_int += act / 2.0 * fhz * (e_r + e_f) * 1e-12
        return p_sw, p_int

    p_sw0, p_int0 = dyn(lambda n: ALPHA)
    if ACT:
        p_sw, p_int = dyn(lambda n: ACT.get(n, ALPHA))
        src = "mo phong"
    else:
        p_sw, p_int = p_sw0, p_int0
        src = f"alpha {ALPHA}"
    nmiss = sum(1 for n in load if n not in clk_nets and ACT and n not in ACT)
    power = {"leak_w": leak, "switch_w": p_sw, "internal_w": p_int, "total_w": leak + p_sw + p_int, "vdd": VDD,
             "source": src, "act_missing_nets": nmiss,
             "alpha01": {"switch_w": p_sw0, "internal_w": p_int0, "total_w": leak + p_sw0 + p_int0}}

    # bao cao chi tiet
    R = [f"STA corner {cname}  liberty {Path(libpath).name}  VDD {VDD} V", f"Chu ky {per} ns ({1e3 / per:.1f} MHz), uncertainty setup {SDC.get('unc_setup')} / hold {SDC.get('unc_hold')} ns, clock transition {clk_tran} ns", ""]
    for k in ("setup", "hold", "recovery", "removal"):
        s = res[k]
        if not s:
            continue
        R.append(f"== {k}: {s['n']} diem cuoi, WNS {s['wns']:.3f} ns, TNS {s['tns']:.3f} ns, vi pham {s['viol']}")
        w = s["worst"]
        R.append(f"   duong xau nhat -> {w['end']} canh {w['edge']}: toi luc {w['arr']:.3f} ns, rang buoc {w['req']:.3f} ns, slack {w['slack']:.3f} ns")
        for desc, net, e, t, sl in path_of(w["mode"], w["net"], w["edge"]):
            R.append(f"      {t:8.3f} ns  slew {sl:6.3f}  {net:<22} {e}  {desc}")
        R.append("")
    R.append(f"DRV: {len(drv)} vi pham; slew lon nhat {worst_tran:.3f} ns; fanout lon nhat {worst_fo}")
    R += [f"   {d}" for d in drv[:20]]
    R.append(f"Cong suat (uoc luong, {power['source']}; alpha {ALPHA} moi net: {power['alpha01']['total_w'] * 1e3:.4f} mW): ro ri {leak * 1e9:.2f} nW, noi tai {p_int * 1e3:.4f} mW, chuyen mach {p_sw * 1e3:.4f} mW, tong {power['total_w'] * 1e3:.4f} mW")
    if write:
        (OUT / f"sta_{cname}.rpt").write_text("\n".join(R) + "\n", encoding="utf-8")
    crit = path_of(res["setup"]["worst"]["mode"], res["setup"]["worst"]["net"], res["setup"]["worst"]["edge"])
    crit_insts = [d.split("/")[0] for d, *_ in crit if "/" in d]
    # cac duong setup vi pham (toi da 20) -> cell tren duong, cho repair
    viol_insts = []
    for x in sorted([x for x in checks if x["kind"] in ("setup", "recovery") and x["slack"] < 0], key=lambda x: x["slack"])[:20]:
        viol_insts += [d.split("/")[0] for d, *_ in path_of(x["mode"], x["net"], x["edge"]) if "/" in d]
    drv_insts = [driver[d.split()[1]][0]["inst"] for d in drv if d.split()[1] in driver]
    return {"per": per, "res": res, "drv": drv, "worst_tran": worst_tran, "worst_fanout": worst_fo, "power": power,
            "crit_cells": len(crit) - 1, "crit_start": crit[0][0], "crit_arr": res["setup"]["worst"]["arr"],
            "clkq": crit[0][3], "crit_insts": crit_insts, "viol_insts": viol_insts, "drv_insts": drv_insts}


# =============================================================== chay + bao cao
def main():
    global OUT
    NETF, SDCF, OUT = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    CORNERS = [x.split("=", 1) for x in sys.argv[4:]]
    OUT.mkdir(parents=True, exist_ok=True)
    init(NETF, SDCF)
    global ACT
    act_note = f"alpha du lieu {ALPHA} chuyen/chu ky (khong co STA_ACT)"
    if os.environ.get("STA_ACT"):
        ACT, cyc = load_act(os.environ["STA_ACT"])
        act_note = (f"alpha theo tung net tu mo phong GLS ({cyc} chu ky, file {Path(os.environ['STA_ACT']).name}); "
                    f"net khong co so lieu dung alpha {ALPHA}")
    allres = {}
    for cname, lp in CORNERS:
        allres[cname] = run_corner(cname, lp)
        r = allres[cname]["res"]
        print(f"[{cname}] setup WNS {r['setup']['wns']:.3f} ns  hold WNS {r['hold']['wns']:.3f} ns  "
              f"recovery {r['recovery']['wns'] if r['recovery'] else float('nan'):.3f}  removal {r['removal']['wns'] if r['removal'] else float('nan'):.3f}  DRV {len(allres[cname]['drv'])}")

    ok = all(all(v["res"][k] is None or v["res"][k]["wns"] >= 0 for k in ("setup", "hold", "recovery", "removal")) and not v["drv"]
             for v in allres.values())
    L = ["# STA truoc layout - i2c_master sky130 (sta.py tu viet)", "",
         f"Netlist `{NETF.name}`, SDC `{SDCF.name}` (chu ky SDC {SDC['period']} ns; moi corner dung chu ky muc tieu rieng), uncertainty setup {SDC.get('unc_setup')} / hold {SDC.get('unc_hold')} ns.",
         "Clock ly tuong (truoc CTS), KHONG co tai day (truoc layout).", "",
         "| Corner | Muc tieu | Setup WNS / TNS (ns) | Hold WNS / TNS (ns) | Recovery WNS | Removal WNS | DRV | Slew max (ns) | Fmax uoc luong |",
         "|---|---|---|---|---|---|---|---|---|"]
    for cname, v in allres.items():
        r = v["res"]
        fmax = 1e3 / (v["per"] - r["setup"]["wns"])
        fmt = lambda x: f"{x['wns']:.3f}" if x else "khong co"
        L.append(f"| {cname} | {1e3 / v['per']:.0f} MHz ({v['per']:.3f} ns) | {r['setup']['wns']:.3f} / {r['setup']['tns']:.3f} | {r['hold']['wns']:.3f} / {r['hold']['tns']:.3f} | "
                 f"{fmt(r['recovery'])} | {fmt(r['removal'])} | {len(v['drv'])} | {v['worst_tran']:.3f} | {fmax:.0f} MHz |")
    L += ["", "| Corner | Duong setup xau nhat | Diem dau | So tang cell | Ro ri | Noi tai | Chuyen mach | Tong (uoc luong) |",
          "|---|---|---|---|---|---|---|---|"]
    for cname, v in allres.items():
        pw = v["power"]
        L.append(f"| {cname} | {v['res']['setup']['worst']['end']} | {v['crit_start']} | {v['crit_cells']} | "
                 f"{pw['leak_w'] * 1e9:.2f} nW | {pw['internal_w'] * 1e3:.4f} mW | {pw['switch_w'] * 1e3:.4f} mW | {pw['total_w'] * 1e3:.4f} mW |")
    L += ["", f"Cong suat: {act_note}; clock 2 chuyen/chu ky. Truong hop xau (alpha {ALPHA} moi net): "
          + ", ".join(f"{c} {v['power']['alpha01']['total_w'] * 1e3:.4f} mW" for c, v in allres.items()) + ".",
          "Chi tiet duong: sta_<corner>.rpt", "", "STA_PASSED" if ok else "STA_FAILED"]
    (OUT / "sta.md").write_text("\n".join(L) + "\n", encoding="utf-8")
    js = {c: {"setup_wns": v["res"]["setup"]["wns"], "setup_tns": v["res"]["setup"]["tns"],
              "hold_wns": v["res"]["hold"]["wns"], "hold_tns": v["res"]["hold"]["tns"],
              "recovery_wns": v["res"]["recovery"]["wns"] if v["res"]["recovery"] else None,
              "removal_wns": v["res"]["removal"]["wns"] if v["res"]["removal"] else None,
              "drv": len(v["drv"]), "worst_tran": v["worst_tran"], "crit_arr": v["crit_arr"], "clkq": v["clkq"],
              "crit_start": v["crit_start"], "power_w": v["power"]} for c, v in allres.items()}
    js["passed"] = ok
    (OUT / "sta.json").write_text(json.dumps(js, indent=1), encoding="utf-8")
    print("STA_PASSED" if ok else "STA_FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
