#!/usr/bin/env python3
"""
review.py - Tu dong review ket qua mot lan chay chay_tat_ca.sh

  python 02_verif/scripts/review.py <thu_muc_ket_qua> <thu_muc_log_goc_da_nop>

Doi chieu 3 nguon:
  goc  = regression tren 01_rtl_goc (RTL da nop)
  moi  = regression tren 01_rtl     (RTL sau khi sua)
  nop  = log trong goi nop (02_verif/sim_result cua ban da nop)
Ghi <thu_muc_ket_qua>/BAO_CAO_REVIEW.md. Exit 0 neu moi muc deu DAT.
"""
import hashlib
import difflib
import re
import sys
from pathlib import Path

RES = Path(sys.argv[1]).resolve()
REF = Path(sys.argv[2]).resolve()
ROOT = Path(__file__).resolve().parents[2]
SEEDS = ["1", "42", "2026"]

rows = []          # (ma, noi dung kiem, ket qua, chi tiet)


def check(code, what, ok, detail=""):
    rows.append((code, what, bool(ok), detail))


def read(p):
    p = Path(p)
    return p.read_text(encoding="utf-8", errors="replace") if p.exists() else ""


def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest() if Path(p).exists() else "-"


def seed_facts(text):
    """Cac con so dac trung cua mot log tb_i2c_master."""
    m = re.search(r"ALL TESTS PASSED \((\d+) kiem tra\)", text)
    sva = re.search(r"SVA: (\d+) lan vi pham", text)
    fin = re.search(r"\$finish called at (\d+)", text)
    timing = {k: (int(s), int(e)) for k, s, e in
              re.findall(r"M1_TIMING (\w+)=\S+ \S+ samples=(\d+) errors=(\d+)", text)}
    w = re.search(r"REF_MODEL_REPORT_WAIT clk=(\d+)", text)
    return {
        "wait_clk": int(w.group(1)) if w else 0,
        "checks": int(m.group(1)) if m else None,
        "sva": int(sva.group(1)) if sva else None,
        "finish_ps": int(fin.group(1)) if fin else None,
        "timing": timing,
    }


# ---------------------------------------------------------------- R1 cong cu
tools = read(RES / "cong_cu.txt")
check("R1", "Cong cu co du (yosys, iverilog, vvp, verilator)",
      all(t in tools for t in ["Yosys", "Icarus", "Verilator"]), tools.strip().replace("\n", "; "))

# ---------------------------------------------------------------- R2 lint
lint = read(RES / "lint.log")
check("R2a", "Lint loi IP KHONG waiver: 0 canh bao",
      "PASS  lint IP (khong waiver): 0 canh bao" in lint)
check("R2b", "Lint toan bo (IP 4 cau hinh, IP+SVA, 2 top) + Yosys check, khong latch",
      "LINT PASSED" in lint, f"{lint.count('PASS  ')} muc PASS, {lint.count('FAIL  ')} muc FAIL")
check("R2c", "Ma nguon IP khong chua lint_off (waiver nam ngoai RTL)",
      "lint_off" not in read(ROOT / "01_rtl/i2c_master.v"))

# ---------------------------------------------------------------- R3 tuong duong
eq = read(RES / "equiv.log")
n_eq = len(re.findall(r"^PASS  SYS_CLK_HZ", eq, re.M))
check("R3a", "RTL moi tuong duong RTL goc o 3 cau hinh QDIV (250/2/1)",
      n_eq == 3 and "EQUIV PASSED" in eq, f"{n_eq}/3 cau hinh chung minh")
mut = read(RES / "equiv_mutant_control.log")
check("R3b", "Doi chung am: ban cai loi bi phep kiem tuong duong bat",
      re.search(r"[1-9]\d* are unproven", mut) is not None)

# ---------------------------------------------------------------- R4 regression
for tag in ["goc", "moi"]:
    s = read(RES / f"regress_{tag}/tom_tat.txt")
    nfail = len(re.findall(r"^FAIL", s, re.M))
    npass = len(re.findall(r"^PASS", s, re.M))
    check(f"R4-{tag}", f"Regression tren RTL {tag}: moi muc deu dat",
          "TAT CA DAT" in s and nfail == 0 and npass == 16, f"{npass} PASS / {nfail} FAIL")

