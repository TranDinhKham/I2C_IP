"""Cycle-exact measurements from a tb_wave VCD: phase lengths, SCL high/low, tHD;DAT, tSU;DAT."""
import sys
import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vcd2tikz import parse_vcd, value_at, decode_i2c  # noqa: E402

vcd = sys.argv[1]
P = "tb_wave."
tr = parse_vcd(vcd, [P + s for s in ["scl", "sda", "dut.ph", "dut.state", "dut.sda_low", "slave.sda_low", "busy"]])
CLK = 10_000  # ps

scl, sda = tr[P + "scl"], tr[P + "sda"]
# SCL high/low durations during transactions (exclude idle)
rises = [t for t, v in scl if v == "1"]
falls = [t for t, v in scl if v == "0"]
highs, lows = [], []
for r in rises:
    nf = next((f for f in falls if f > r), None)
    if nf and nf - r < 30e6:
        highs.append(nf - r)
for f in falls:
    nr = next((r for r in rises if r > f), None)
    if nr and nr - f < 15e6:          # exclude stretched lows (> 15 us)
        lows.append(nr - f)
print("SCL high cycles: min %d max %d" % (min(highs) // CLK, max(highs) // CLK))
print("SCL low  cycles (non-stretched): min %d max %d" % (min(lows) // CLK, max(lows) // CLK))
per = [b - a for a, b in zip(rises, rises[1:]) if b - a < 15e6]
print("SCL period cycles (non-stretched): min %d max %d" % (min(per) // CLK, max(per) // CLK))

# SDA changes while SCL low: hold (since last SCL fall) and setup (to next SCL rise), split by driver
def driver(t):
    m = value_at(tr[P + "dut.sda_low"], t)
    s = value_at(tr[P + "slave.sda_low"], t)
    return m, s

hold_m, hold_s, su_m, su_s = [], [], [], []
for t, v in sda:
    if value_at(scl, t) != "0" or t == 0:
        continue
    lf = max((f for f in falls if f <= t), default=None)
    nr = next((r for r in rises if r > t), None)
    if lf is None or nr is None or t - lf > 15e6 or nr - t > 15e6:
        continue
    # who caused the change: compare driver state just before/after
    mb, sb = value_at(tr[P + "dut.sda_low"], t - 1), value_at(tr[P + "slave.sda_low"], t - 1)
    ma, sa = value_at(tr[P + "dut.sda_low"], t), value_at(tr[P + "slave.sda_low"], t)
    who = "m" if mb != ma else ("s" if sb != sa else "?")
    (hold_m if who == "m" else hold_s).append(t - lf)
    (su_m if who == "m" else su_s).append(nr - t)
for name, arr in [("tHD;DAT master", hold_m), ("tHD;DAT slave", hold_s), ("tSU;DAT master", su_m), ("tSU;DAT slave", su_s)]:
    if arr:
        print("%-16s n=%3d min %.3f us max %.3f us" % (name, len(arr), min(arr) / 1e6, max(arr) / 1e6))

# phase lengths (cycles) for state 3 (REG) bits
ph = tr[P + "dut.ph"]
lens = {}
for (t0, v0), (t1, v1) in zip(ph, ph[1:]):
    st = value_at(tr[P + "dut.state"], t0)
    if st in (2, 3, 4, 6, 7) and v0 is not None:
        lens.setdefault(v0, set()).add((t1 - t0) // CLK)
print("phase lengths in byte states (cycles):", {k: sorted(v)[:6] for k, v in sorted(lens.items())})
busy = tr[P + "busy"]
for (t0, v0), (t1, v1) in zip(busy, busy[1:]):
    if v0 == "1":
        print("busy %.3f .. %.3f us = %.3f us (%d cycles)" % (t0 / 1e6, t1 / 1e6, (t1 - t0) / 1e6, (t1 - t0) // CLK))
conds, _ = decode_i2c(scl, sda, 0, 10**13)
print([(c, round(t / 1e6, 3)) for c, t in conds])
