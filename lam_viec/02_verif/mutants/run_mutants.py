#!/usr/bin/env python3
"""
run_mutants.py - Cai loi (mutation) vao 01_rtl/i2c_master.v de chung minh mo hinh
chuan (i2c_ref_model.sv) bat duoc loi DOC LAP voi cac check san co cua TB.

  python 02_verif/mutants/run_mutants.py <thu_muc_ket_qua> [so_tien_trinh]

Moi mutant: thay dung 1 doan ma (phai xuat hien dung 1 lan), bien dich
tb_i2c_master (+CORE_ONLY, SEED=1, bat SVA) va ghi lai 3 "bo bat loi":
  TB   : check co san cua testbench (so check loi)
  SVA  : 15 assertion trong IP
  REF  : mo hinh chuan + scoreboard (so sai khac)
Dat khi: ban RTL goc qua ca 3, va MOI mutant bi REF bat.
Ket qua: <thu_muc>/mutants.md, <thu_muc>/mutants.txt
"""
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1]).resolve()
JOBS = int(sys.argv[2]) if len(sys.argv) > 2 else 4
OSS = Path(os.environ.get("OSS", ROOT.parent / "tools" / "oss-cad-suite"))
ENV = dict(os.environ)
ENV["PATH"] = f"{OSS / 'bin'}{os.pathsep}{OSS / 'lib'}{os.pathsep}{ENV['PATH']}"
os.environ["PATH"] = ENV["PATH"]  # Windows: CreateProcess tim chuong trinh theo PATH cua tien trinh cha

RTL = ROOT / "01_rtl" / "i2c_master.v"
TB = ROOT / "02_verif" / "tb"

# (ten, mo ta, doan goc, doan thay)
MUTANTS = [
    ("M1_ack_byte_cuoi_doc", "Master ACK ca byte doc cuoi (le ra NACK)",
     "sda_oe_r    <= ~last_byte;", "sda_oe_r    <= 1'b1;"),
    ("M2_bo_qua_nack_du_lieu", "Bo qua NACK cua byte du lieu ghi, ghi tiep",
     "if (ack_err) begin             // slave tu choi -> dung",
     "if (1'b0) begin             // slave tu choi -> dung"),
    ("M3_bo_qua_nack_dia_chi", "Khong ghi nhan NACK byte dia chi",
     "2'd1: ack_err  <= sda_in;          // 0 = ACK, 1 = NACK",
     "2'd1: ack_err  <= 1'b0;"),
    ("M4_rw_sai_khi_co_thanh_ghi", "Byte dia chi dau mang R thay vi W khi doc thanh ghi",
     "shreg     <= {slave_addr, (use_reg ? 1'b0 : rw)};",
     "shreg     <= {slave_addr, rw};"),
    ("M5_lay_truoc_thua_1_byte", "Buffer lay truoc thua 1 byte (dieu kien prefetch sai)",
     "if (byte_cnt > 8'd2) begin // sau byte nay van con byte",
     "if (byte_cnt > 8'd1) begin // sau byte nay van con byte"),
    ("M6_thieu_rdata_valid_cuoi", "Khong bao rdata_valid cho byte doc cuoi",
     "rdata_valid <= 1'b1;", "rdata_valid <= ~last_byte;"),
    ("M7_thua_1_byte", "Dem byte sai: nbytes = 1 van gui 2 byte",
     "byte_cnt  <= (nbytes == 8'd0) ? 8'd1 : nbytes;",
     "byte_cnt  <= (nbytes == 8'd0) ? 8'd1 : ((nbytes == 8'd1) ? 8'd2 : nbytes);"),
    ("M8_khong_co_sr", "Doc thanh ghi nhung bo repeated START (gui thang ADDR+R)",
     "state    <= S_RESTART;", "state    <= S_ADDR;"),
]