# ---------------------------------------------------------------- R5-R7 tung seed
for sd in SEEDS:
    g = seed_facts(read(RES / f"regress_goc/ip_seed{sd}.log"))
    m = seed_facts(read(RES / f"regress_moi/ip_seed{sd}.log"))
    n = seed_facts(read(REF / f"01_hoi_quy/ip_seed{sd}.log"))
    check(f"R5-s{sd}", f"Seed {sd}: so phep kiem goc = moi = ban nop",
          g["checks"] is not None and g["checks"] == m["checks"] == n["checks"],
          f"goc={g['checks']} moi={m['checks']} nop={n['checks']}")
    check(f"R6-s{sd}", f"Seed {sd}: 0 vi pham trong 15 SVA (goc va moi)",
          g["sva"] == 0 and m["sva"] == 0, f"goc={g['sva']} moi={m['sva']}")
    terr = [k for d in (g, m) for k, (s, e) in d["timing"].items() if e != 0]
    check(f"R7a-s{sd}", f"Seed {sd}: monitor thoi gian UM10204 0 loi (5 nhom x 2 RTL)",
          len(g["timing"]) == 5 and len(m["timing"]) == 5 and not terr,
          f"nhom loi: {terr or 'khong'}")
    # TB moi goi ref_model.report() cho them wait_clk chu ky (10 ns) truoc $finish;
    # tru di de so voi ban nop. goc va moi dung cung TB nen phai trung tuyet doi.
    adj = (m["finish_ps"] - m["wait_clk"] * 10_000) if m["finish_ps"] is not None else None
    check(f"R7b-s{sd}", f"Seed {sd}: hanh vi trung tung chu ky: $finish goc = moi; (moi - cho report) = ban nop; so mau timing trung",
          g["finish_ps"] == m["finish_ps"] and adj == n["finish_ps"] and g["timing"] == m["timing"] == n["timing"],
          f"$finish goc={g['finish_ps']} moi={m['finish_ps']} (cho report {m['wait_clk']} clk -> {adj}) nop={n['finish_ps']} ps")

# ---------------------------------------------------------------- R8 probe/board
def probe_sig(text, pat):
    return re.findall(pat, text)


probes = [
    ("probe_param",   "01_hoi_quy/probe_param.log",   r"PARAM_PROBE_RESULT .*"),
    ("probe_stretch", "01_hoi_quy/probe_stretch.log", r"STRETCH_(?:RESULT|PROBE_PASSED) .*"),
    ("probe_reset",   "01_hoi_quy/probe_reset.log",   r"RESET_PROBE_SUMMARY .*"),
    ("board",         "01_hoi_quy/board.log",         r"BOARD TEST PASSED \(\d+ kiem tra\)"),
    ("board_reg",     "05_board_reg/board_reg.log",   r"BOARD REG TEST PASSED \(\d+ kiem tra\)"),
    ("timing_monitor_good", "01_hoi_quy/timing_monitor_good.log", r"M1_TIMING .*"),
]
for name, ref, pat in probes:
    g = probe_sig(read(RES / f"regress_goc/{name}.log"), pat)
    m = probe_sig(read(RES / f"regress_moi/{name}.log"), pat)
    n = probe_sig(read(REF / ref), pat)
    check(f"R8-{name}", f"{name}: dong ket qua goc = moi = ban nop",
          bool(g) and g == m == n, f"{len(g)} dong; vd: {g[-1] if g else '-'}")

# ---------------------------------------------------------------- R13 mo hinh chuan
def ref_facts(text):
    m = re.search(r"REF_MODEL giao_dich=(\d+) huy_do_reset=(\d+) so_sanh=(\d+) sai=(\d+)", text)
    return tuple(int(x) for x in m.groups()) if m else None


for sd in SEEDS:
    g = ref_facts(read(RES / f"regress_goc/ip_seed{sd}.log"))
    m = ref_facts(read(RES / f"regress_moi/ip_seed{sd}.log"))
    check(f"R13-s{sd}", f"Seed {sd}: mo hinh chuan 0 sai khac, goc = moi (so giao dich, so phep so sanh)",
          g is not None and g == m and g[0] > 0 and g[3] == 0
          and "REF_MODEL_PASSED" in read(RES / f"regress_moi/ip_seed{sd}.log"),
          f"giao_dich/huy/so_sanh/sai goc={g} moi={m}")
