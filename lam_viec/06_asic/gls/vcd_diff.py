# vcd_diff.py - tim canh SCL/SDA dau tien khac nhau giua 2 file VCD (RTL vs GLS)
#   python 06_asic/gls/vcd_diff.py rtl.vcd gls.vcd   (VCD tu tb_i2c_master +VCD=...)
import sys
def edges(path, names=("scl", "sda")):
    ids, out, t = {}, [], 0
    scope = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for ln in f:
            p = ln.split()
            if not p:
                continue
            if p[0] == "$scope":
                scope.append(p[2])
            elif p[0] == "$upscope":
                scope.pop()
            elif p[0] == "$var" and len(scope) == 1 and p[4] in names:
                ids[p[3]] = p[4]
            elif ln[0] == "#":
                t = int(ln[1:])
            elif ln[0] in "01xz" and ln[1:].strip() in ids:
                out.append((t, ids[ln[1:].strip()], ln[0]))
    return out
a, b = edges(sys.argv[1]), edges(sys.argv[2])
print(len(a), len(b))
for i, (x, y) in enumerate(zip(a, b)):
    if x != y:
        print("first diff at edge", i)
        for j in range(max(0, i - 6), i + 4):
            print("  rtl", a[j], " gls", b[j])
        break
else:
    print("no diff in common prefix")