def run(name, rtl_text):
    d = OUT / name
    d.mkdir(parents=True, exist_ok=True)
    (d / "i2c_master.v").write_text(rtl_text, encoding="utf-8", newline="\n")
    src = [str(d / "i2c_master.v"), str(ROOT / "01_rtl/i2c_master_sva.sv"),
           str(TB / "i2c_slave_model.sv"), str(TB / "i2c_ref_model.sv"), str(TB / "i2c_func_cov.sv"), str(TB / "tb_i2c_master.sv")]
    c = subprocess.run(["iverilog", "-g2012", "-DI2C_ASSERT", "-s", "tb_i2c_master",
                        "-o", str(d / "tb.vvp")] + src, env=ENV, capture_output=True, text=True)
    if c.returncode:
        (d / "compile.log").write_text(c.stdout + c.stderr, encoding="utf-8")
        return name, None
    r = subprocess.run(["vvp", "-n", "tb.vvp", "+SEED=1", "+CORE_ONLY"], cwd=d, env=ENV,
                       capture_output=True, text=True)
    log = r.stdout + r.stderr
    (d / "sim.log").write_text(log, encoding="utf-8")
    (d / "tb.vvp").unlink(missing_ok=True)
    for v in d.glob("*.vcd"):
        v.unlink()
    tb = re.search(r"FAILED: (\d+) / (\d+)", log)
    sva = re.search(r"SVA: (\d+) lan vi pham", log)
    ref = re.search(r"REF_MODEL giao_dich=(\d+) huy_do_reset=(\d+) so_sanh=(\d+) sai=(\d+)", log)
    timeout = "TIMEOUT" in log
    res = {
        "tb_err": int(tb.group(1)) if tb else (0 if "ALL TESTS PASSED" in log else None),
        "sva": int(sva.group(1)) if sva else None,
        "ref_err": int(ref.group(4)) if ref else None,
        "ref_cmp": int(ref.group(3)) if ref else None,
        "first": next((l.strip() for l in log.splitlines() if "REF_MODEL_MISMATCH" in l), ""),
        "timeout": timeout,
    }
    return name, res


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    base = RTL.read_text(encoding="utf-8")
    jobs = [("M0_rtl_goc", "RTL khong cai loi (doi chung)", base)]
    bad = []
    for name, desc, old, new in MUTANTS:
        n = base.count(old)
        if n != 1:
            bad.append(f"{name}: doan goc xuat hien {n} lan (phai 1)")
            continue
        jobs.append((name, desc, base.replace(old, new)))
    with ThreadPoolExecutor(JOBS) as ex:
        res = dict(ex.map(lambda j: run(j[0], j[2]), jobs))

    lines = ["| Mutant | Loi cai vao | TB co san (check loi) | SVA (vi pham) | Mo hinh chuan (sai khac) | REF bat? |",
             "|---|---|---|---|---|---|"]
    ok = not bad
    for name, desc, _ in jobs:
        r = res.get(name)
        if r is None:
            lines.append(f"| {name} | {desc} | loi bien dich | | | **LOI** |")
            ok = False
            continue
        to = " (treo -> timeout)" if r["timeout"] else ""
        if name.startswith("M0"):
            good = r["tb_err"] == 0 and r["sva"] == 0 and r["ref_err"] == 0
            verdict = "sach (dung)" if good else "**LOI: ban goc khong sach**"
        else:
            good = (r["ref_err"] or 0) > 0 or (r["ref_err"] is None and r["timeout"])
            verdict = "CO" if good else "**KHONG**"
        ok &= good
        lines.append(f"| {name} | {desc}{to} | {r['tb_err']} | {r['sva']} | {r['ref_err']} / {r['ref_cmp']} | {verdict} |")
    for b in bad:
        lines.append(f"| {b} | | | | | **LOI** |")
    detail = ["", "Sai khac dau tien mo hinh chuan bao cho moi mutant:", ""]
    for name, _, _ in jobs:
        r = res.get(name)
        if r and r["first"]:
            detail.append(f"- **{name}**: `{r['first']}`")
    verdict = "MUTATION_PASSED" if ok else "MUTATION_FAILED"
    text = "\n".join(lines + detail + ["", verdict, ""])
    (OUT / "mutants.md").write_text(text, encoding="utf-8")
    (OUT / "mutants.txt").write_text(text, encoding="utf-8")
    print(text)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