for tag in ["goc", "moi"]:
    t = read(RES / f"regress_{tag}/cov_extra.log")
    r = ref_facts(t)
    check(f"R14-{tag}", f"TB bo sung (reset + stretch o tung trang thai) dat tren RTL {tag}",
          "COV_EXTRA_PASSED" in t and r is not None and r[3] == 0, f"REF={r}")

# ---------------------------------------------------------------- R15 mutation
mu = read(RES / "mutants/mutants.md")
n_caught = len(re.findall(r"^\| M[1-9]\S* .*\| CO \|$", mu, re.M))
n_mut = len(re.findall(r"^\| M[1-9]", mu, re.M))
check("R15", "Mutation: RTL goc sach, mo hinh chuan bat MOI mutant",
      "MUTATION_PASSED" in mu and n_mut >= 8 and n_caught == n_mut and "sach (dung)" in mu,
      f"{n_caught}/{n_mut} mutant bi bat")

# ---------------------------------------------------------------- R16-R17 coverage
fc = read(RES / "fcov.md")
mt = re.search(r"Tong: (\d+)/(\d+) bin = ([\d.]+) %\*\*  \|  cung chuyen khong hop le: (\d+)", fc)
check("R16", "Functional coverage 100 % bin, 0 cung chuyen trang thai khong hop le",
      "FCOV_PASSED" in fc, f"{mt.group(1)}/{mt.group(2)} bin, illegal={mt.group(4)}" if mt else "khong co bao cao")
cc = read(RES / "code_cov/code_cov.md")
rows_cc = re.findall(r"^\| (line|branch|expr|toggle) \| (\d+) \| (\d+) \| ([\d.]+) %", cc, re.M)
check("R17", "Code coverage i2c_master.v dat nguong (line>=95, branch>=90, expr>=90, toggle>=90 %)",
      "CODE_COV_PASSED" in cc, ", ".join(f"{k} {p}%" for k, _, _, p in rows_cc) or "khong co bao cao")

# ---------------------------------------------------------------- R18-R20 Ngay 3
import json as _json
targets = _json.loads(read(ROOT / "00_doc/ppa_targets.json"))
asy = read(RES / "asic_syn/syn_sky130.md")
aj = _json.loads(read(RES / "asic_syn/syn_sky130.json") or "{}")
check("R18", "Tong hop sky130_fd_sc_hd dat moi muc tieu PPA (dien tich, FF, tre ss, ro ri, netlist sach)",
      "ASIC_SYN_PASSED" in asy,
      f"{aj.get('area_um2', 0):.0f} um2, {aj.get('cells')} cell, {aj.get('ff')} FF, "
      f"duong gang ss {aj.get('critical_path_ss_ps')} ps, ro ri tt {aj.get('leakage', {}).get('tt', {}).get('value', 0):.2f} nW")
rtl_txt = read(ROOT / "01_rtl/i2c_master.v")
ports = re.findall(r"^\s*(?:input|output)\s+(?:wire|reg)?\s*(?:\[[^\]]+\])?\s*(\w+)", rtl_txt, re.M)
sdc = "\n".join(l.split("#")[0] for l in read(ROOT / "06_asic/constraints/i2c_master.sdc").splitlines())
missing = [p_ for p_ in ports if not re.search(r"[\s{\[]" + p_ + r"(\[\*\])?[\s}\]]", sdc)]
check("R19", "SDC rang buoc moi cong cua i2c_master (clock, I/O delay, false path co ly do)",
      len(ports) >= 19 and not missing and "create_clock" in sdc and "set_driving_cell" in sdc and "set_load" in sdc,
      f"{len(ports)} cong, thieu: {missing or 'khong'}")
fp = targets["fpga_artix7"]

# ---------------------------------------------------------------- R21-R22 Ngay 4
lec = read(RES / "lec/lec.md")
check("R21", "LEC: RTL tuong duong netlist sky130 (moi diem chung minh) + doi chung am bi bat",
      "LEC_PASSED" in lec and "0 are unproven" in lec and "PASS - netlist cai loi" in lec,
      (re.search(r"Of those cells \d+ are proven and \d+ are unproven", lec) or [""])[0])
