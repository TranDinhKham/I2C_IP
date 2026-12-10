"""Chen scan chain (DFT) vao netlist Sky130 cua i2c_master.

Dung: python -I asic/scan_insert.py <netlist_vao.v> <netlist_ra.v> <bao_cao.txt>

Cach lam (muxed-D scan, kieu pho bien nhat):
  - Moi flip-flop thuong duoc thay bang scan flip-flop cung loai reset:
        sky130_fd_sc_hd__dfrtp_N -> sky130_fd_sc_hd__sdfrtp_1   (reset ve 0)
        sky130_fd_sc_hd__dfstp_N -> sky130_fd_sc_hd__sdfstp_1   (set ve 1)
    Scan FF co them bo mux o dau vao: SCE = 0 -> lay D (chuc nang),
    SCE = 1 -> lay SCD (du lieu dich scan).
  - Noi cac FF thanh mot chuoi: SCD cua FF thu i = Q cua FF thu i-1,
    SCD cua FF dau = cong scan_in, Q cua FF cuoi -> buffer -> cong scan_out.
  - Tat ca SCE noi vao cong scan_en.
Thu tu trong chuoi: sap theo ten net Q (on dinh, de doc). Tren chip that thu tu
duoc sap lai sau placement (scan reorder) de day noi ngan nhat; do la viec cua
back-end.
"""
import re
import sys

if len(sys.argv) != 4:
    sys.exit(__doc__)
src_path, dst_path, rpt_path = sys.argv[1:]
text = open(src_path, encoding="utf-8").read()

SCAN_MAP = {"dfrtp": "sdfrtp_1", "dfstp": "sdfstp_1"}
inst_re = re.compile(
    r"(?P<indent>[ \t]*)sky130_fd_sc_hd__(?P<kind>dfrtp|dfstp)_(?P<drv>\d+)\s+(?P<name>\S+)\s*\((?P<pins>.*?)\);",
    re.S)
pin_re = re.compile(r"\.(\w+)\(\s*(.*?)\s*\)\s*(?:,|$)", re.S)

flops = []
for m in inst_re.finditer(text):
    pins = dict((p, n) for p, n in pin_re.findall(m.group("pins")))
    if "Q" not in pins:
        sys.exit(f"Loi: FF {m.group('name')} khong co chan Q")
    flops.append({"m": m, "pins": pins})

other = re.findall(r"sky130_fd_sc_hd__(\w*(?:df|dl|sdf)\w*)\s", text)
unknown = sorted(set(c for c in other if not re.fullmatch(r"(dfrtp|dfstp)_\d+", c)))
if unknown:
    sys.exit(f"Loi: co phan tu nho chua xu ly: {unknown}")
if not flops:
    sys.exit("Loi: khong tim thay flip-flop nao")

def sort_key(f):
    q = f["pins"]["Q"].strip().lstrip("\\").strip()
    mm = re.match(r"(.*)\[(\d+)\]$", q)
    return (mm.group(1), int(mm.group(2))) if mm else (q, -1)

chain = sorted(flops, key=sort_key)

def net(n):
    """Ten escaped (vd \\state[0]) phai co dau cach ket thuc truoc dau ')'."""
    n = n.strip()
    return n + " " if n.startswith("\\") else n

def fmt_inst(f, scd):
    m = f["m"]
    ind = m.group("indent")
    cell = "sky130_fd_sc_hd__" + SCAN_MAP[m.group("kind")]
    pins = dict(f["pins"])
    pins["SCD"] = scd
    pins["SCE"] = "scan_en"
    order = ["CLK", "D", "Q", "RESET_B", "SET_B", "SCD", "SCE"]
    body = ",\n".join(f"{ind}  .{p}({net(pins[p])})" for p in order if p in pins)
    return f"{ind}{cell} {m.group('name')} (\n{body}\n{ind});"

repl = {}
prev = "scan_in"
for f in chain:
    q = f["pins"]["Q"]
    repl[f["m"].start()] = (f["m"].end(), fmt_inst(f, prev))
    prev = q

out, pos = [], 0
for start in sorted(repl):
    end, new = repl[start]
    out.append(text[pos:start])
    out.append(new)
    pos = end
out.append(text[pos:])
text = "".join(out)

# Them cong scan vao module
hdr = re.search(r"module\s+i2c_master\s*\((.*?)\);", text, re.S)
if not hdr:
    sys.exit("Loi: khong tim thay khai bao module i2c_master")
ports = ", scan_en, scan_in, scan_out"
decl = ("\n  input scan_en;\n  wire scan_en;\n  input scan_in;\n  wire scan_in;\n"
        "  output scan_out;\n  wire scan_out;")
text = (text[:hdr.end(1)] + ports + text[hdr.end(1):hdr.end()]
        + decl + text[hdr.end():])
last_q = chain[-1]["pins"]["Q"]
buf = (f"  sky130_fd_sc_hd__buf_2 scan_out_buf (\n    .A({net(last_q)}),\n    .X(scan_out)\n  );\n")
text = re.sub(r"\nendmodule\s*$", "\n" + buf + "endmodule\n", text)

with open(dst_path, "w", encoding="utf-8", newline="\n") as fh:
    fh.write(text)

with open(rpt_path, "w", encoding="utf-8", newline="\n") as fh:
    n_r = sum(1 for f in chain if f["m"].group("kind") == "dfrtp")
    n_s = len(chain) - n_r
    fh.write("Scan chain i2c_master (muxed-D scan, 1 chuoi)\n")
    fh.write(f"So FF trong chuoi : {len(chain)} (sdfrtp_1: {n_r}, sdfstp_1: {n_s})\n")
    fh.write("Cong them         : scan_en (chon che do), scan_in, scan_out\n")
    fh.write("Thu tu (scan_in -> scan_out), vi tri: ten instance -> net Q\n")
    for i, f in enumerate(chain):
        fh.write(f"  {i:3d}: {f['m'].group('name'):<8} -> {f['pins']['Q'].strip()}\n")
print(f"scan_insert: {len(chain)} FF -> chuoi scan, ghi {dst_path}")
