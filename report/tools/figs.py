"""Generate the waveform figures of the report from wave_fig.vcd (tb/tb_wave.sv run).

python figs.py <outdir>   -> writes <outdir>/wave_<name>.tex (one tikzpicture each)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vcd2tikz import Fig, parse_vcd, segments, STATE_NAMES  # noqa: E402

P = "tb_wave."
SIG = ["scl", "sda", "start", "busy", "done", "nack", "rdata",
       "dut.state", "dut.ph", "dut.bit_idx", "dut.scl_low", "dut.sda_low", "dut.scl_in", "dut.sda_sample",
       "slave.scl_low", "slave.sda_low"]
tr = parse_vcd(os.path.join(os.path.dirname(os.path.abspath(__file__)), "wave_fig.vcd"), [P + s for s in SIG])

SHORT = {0: ("IDLE", "ID"), 1: ("START", "STA", "S"), 2: ("ADDR_W", "AW"), 3: ("REG", "R"), 4: ("WDATA", "WD"),
         5: ("RSTART", "RSTA", "Sr"), 6: ("ADDR_R", "AR"), 7: ("RDATA", "RD"), 8: ("STOP", "STO", "P")}


def st_fmt(v):
    return SHORT.get(v, ("?",))


def dec(v):
    return "" if v is None else str(v)


def hex8(v):
    return "" if v is None else f"{v:02X}"


def first_change(name, value, after_us, before_us=1e9):
    for t, v in tr[P + name]:
        if after_us * 1e6 <= t <= before_us * 1e6 and v == value:
            return t / 1e6
    raise ValueError((name, value, after_us))


def base_rows(f, extra_sda=True):
    f.add_bit("SCL", P + "scl", "sclcol")
    f.add_bit("SDA", P + "sda", "sdacol")
    if extra_sda:
        f.add_bit("master kéo SDA", P + "dut.sda_low", "black!70")
        f.add_bit("slave kéo SDA", P + "slave.sda_low", "black!70")


figs = {}

# 1 - whole write transaction
f = Fig(tr, 0, 298)
base_rows(f)
f.add_decode("bus", P + "scl", P + "sda")
f.add_bus("state", P + "dut.state", st_fmt)
f.add_bit("start", P + "start")
f.add_bit("busy", P + "busy")
f.add_bit("done", P + "done")
figs["write"] = f.render()

# 2 - zoom on one data bit (bit 3 of the REG byte 0x10 of the write) : phases
t_r = 138.905                           # SCL rising edge of that bit (from the decoder)
f = Fig(tr, t_r - 10.5, t_r + 9.5, row_gap=0.72)
f.add_bit("SCL", P + "scl", "sclcol")
f.add_bit("SDA", P + "sda", "sdacol")
f.add_bit("scl\\_low", P + "dut.scl_low")
f.add_bit("scl\\_in", P + "dut.scl_in")
f.add_bus("ph", P + "dut.ph", dec)
f.add_bus("bit\\_idx", P + "dut.bit_idx", dec)
f.add_bit("sda\\_sample", P + "dut.sda_sample")
t_s = first_change("dut.ph", 2, t_r - 1)          # ph1 -> ph2 = sampling instant
t_sda = first_change("dut.sda_low", "0", t_r - 10.5)   # SDA set for this bit (released: bit = 1)
f.mark(t_sda, "SDA đổi (ph0)")
f.mark(t_r, "SCL lên")
f.mark(t_s, "lấy mẫu")
figs["bit"] = f.render()

# 3 - whole read transaction (repeated START)
f = Fig(tr, 298, 702)
base_rows(f)
f.add_decode("bus", P + "scl", P + "sda")
f.add_bus("state", P + "dut.state", st_fmt)
f.add_bit("done", P + "done")
f.add_bus("rdata", P + "rdata", hex8)
figs["read"] = f.render()

# 4 - zoom on the repeated START
t_rs = first_change("dut.state", 5, 300)
f = Fig(tr, t_rs - 4, t_rs + 19, row_gap=0.72)
f.add_bit("SCL", P + "scl", "sclcol")
f.add_bit("SDA", P + "sda", "sdacol")
f.add_bit("scl\\_low", P + "dut.scl_low")
f.add_bit("sda\\_low", P + "dut.sda_low")
f.add_bit("slave kéo SDA", P + "slave.sda_low", "black!70")
f.add_bus("ph", P + "dut.ph", dec)
f.add_bus("state", P + "dut.state", st_fmt)
figs["sr"] = f.render()

# 5 - wrong address -> NACK
f = Fig(tr, 700, 819)
base_rows(f)
f.add_decode("bus", P + "scl", P + "sda")
f.add_bus("state", P + "dut.state", st_fmt)
f.add_bit("done", P + "done")
f.add_bit("nack", P + "nack")
figs["nack"] = f.render()

# 6a - clock stretching overview
f = Fig(tr, 819, 1164)
f.add_bit("SCL", P + "scl", "sclcol")
f.add_bit("SDA", P + "sda", "sdacol")
f.add_bit("master kéo SCL", P + "dut.scl_low", "black!70")
f.add_bit("slave kéo SCL", P + "slave.scl_low", "black!70")
f.add_decode("bus", P + "scl", P + "sda")
f.add_bus("state", P + "dut.state", st_fmt)
figs["stretch_all"] = f.render()

# 6b - zoom on the first stretch
f = Fig(tr, 912, 950, row_gap=0.72)
f.add_bit("SCL", P + "scl", "sclcol")
f.add_bit("SDA", P + "sda", "sdacol")
f.add_bit("master kéo SCL", P + "dut.scl_low", "black!70")
f.add_bit("slave kéo SCL", P + "slave.scl_low", "black!70")
f.add_bit("scl\\_in", P + "dut.scl_in")
f.add_bus("ph", P + "dut.ph", dec)
f.add_bus("state", P + "dut.state", st_fmt)
figs["stretch_zoom"] = f.render()

# 7 - START and STOP of the write transaction
f = Fig(tr, 0, 21, width=4.9, row_gap=0.72)
f.add_bit("SCL", P + "scl", "sclcol")
f.add_bit("SDA", P + "sda", "sdacol")
f.add_bus("ph", P + "dut.ph", dec)
f.add_bus("state", P + "dut.state", st_fmt)
figs["start"] = f.render()
f = Fig(tr, 280, 300, width=4.9, row_gap=0.72)
f.add_bit("SCL", P + "scl", "sclcol")
f.add_bit("SDA", P + "sda", "sdacol")
f.add_bus("ph", P + "dut.ph", dec)
f.add_bus("state", P + "dut.state", st_fmt)
figs["stop"] = f.render()

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
for name, tex in figs.items():
    with open(os.path.join(out, f"wave_{name}.tex"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(f"% generated by figs.py from wave_fig.vcd (tb/tb_wave.sv)\n{tex}\n")
    print(name, len(tex) // 1024, "KB")
