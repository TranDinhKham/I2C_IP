"""Vẽ lại hai sơ đồ Mermaid của báo cáo thành PNG để in PDF.

Chạy: py -I doc/ve_so_do.py  (từ thư mục gốc gói)
Ra:   doc/fig/so_do_kien_truc.png, doc/fig/so_do_fsm.png
"""
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

OUT = Path(__file__).resolve().parent / "fig"
OUT.mkdir(exist_ok=True)
BW, BH = 1.9, 0.78
FS_BOX, FS_LBL = 8.5, 7


def box(ax, xy, text, fc="#eef3fb", ec="#2b4c7e", w=BW, h=BH, rounded=0.12):
    x, y = xy
    ax.add_patch(FancyBboxPatch((x - w / 2, y - h / 2), w, h,
                                boxstyle=f"round,pad=0.02,rounding_size={rounded}",
                                fc=fc, ec=ec, lw=1.3, zorder=3))
    ax.text(x, y, text, ha="center", va="center", fontsize=FS_BOX, zorder=4, wrap=True)


def arrow(ax, a, b, label=None, rad=0.0, w=BW, h=BH, lpos=0.5, loff=(0, 0)):
    ax.annotate("", xy=b, xytext=a,
                arrowprops=dict(arrowstyle="-|>", lw=1.1, color="#333",
                                shrinkA=0, shrinkB=0,
                                connectionstyle=f"arc3,rad={rad}",
                                patchA=None, patchB=None),
                zorder=2)
    if label:
        mx = a[0] + (b[0] - a[0]) * lpos + loff[0]
        my = a[1] + (b[1] - a[1]) * lpos + loff[1]
        ax.text(mx, my, label, fontsize=FS_LBL, ha="center", va="center", zorder=5,
                bbox=dict(fc="white", ec="none", pad=0.6))


def edge_pt(c, d, w=BW, h=BH):
    """Điểm trên biên hộp tâm c theo hướng tới d."""
    import math
    dx, dy = d[0] - c[0], d[1] - c[1]
    if dx == 0 and dy == 0:
        return c
    sx = (w / 2 + 0.04) / abs(dx) if dx else math.inf
    sy = (h / 2 + 0.04) / abs(dy) if dy else math.inf
    s = min(sx, sy)
    return (c[0] + dx * s, c[1] + dy * s)


def link(ax, P, a, b, label=None, rad=0.0, **kw):
    pa, pb = P[a], P[b]
    arrow(ax, edge_pt(pa, pb), edge_pt(pb, pa), label=label, rad=rad, **kw)


def kien_truc():
    P = {
        "PIN": (0, 6.6), "SYNC": (2.6, 6.6), "STRETCH": (5.2, 6.6),
        "DIV": (5.2, 5.3),
        "CMD": (0, 4.0), "LATCH": (2.6, 4.0), "FSM": (5.2, 4.0), "OE": (7.8, 4.0),
        "DATA": (0, 2.6), "BUF": (2.6, 2.6), "SHIFT": (5.2, 2.6), "RD": (7.8, 2.6),
    }
    T = {
        "PIN": "SCL/SDA đọc lại", "SYNC": "Đồng bộ 2 FF",
        "STRETCH": "Phát hiện SCL\nbị giữ thấp", "DIV": "Bộ chia QDIV, 4 pha",
        "CMD": "Lệnh: start, địa chỉ,\nrw, reg, nbytes", "LATCH": "Chốt tham số\nvà đếm byte",
        "FSM": "FSM 10 trạng thái", "OE": "scl_oe / sda_oe",
        "DATA": "wdata", "BUF": "Buffer ghi 1 byte",
        "SHIFT": "Thanh ghi dịch 8 bit", "RD": "rdata / rdata_valid",
    }
    fig, ax = plt.subplots(figsize=(8.6, 4.6))
    for k, xy in P.items():
        fc = "#fff4e0" if k == "FSM" else ("#f2f2f2" if k in ("PIN", "CMD", "DATA", "OE", "RD") else "#eef3fb")
        box(ax, xy, T[k], fc=fc)
    for a, b in [("CMD", "LATCH"), ("DATA", "BUF"), ("BUF", "SHIFT"), ("LATCH", "FSM"),
                 ("DIV", "FSM"), ("FSM", "SHIFT"), ("SHIFT", "RD"), ("FSM", "OE"),
                 ("PIN", "SYNC"), ("SYNC", "FSM"), ("SYNC", "STRETCH"), ("STRETCH", "DIV")]:
        link(ax, P, a, b)
    ax.set_xlim(-1.2, 9.0)
    ax.set_ylim(1.9, 7.2)
    ax.set_aspect("equal")
    ax.axis("off")
    fig.tight_layout()
    fig.savefig(OUT / "so_do_kien_truc.png", dpi=220, bbox_inches="tight", pad_inches=0.05)
    plt.close(fig)