gls = read(RES / "gls/gls.md")
g1 = read(RES / "gls/gls_seed1.log")
r1 = read(RES / "regress_moi/ip_seed1.log")
gref, rref = ref_facts(g1), ref_facts(r1)
gchk = re.search(r"ALL TESTS PASSED \((\d+) kiem tra\)", g1)
rchk = re.search(r"ALL TESTS PASSED \((\d+) kiem tra\)", r1)
check("R22", "GLS netlist sky130: 3 luot dat (TB, mo hinh chuan, M1); seed 1 trung RTL (giao dich, so phep so sanh, so check = RTL - 1 check SVA)",
      "GLS_PASSED" in gls and gref is not None and rref is not None and gref[:3] == rref[:3] and gref[3] == 0
      and gchk is not None and rchk is not None and int(gchk.group(1)) == int(rchk.group(1)) - 1,
      f"GLS seed1 REF={gref} check={gchk.group(1) if gchk else '-'}; RTL REF={rref} check={rchk.group(1) if rchk else '-'}")

# ---------------------------------------------------------------- R23 Ngay 5 (DFT)
dft = read(RES / "dft/dft.md")
aj5 = _json.loads(read(RES / "dft/atpg/atpg.json") or "{}")
check("R23", "DFT: scan chain 76 FF, LEC scan tat = RTL, ATPG test coverage >= 95 %, moi vector dung tren netlist scan, doi chung am bi bat",
      "DFT_PASSED" in dft and "76 FF -> scan" in dft and "CHAIN_TEST N=76 checks=76 errors=0" in dft
      and "SCAN_ATPG patterns" in dft and aj5.get("test_coverage", 0) >= 95.0 and aj5.get("aborted", 1) == 0,
      f"FC {aj5.get('fault_coverage', 0):.2f} %, TC {aj5.get('test_coverage', 0):.2f} %, {aj5.get('patterns')} mau, "
      f"du thua {aj5.get('redundant')}")

# ---------------------------------------------------------------- R24 Ngay 6 (STA)
stam = read(RES / "sta/sta.md")
sj = {}
for kind in ("func", "scan"):
    sj[kind] = _json.loads(read(RES / f"sta/{kind}/sta.json") or "{}")
clk_t = targets["asic_sky130hd"]["clock_mhz_by_corner"]
detail = []
for kind in ("func", "scan"):
    for c in ("tt", "ss", "ff"):
        d = sj[kind].get(c, {})
        detail.append(f"{kind}/{c}@{clk_t[c]}MHz su {d.get('setup_wns', float('nan')):+.3f} ho {d.get('hold_wns', float('nan')):+.3f}")
rep_ok = "REPAIR_PASSED" in read(RES / "asic_syn/repair.md") and "REPAIR_PASSED" in read(RES / "dft/scan/repair.md")
pw = sj["scan"].get("tt", {}).get("power_w", {})
p_dyn = (pw.get("internal_w", 0) + pw.get("switch_w", 0)) * 1e3
p_max = targets["asic_sky130hd"]["dynamic_tt_mw_max"]
p_ok = pw.get("source") == "mo phong" and pw.get("act_missing_nets", 1) == 0 and 0 < p_dyn <= p_max
detail.append(f"P dong tt (scan, hoat dong tu GLS) {p_dyn:.4f} mW <= {p_max}")
check("R24", "STA 3 corner (muc tieu tung corner: tt/ff 100 MHz, ss 95 MHz): setup/hold/recovery/removal >= 0, 0 DRV, cong suat dong tt (hoat dong do bang GLS) <= muc tieu; repair dat tren netlist chuc nang va scan",
      "STA_PASSED" in stam and rep_ok and sj["func"].get("passed") and sj["scan"].get("passed") and p_ok,
      "; ".join(detail))

# ---------------------------------------------------------------- R9 formal
for tag in ["goc", "moi"]:
    f = read(RES / f"regress_{tag}/formal.log")
    check(f"R9-{tag}", f"Formal k-induction 15 assertion tren RTL {tag}",
          "Induction step proven: SUCCESS" in f)

