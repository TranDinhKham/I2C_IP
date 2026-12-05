"""vcd2tikz.py - draw real VCD waveforms as TikZ (vector) for the LaTeX report.

Usage: python vcd2tikz.py wave_fig.vcd figs.tex
Each figure is written as a complete tikzpicture between marker comments
'%% FIG <name>' ... '%% END <name>' in figs.tex.
"""
import sys

STATE_NAMES = {0: "IDLE", 1: "START", 2: "ADDR_W", 3: "REG", 4: "WDATA",
               5: "RSTART", 6: "ADDR_R", 7: "RDATA", 8: "STOP"}


# ---------------------------------------------------------------- VCD parsing
def parse_vcd(path, wanted):
    """Return {name: [(t_ps, value)]} for the wanted dotted names.
    value: '0','1','x','z' for scalars, int (or None if x/z) for vectors."""
    id2names, scope, traces = {}, [], {w: [] for w in wanted}
    t = 0
    with open(path, encoding="ascii", errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            if line.startswith("$scope"):
                scope.append(line.split()[2])
            elif line.startswith("$upscope"):
                scope.pop()
            elif line.startswith("$var"):
                p = line.split()
                name = ".".join(scope + [p[4]])
                if name in traces:
                    id2names.setdefault(p[3], []).append(name)
            elif line[0] == "#":
                t = int(line[1:])
            elif line[0] in "01xzXZ" and line[1:] in id2names:
                for n in id2names[line[1:]]:
                    traces[n].append((t, line[0].lower()))
            elif line[0] in "bB":
                val, vid = line[1:].split()
                if vid in id2names:
                    v = None if any(c in "xzXZ" for c in val) else int(val, 2)
                    for n in id2names[vid]:
                        traces[n].append((t, v))
    return traces


def value_at(trace, t):
    v = None
    for tt, vv in trace:
        if tt > t:
            break
        v = vv
    return v


def segments(trace, t0, t1):
    """List of (start, end, value) covering [t0, t1]."""
    out, cur = [], value_at(trace, t0)
    start = t0
    for tt, vv in trace:
        if tt <= t0:
            continue
        if tt >= t1:
            break
        if vv != cur:
            out.append((start, tt, cur))
            start, cur = tt, vv
    out.append((start, t1, cur))
    return out


# ---------------------------------------------------------------- I2C decode
def decode_i2c(scl, sda, t0, t1):
    """Events from the bus: ('S'|'Sr'|'P', t) and bytes (t_first_rise, t_last_rise, val, ack_bit, t_ack_rise)."""
    ev = []
    for tt, vv in sda:
        if t0 <= tt <= t1 and value_at(scl, tt) == "1":
            ev.append((tt, "fall" if vv == "0" else "rise"))
    conds, in_txn = [], False
    for tt, kind in ev:
        if kind == "fall":
            conds.append(("Sr" if in_txn else "S", tt))
            in_txn = True
        elif in_txn:
            conds.append(("P", tt))
            in_txn = False
    # bits = SDA at SCL rising edges, grouped after each S/Sr
    rises = [tt for tt, vv in scl if vv == "1" and t0 <= tt <= t1]
    starts = sorted(c[1] for c in conds if c[0] in ("S", "Sr"))
    stops = sorted(c[1] for c in conds if c[0] == "P")
    bytes_ = []
    for i, ts in enumerate(starts):
        tend = min([s for s in starts[i + 1:]] + [s for s in stops if s > ts] + [t1])
        rr = [r for r in rises if ts < r < tend]
        for k in range(0, len(rr) - 8, 9):
            bits = [1 if value_at(sda, r + 1) == "1" else 0 for r in rr[k:k + 9]]
            val = 0
            for b in bits[:8]:
                val = (val << 1) | b
            bytes_.append((rr[k], rr[k + 7], val, bits[8], rr[k + 8]))
    return conds, bytes_


# ---------------------------------------------------------------- drawing
class Fig:
    def __init__(self, traces, t0_us, t1_us, width=11.4, row_h=0.42, row_gap=0.78):
        self.tr = traces
        self.t0, self.t1 = int(t0_us * 1e6), int(t1_us * 1e6)
        self.W, self.h, self.gap = width, row_h, row_gap
        self.rows = []          # (label, kind, payload)
        self.marks = []         # (t_ps, text, style)
        self.cmds = []
        self.y = 0.0

    def x(self, t):
        return (t - self.t0) / (self.t1 - self.t0) * self.W

    def add_bit(self, label, name, color="black", invert=False):
        self.rows.append((label, "bit", (name, color, invert)))

    def add_bus(self, label, name, fmt=None, fill="black!4"):
        self.rows.append((label, "bus", (name, fmt or (lambda v: "" if v is None else f"{v:X}"), fill)))

    def add_decode(self, label, scl, sda):
        self.rows.append((label, "decode", (scl, sda)))

    def mark(self, t_us, text, style="dashed,gray"):
        self.marks.append((int(t_us * 1e6), text, style))

    # -- primitives
    def _bit_row(self, y, name, color, invert):
        segs = segments(self.tr[name], self.t0, self.t1)
        pts = []
        min_dx = 0.012
        for a, b, v in segs:
            lvl = {"1": 1, "0": 0}.get(v, 0.5)
            if invert and lvl in (0, 1):
                lvl = 1 - lvl
            yy = round(y + lvl * self.h, 3)
            xa, xb = round(self.x(a), 3), round(self.x(b), 3)
            if pts and abs(pts[-1][1] - yy) > 1e-9:
                if xa - pts[-1][0] < min_dx and len(pts) >= 2:
                    pass
                pts.append((xa, yy))
            elif not pts:
                pts.append((xa, yy))
            pts.append((xb, yy))
        # collapse collinear points
        clean = []
        for p in pts:
            if len(clean) >= 2 and clean[-1][1] == p[1] == clean[-2][1]:
                clean[-1] = p
            elif clean and clean[-1] == p:
                continue
            else:
                clean.append(p)
        path = " -- ".join(f"({px:.2f},{py:.2f})" for px, py in clean)
        self.cmds.append(f"\\draw[{color},semithick] {path};")

    def _bus_row(self, y, name, fmt, fill):
        segs = segments(self.tr[name], self.t0, self.t1)
        h = self.h
        for a, b, v in segs:
            xa, xb = self.x(a), self.x(b)
            w = xb - xa
            d = min(0.06, w / 2)
            self.cmds.append(
                f"\\draw[fill={fill}] ({xa:.2f},{y + h / 2:.2f}) -- ({xa + d:.2f},{y + h:.2f}) -- "
                f"({xb - d:.2f},{y + h:.2f}) -- ({xb:.2f},{y + h / 2:.2f}) -- ({xb - d:.2f},{y:.2f}) -- "
                f"({xa + d:.2f},{y:.2f}) -- cycle;")
            labs = fmt(v)
            if isinstance(labs, str):
                labs = (labs,)
            for lab in labs:
                if lab and w > 0.11 * len(lab) + 0.06:
                    texlab = lab.replace("_", "\\_")
                    self.cmds.append(f"\\node[font=\\tiny\\ttfamily] at ({(xa + xb) / 2:.2f},{y + h / 2:.2f}) {{{texlab}}};")
                    break

    def _decode_row(self, y, scl, sda):
        conds, bytes_ = decode_i2c(self.tr[scl], self.tr[sda], self.t0, self.t1)
        h = self.h
        for kind, tt in conds:
            xx = self.x(tt)
            self.cmds.append(f"\\node[font=\\scriptsize\\bfseries,text=red!70!black] at ({xx:.2f},{y + h / 2:.2f}) {{{kind}}};")
        for ta, tb, val, ack, tack in bytes_:
            xa, xb = self.x(ta), self.x(tb)
            self.cmds.append(f"\\draw[blue!60!black,|-|] ({xa:.2f},{y + h / 2:.2f}) -- ({xb:.2f},{y + h / 2:.2f}) "
                             f"node[midway,fill=white,inner sep=1pt,font=\\tiny\\ttfamily] {{{val:02X}}};")
            self.cmds.append(f"\\node[font=\\tiny\\bfseries,text={'red!70!black' if ack else 'green!45!black'}] "
                             f"at ({self.x(tack):.2f},{y + h / 2:.2f}) {{{'N' if ack else 'A'}}};")

    def _axis(self, y):
        span_us = (self.t1 - self.t0) / 1e6
        for step in (0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 25, 50, 100, 200):
            if span_us / step <= 12:
                break
        self.cmds.append(f"\\draw[->,gray] (0,{y:.2f}) -- ({self.W + 0.25:.2f},{y:.2f}) node[right,font=\\scriptsize] {{$t$ (\\textmu s)}};")
        k = int(-(-(self.t0 / 1e6) // step))
        while k * step <= self.t1 / 1e6 + 1e-9:
            tt = k * step
            xx = self.x(int(round(tt * 1e6)))
            lab = (f"{tt:.1f}" if step < 1 else f"{tt:.0f}").replace(".", "{,}")
            self.cmds.append(f"\\draw[gray] ({xx:.2f},{y:.2f}) -- ({xx:.2f},{y - 0.08:.2f}) "
                             f"node[below,font=\\tiny,text=black] {{{lab}}};")
            k += 1

    def render(self):
        n = len(self.rows)
        top = (n - 1) * self.gap
        for i, (label, kind, p) in enumerate(self.rows):
            y = top - i * self.gap
            self.cmds.append(f"\\node[anchor=east,font=\\scriptsize\\ttfamily] at (-0.12,{y + self.h / 2:.2f}) {{{label}}};")
            if kind == "bit":
                self._bit_row(y, *p)
            elif kind == "bus":
                self._bus_row(y, *p)
            else:
                self._decode_row(y, *p)
        ybot = -0.35
        for tt, text, style in self.marks:
            xx = self.x(tt)
            self.cmds.insert(0, f"\\draw[{style}] ({xx:.2f},{ybot:.2f}) -- ({xx:.2f},{top + self.h + 0.15:.2f});")
            if text:
                self.cmds.append(f"\\node[font=\\tiny,above,fill=white,inner sep=1pt] at ({xx:.2f},{top + self.h + 0.12:.2f}) {{{text}}};")
        self._axis(ybot)
        return "\\begin{tikzpicture}[x=1cm,y=1cm,line join=round]\n" + "\n".join(self.cmds) + "\n\\end{tikzpicture}"
