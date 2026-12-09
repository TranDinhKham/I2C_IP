#!/usr/bin/env python3
"""
scan_insert.py - Chen scan chain (mux-D) vao netlist sky130 cua i2c_master

  python 06_asic/dft/scan_insert.py <netlist.v> <thu_muc_ra>

- Moi FF sky130_fd_sc_hd__dfrtp_N / dfstp_N -> scan FF cung thu vien
  sky130_fd_sc_hd__sdfrtp_N / sdfstp_N (next_state = (D&!SCE) | (SCD&SCE)).
- 1 chain, thu tu theo ten net Q (on dinh, de doc): scan_in -> FF0.SCD,
  FF(i).SCD = FF(i-1).Q, scan_out = buf(FF cuoi.Q).
- Reset trong test: rst_n_dft = rst_n | test_mode (or2) -> khi test_mode = 1
  reset KHONG tac dong, shift/capture khong bi xoa. or2 dat o GOC mang reset:
  moi chan vao dang noi rst_n (FF truc tiep, hoac buffer goc cay reset do
  repair.py chen) chuyen sang rst_n_dft.
- Cong moi: scan_en, scan_in, test_mode (vao), scan_out (ra).
Ra:
  i2c_master_scan.v       module i2c_master_scan (them 4 cong scan)
  i2c_master_scan_func.v  module i2c_master: cung netlist, scan_en = test_mode
                          = scan_in = 0, cong nhu ban goc -> dung cho LEC voi RTL
  scan_chain.txt          thu tu chain: chi_so, instance, kieu, net Q
"""
import re
import sys
from pathlib import Path

src = Path(sys.argv[1]).read_text(encoding="utf-8")
out = Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)

FF_RE = re.compile(r"  sky130_fd_sc_hd__(dfrtp|dfstp)_(\d+) (\S+) \((.*?)\n  \);", re.S)
ffs = []
for m in FF_RE.finditer(src):
    pins = dict(re.findall(r"\.(\w+)\(([^()]*?)\)", m.group(4)))
    ffs.append({"m": m, "kind": m.group(1), "drive": m.group(2), "inst": m.group(3), "pins": pins})
if not ffs:
    sys.exit("khong tim thay FF dfrtp/dfstp trong netlist")
# net reset hop le: rst_n hoac dau ra buffer/inverter ma dau vao la rst_n (cay
# buffer do repair.py chen cho net fanout cao)
reset_nets = {"rst_n"}
for typ_, inst_, body_ in re.findall(r"^\s*(sky130_fd_sc_hd__\w+) (\S+) \((.*?)\n\s*\);", src, re.M | re.S):
    pp = dict(re.findall(r"\.(\w+)\(([^()]*?)\)", body_))
    if pp.get("A") == "rst_n" and re.search(r"__(buf|clkbuf)_", typ_):
        reset_nets.add(pp.get("X"))
for f in ffs:
    rp = "RESET_B" if f["kind"] == "dfrtp" else "SET_B"
    if f["pins"].get(rp) not in reset_nets or f["pins"].get("CLK") != "clk":
        sys.exit(f"FF {f['inst']} khong noi clk / mang reset tu rst_n - khong ho tro")


def natkey(f):
    q = f["pins"]["Q"]
    m = re.match(r"\\?([^\[\s]+)\s*(?:\[(\d+)\])?", q)
    return (m.group(1), int(m.group(2)) if m.group(2) else -1, q)


chain = sorted(ffs, key=natkey)
order = {id(f["m"]): i for i, f in enumerate(chain)}


def build(scan_ports):
    pieces, last = [], 0
    for f in ffs:
        i = order[id(f["m"])]
        prev = "scan_in" if i == 0 else chain[i - 1]["pins"]["Q"]
        rp = "RESET_B" if f["kind"] == "dfrtp" else "SET_B"
        typ = "sdfrtp" if f["kind"] == "dfrtp" else "sdfstp"
        cell = (f"  sky130_fd_sc_hd__{typ}_{f['drive']} {f['inst']} (\n"
                f"    .CLK(clk),\n    .D({f['pins']['D']}),\n    .Q({f['pins']['Q']}),\n"
                f"    .{rp}({f['pins'][rp]}),\n    .SCD({prev}),\n    .SCE(scan_en)\n  );")
        pieces.append(src[last:f["m"].start()])
        pieces.append(cell)
        last = f["m"].end()
    pieces.append(src[last:])
    body = "".join(pieces)
    # moi chan vao dang noi rst_n (FF truc tiep hoac buffer goc cay reset) -> rst_n_dft
    body = re.sub(r"\.(\w+)\(rst_n\)", r".\1(rst_n_dft)", body)
    tail_q = chain[-1]["pins"]["Q"]
    dft = ("  // ---- DFT: reset bi khoa khi test_mode = 1, buffer scan_out ----\n"
           "  sky130_fd_sc_hd__or2_1 dft_rst_or (\n    .A(rst_n),\n    .B(test_mode),\n    .X(rst_n_dft)\n  );\n"
           f"  sky130_fd_sc_hd__buf_1 dft_so_buf (\n    .A({tail_q}),\n    .X(scan_out)\n  );\n")
    body = body.replace("\nendmodule", "\n" + dft + "endmodule", 1)
    hdr = re.search(r"module i2c_master\((.*?)\);", body, re.S)
    if scan_ports:
        newhdr = f"module i2c_master_scan({hdr.group(1)}, scan_en, scan_in, test_mode, scan_out);"
        decl = ("\n  input scan_en;\n  wire scan_en;\n  input scan_in;\n  wire scan_in;\n"
                "  input test_mode;\n  wire test_mode;\n  output scan_out;\n  wire scan_out;\n  wire rst_n_dft;\n")
    else:
        newhdr = f"module i2c_master({hdr.group(1)});"
        decl = ("\n  // che do chuc nang: scan tat\n  wire scan_en;\n  wire scan_in;\n  wire test_mode;\n"
                "  wire scan_out;\n  wire rst_n_dft;\n"
                "  assign scan_en = 1'b0;\n  assign scan_in = 1'b0;\n  assign test_mode = 1'b0;\n")
    return body[:hdr.start()] + newhdr + decl + body[hdr.end():]


hdr_note = ("// Sinh boi 06_asic/dft/scan_insert.py tu netlist sky130 - KHONG sua tay\n"
            f"// Scan chain: {len(chain)} FF, scan_in -> {chain[0]['pins']['Q']} -> ... -> {chain[-1]['pins']['Q']} -> scan_out\n")
(out / "i2c_master_scan.v").write_text(hdr_note + build(True), encoding="utf-8")
(out / "i2c_master_scan_func.v").write_text(hdr_note + build(False), encoding="utf-8")
with open(out / "scan_chain.txt", "w", encoding="utf-8") as fh:
    fh.write("# chi_so instance kieu net_Q  (chi_so 0 gan scan_in, chi_so cuoi ra scan_out)\n")
    for i, f in enumerate(chain):
        fh.write(f"{i} {f['inst']} {'sdfrtp' if f['kind'] == 'dfrtp' else 'sdfstp'} {f['pins']['Q'].strip()}\n")
n_r = sum(f["kind"] == "dfrtp" for f in ffs)
print(f"SCAN_INSERT: {len(chain)} FF -> scan ({n_r} sdfrtp, {len(chain) - n_r} sdfstp), 1 chain, +or2 +buf")