# ---------------------------------------------------------------- R10 tong hop
def lut_ff(p):
    t = read(p)
    lut = sum(int(n) for n, _ in re.findall(r"^\s+(\d+)\s+.*?(LUT[1-6])\s*$", t, re.M))
    ff = sum(int(n) for n, _ in re.findall(r"^\s+(\d+)\s+.*?(FD[CPRS]E)\s*$", t, re.M))
    return lut, ff


ref_ff = {"ip": 76, "top": 85, "top_reg": 231}
for d in ["ip", "top", "top_reg"]:
    g = lut_ff(RES / f"yosys/goc_yosys_{d}_stat.rpt")
    m = lut_ff(RES / f"yosys/moi_yosys_{d}_stat.rpt")
    check(f"R10-{d}", f"Yosys synth_xilinx {d}: LUT/FF goc = moi, FF = bao cao ({ref_ff[d]})",
          g == m and g[1] == ref_ff[d] and g[0] > 0, f"goc={g[0]} LUT/{g[1]} FF, moi={m[0]} LUT/{m[1]} FF")

lut, ff = lut_ff(RES / "yosys/moi_yosys_ip_stat.rpt")
check("R20", f"Tai nguyen FPGA (Yosys synth_xilinx) trong muc tieu: LUT <= {fp['lut_max']}, FF <= {fp['ff_max']}",
      0 < lut <= fp["lut_max"] and 0 < ff <= fp["ff_max"], f"{lut} LUT / {ff} FF (Vivado ban nop: 89 / 76)")

# ---------------------------------------------------------------- R11-R12 ma nguon
a = read(ROOT / "01_rtl_goc/i2c_master.v").splitlines()
b = read(ROOT / "01_rtl/i2c_master.v").splitlines()
diff = [l for l in difflib.unified_diff(a, b, "01_rtl_goc/i2c_master.v", "01_rtl/i2c_master.v", lineterm="", n=0)]
changed = [l for l in diff if l[:1] in "+-" and not l.startswith(("+++", "---"))]
check("R11", "Thay doi RTL nho (<= 10 dong) va chi o bo chia tan",
      0 < len(changed) <= 10 and all(("QDIV" in l or l[1:].strip().startswith("//")) for l in changed),
      f"{len(changed)} dong +/-")
check("R12a", "RTL goc trong 01_rtl_goc trung SHA256 voi ban nop (f7b87e1f...)",
      sha(ROOT / "01_rtl_goc/i2c_master.v").startswith("f7b87e1f2a0895a5"))
check("R12b", "File SVA khong bi sua (trung SHA ban nop 1a6c4595...)",
      sha(ROOT / "01_rtl/i2c_master_sva.sv").startswith("1a6c4595a7e352cb"))

# ---------------------------------------------------------------- xuat bao cao
ok_all = all(r[2] for r in rows)
out = []
out.append("# Bao cao review tu dong\n")
out.append(f"Thu muc ket qua: `{RES.name}`  \nLog doi chieu (ban nop): `{REF}`\n")
out.append(f"SHA256 `01_rtl/i2c_master.v`: `{sha(ROOT / '01_rtl/i2c_master.v')}`  ")
out.append(f"SHA256 `01_rtl_goc/i2c_master.v`: `{sha(ROOT / '01_rtl_goc/i2c_master.v')}`\n")
out.append(f"## Ket luan: {'**DAT** - ' + str(len(rows)) + '/' + str(len(rows)) + ' muc' if ok_all else '**KHONG DAT** - ' + str(sum(not r[2] for r in rows)) + ' muc loi'}\n")
out.append("| Ma | Noi dung kiem | Ket qua | Chi tiet |\n|---|---|---|---|")
for code, what, ok, detail in rows:
    out.append(f"| {code} | {what} | {'DAT' if ok else '**LOI**'} | {detail.replace('|', '/')} |")
out.append("\n## Thay doi RTL (diff)\n\n```diff\n" + "\n".join(diff) + "\n```\n")
(RES / "BAO_CAO_REVIEW.md").write_text("\n".join(out), encoding="utf-8")

for code, what, ok, detail in rows:
    print(f"{'DAT ' if ok else 'LOI '} {code:<14} {what}  [{detail}]")
print("REVIEW " + ("PASSED" if ok_all else "FAILED") + f" ({sum(r[2] for r in rows)}/{len(rows)})")
sys.exit(0 if ok_all else 1)