def poly(ax, pts, label=None, lseg=0, loff=(0, 0.18)):
    xs, ys = zip(*pts[:-1])
    ax.plot(list(xs) + [pts[-1][0]], list(ys) + [pts[-1][1]], color="#333", lw=1.1, zorder=2,
            solid_joinstyle="round")
    ax.annotate("", xy=pts[-1], xytext=pts[-2],
                arrowprops=dict(arrowstyle="-|>", lw=1.1, color="#333", shrinkA=0, shrinkB=0), zorder=2)
    if label:
        a, b = pts[lseg], pts[lseg + 1]
        ax.text((a[0] + b[0]) / 2 + loff[0], (a[1] + b[1]) / 2 + loff[1], label, fontsize=FS_LBL,
                ha="center", va="center", zorder=5, bbox=dict(fc="white", ec="none", pad=0.6))


def fsm():
    global FS_BOX, FS_LBL
    FS_BOX, FS_LBL = 9, 7.5
    S = 3.4
    W, H = 1.75, 0.7
    P = {
        "IDLE": (0, 5), "START": (S, 5), "ADDR": (2 * S, 5), "ADDR_ACK": (3 * S, 5),
        "RESTART": (S, 2.6), "WRITE_ACK": (2 * S, 2.6), "WRITE": (3 * S, 2.6), "READ": (4 * S, 2.6),
        "STOP": (0, 0.2), "READ_ACK": (4 * S, 0.2),
    }
    fig, ax = plt.subplots(figsize=(9.2, 4.95))
    for k, xy in P.items():
        fc = "#e8f5e9" if k == "IDLE" else ("#fde9e7" if k == "STOP" else "#eef3fb")
        box(ax, xy, k, fc=fc, w=W, h=H, rounded=0.3)

    def L(a, b, label=None, rad=0.0, loff=(0, 0.2), lpos=0.5):
        pa, pb = P[a], P[b]
        arrow(ax, edge_pt(pa, pb, W, H), edge_pt(pb, pa, W, H), label=label, rad=rad,
              loff=loff, lpos=lpos)

    L("IDLE", "START", "start khi rảnh", loff=(0, 0.22))
    L("START", "ADDR", "chuẩn bị\nbit địa chỉ", loff=(0, 0.32))
    L("ADDR", "ADDR_ACK", "đủ 8 bit", loff=(0, 0.22))
    L("ADDR_ACK", "WRITE", "ACK, ghi\nhoặc gửi REG", loff=(0.62, 0))
    L("ADDR_ACK", "READ", "ACK, đọc,\nđã xong REG", loff=(0.75, 0.2))
    L("WRITE", "WRITE_ACK", "đủ 8 bit", rad=0.3, loff=(0, -0.42))
    L("WRITE_ACK", "WRITE", "ACK, còn dữ liệu", rad=0.3, loff=(0, 0.45))
    L("WRITE_ACK", "RESTART", "ACK byte REG\ncủa lệnh đọc", loff=(0, 0.35))
    L("RESTART", "START", "thả SCL,\nSDA đang thả", loff=(0.62, 0))
    L("READ", "READ_ACK", "đủ 8 bit,\nrdata_valid", rad=0.35, loff=(-0.85, 0))
    L("READ_ACK", "READ", "master ACK,\ncòn byte", rad=0.35, loff=(0.85, 0))
    L("STOP", "IDLE", "done", loff=(0.35, 0))
    x0, y0 = P["STOP"]
    # ADDR_ACK -> STOP: vòng qua phía trên và bên trái
    ax_, ay_ = P["ADDR_ACK"]
    poly(ax, [(ax_, ay_ + H / 2 + 0.04), (ax_, 6.1), (-1.5, 6.1), (-1.5, y0), (x0 - W / 2 - 0.04, y0)],
         "slave NACK", lseg=1, loff=(0, 0.18))
    wx, wy = P["WRITE_ACK"]
    poly(ax, [(wx, wy - H / 2 - 0.04), (wx, y0 + 0.22), (x0 + W / 2 + 0.04, y0 + 0.22)],
         "slave NACK hoặc hết dữ liệu ghi", lseg=1, loff=(0, 0.2))
    rx, ry = P["READ_ACK"]
    poly(ax, [(rx - W / 2 - 0.04, ry - 0.15), (x0 + W / 2 + 0.04, ry - 0.15)],
         "master NACK byte cuối", lseg=0, loff=(2.2, -0.2))
    ax.set_xlim(-2.0, 4 * S + 1.4)
    ax.set_ylim(-0.6, 6.5)
    ax.set_aspect("equal")
    ax.axis("off")
    fig.tight_layout()
    fig.savefig(OUT / "so_do_fsm.png", dpi=220, bbox_inches="tight", pad_inches=0.05)
    plt.close(fig)


if __name__ == "__main__":
    kien_truc()
    fsm()
    print("ok", OUT)
