"""Vẽ các hình minh hoạ cho báo cáo (bus open-drain, khung byte, 4 pha, môi trường kiểm chứng)
và vẽ lại hai dạng sóng T9/T12 từ VCD của lượt hồi quy cuối.

Chạy từ thư mục gốc gói:  py doc/ve_hinh_bao_cao.py
Ra: doc/hinh/*.png
"""
import subprocess
import sys
import tempfile
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, Rectangle

DOC = Path(__file__).resolve().parent
ROOT = DOC.parent
OUT = DOC / "hinh"
OUT.mkdir(exist_ok=True)
VCD = ROOT / "evidence" / "X016-final-20261205-150222-ip-seed-1.vcd"

plt.rcParams["font.family"] = "DejaVu Sans"
XANH, CAM, XAM, DO = "#1f5fa8", "#d9822b", "#555555", "#b03030"


def luu(fig, ten):
    fig.savefig(OUT / ten, dpi=200, bbox_inches="tight", facecolor="white")
    plt.close(fig)
    print("Đã vẽ", OUT / ten)


def hop(ax, x, y, w, h, chu, fc="#eef3fb", ec="#2b4c7e", fs=9, bold=False):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.02,rounding_size=0.08",
                                fc=fc, ec=ec, lw=1.2, zorder=3))
    ax.text(x + w / 2, y + h / 2, chu, ha="center", va="center", fontsize=fs, zorder=4,
            fontweight="bold" if bold else "normal")


def mui_ten(ax, a, b, mau="#333", hai_dau=False):
    ax.annotate("", xy=b, xytext=a, zorder=2,
                arrowprops=dict(arrowstyle="<|-|>" if hai_dau else "-|>", lw=1.0, color=mau,
                                shrinkA=0, shrinkB=0))


# ---------------------------------------------------------------- Hình 2.1
def bus_open_drain():
    fig, ax = plt.subplots(figsize=(8.6, 3.9))
    ax.set_xlim(0, 10)
    ax.set_ylim(0, 4.6)
    ax.axis("off")
    ax.plot([0.6, 9.6], [4.25, 4.25], color="#333", lw=1.6)
    ax.text(0.5, 4.25, "VDD", ha="right", va="center", fontsize=9, fontweight="bold")
    y_line = {"SCL": 3.0, "SDA": 2.45}
    for i, (ten, y) in enumerate(y_line.items()):
        xr = 1.2 + 0.55 * i
        ax.plot([xr, xr], [4.25, 3.95], color="#333", lw=1.2)
        ax.add_patch(Rectangle((xr - 0.09, 3.35 + 0.0), 0.18, 0.6, fc="white", ec="#333", lw=1.2))
        ax.plot([xr, xr], [3.35, y], color="#333", lw=1.2)
        ax.plot([xr], [y], "o", color="#333", ms=3)
        ax.plot([xr, 9.6], [y, y], color=XANH if ten == "SCL" else CAM, lw=2.2)
        ax.text(9.7, y, ten, va="center", fontsize=10, fontweight="bold",
                color=XANH if ten == "SCL" else CAM)
    ax.text(2.0, 3.65, "điện trở pull-up", fontsize=8, ha="left", va="center", color=XAM)
    thiet_bi = [(2.6, "Master\n(lõi IP)"), (5.0, "Slave 1"), (7.4, "Slave 2")]
    for x, ten in thiet_bi:
        hop(ax, x - 0.85, 0.25, 1.7, 1.25, ten, fs=9, bold=True)
        for j, (tl, y) in enumerate(y_line.items()):
            xo = x - 0.35 + 0.7 * j
            ax.plot([xo, xo], [y, 1.5], color=XANH if tl == "SCL" else CAM, lw=1.3)
            ax.plot([xo], [y], "o", color=XANH if tl == "SCL" else CAM, ms=3.5)
            ax.plot([xo - 0.13, xo + 0.13], [1.72, 1.72], color="#333", lw=1.4)
            ax.plot([xo, xo + 0.11], [1.72, 1.92], color="#333", lw=1.4)
        ax.text(x, 2.05, "", fontsize=7)
    ax.text(5.0, 0.0, "Mỗi thiết bị chỉ có thể kéo đường dây xuống 0 hoặc thả ra; điện trở pull-up "
            "đưa đường dây về 1 khi không ai kéo.",
            ha="center", va="top", fontsize=8.5, color=XAM)
    luu(fig, "h2_1_bus_open_drain.png")


# ---------------------------------------------------------------- Hình 2.2
def khung_byte():
    """START, 7 bit địa chỉ 0x50, R/W = 0, ACK của slave, STOP."""
    bits = [1, 0, 1, 0, 0, 0, 0, 0]          # 0x50 << 1 | W = 0xA0
    nhan = ["A6", "A5", "A4", "A3", "A2", "A1", "A0", "R/W"]
    fig, ax = plt.subplots(figsize=(10, 3.3))
    T = 1.0
    x0 = 1.0
    n = len(bits) + 1
    ax.set_xlim(0, x0 + n * T + 1.6)
    ax.set_ylim(-1.0, 3.3)
    ax.axis("off")
    # SCL
    ys, yh = 2.0, 2.6
    scl_x, scl_y = [0, x0], [yh, yh]
    for k in range(n):
        a = x0 + k * T
        scl_x += [a, a + 0.25 * T, a + 0.25 * T, a + 0.75 * T, a + 0.75 * T, a + T]
        scl_y += [ys, ys, yh, yh, ys, ys]
    end = x0 + n * T
    scl_x += [end + 0.25, end + 0.25, end + 1.4]
    scl_y += [ys, yh, yh]
    ax.plot(scl_x, scl_y, color=XANH, lw=1.8)
    # SDA
    yl, yH = 0.6, 1.2
    sda_x, sda_y = [0, x0 - 0.5, x0 - 0.5], [yH, yH, yl]
    lv = yl
    for k, b in enumerate(bits + [0]):
        a = x0 + k * T + 0.05
        v = yH if b else yl
        sda_x += [a, a]
        sda_y += [lv, v]
        lv = v
    sda_x += [end + 0.05, end + 0.05, end + 0.6, end + 0.6, end + 1.4]
    sda_y += [lv, yl, yl, yH, yH]
    ax.plot(sda_x, sda_y, color=CAM, lw=1.8)
    ax.text(-0.1, (ys + yh) / 2, "SCL", ha="right", va="center", fontweight="bold", color=XANH)
    ax.text(-0.1, (yl + yH) / 2, "SDA", ha="right", va="center", fontweight="bold", color=CAM)
    # vùng ai lái SDA
    for k in range(n):
        a = x0 + k * T
        mau = "#dce8f7" if k < 8 else "#fbe3c8"
        ax.add_patch(Rectangle((a + 0.05, yl - 0.15), T - 0.05, yH - yl + 0.3, fc=mau, ec="none",
                               zorder=0))
        ax.text(a + T / 2, yl - 0.4, nhan[k] if k < 8 else "ACK", ha="center", fontsize=8)
        if k < 8:
            ax.text(a + T / 2, yH + 0.15, str(bits[k]), ha="center", fontsize=8, color=XAM)
    ax.text(x0 + 8 * T + T / 2, yH + 0.15, "0", ha="center", fontsize=8, color=XAM)
    ax.annotate("START\n(SDA xuống khi SCL cao)", xy=(x0 - 0.5, 0.9), xytext=(x0 - 0.9, -0.55),
                fontsize=8, ha="center", arrowprops=dict(arrowstyle="-", color=XAM, lw=0.8))
    ax.annotate("STOP\n(SDA lên khi SCL cao)", xy=(end + 0.6, 0.9), xytext=(end + 0.75, -0.55),
                fontsize=8, ha="center", arrowprops=dict(arrowstyle="-", color=XAM, lw=0.8))
    ax.add_patch(Rectangle((x0 + 2.0, 2.95), 0.3, 0.18, fc="#dce8f7", ec="none"))
    ax.text(x0 + 2.4, 3.04, "master lái SDA", va="center", fontsize=8)
    ax.add_patch(Rectangle((x0 + 4.6, 2.95), 0.3, 0.18, fc="#fbe3c8", ec="none"))
    ax.text(x0 + 5.0, 3.04, "slave lái SDA (bit thứ 9)", va="center", fontsize=8)
    ax.text(x0 + 4 * T, -0.95, "Byte đầu tiên = địa chỉ 7 bit 0x50 + R/W = 0 → 0xA0 trên dây",
            ha="center", fontsize=8.5, color=XAM)
    luu(fig, "h2_2_khung_byte.png")


# ---------------------------------------------------------------- Hình 3.3
def bon_pha():
    """Hai bit liên tiếp ở trạng thái ADDR/WRITE, theo các nhánh phase của RTL."""
    fig, ax = plt.subplots(figsize=(10, 4.2))
    Q = 1.0
    x0 = 0.6
    ax.set_xlim(-0.6, x0 + 8 * Q + 0.6)
    ax.set_ylim(-2.0, 4.2)
    ax.axis("off")
    ys, yh = 2.3, 3.0
    yl, yH = 1.0, 1.7
    # SCL: thấp ở Q0, cao ở Q1-Q2, thấp ở Q3 (mỗi bit 4 quarter)
    sx, sy = [x0 - 0.5, x0], [ys, ys]
    for b in range(2):
        a = x0 + 4 * b * Q
        sx += [a + Q, a + Q, a + 3 * Q, a + 3 * Q, a + 4 * Q]
        sy += [ys, yh, yh, ys, ys]
    sx += [x0 + 8 * Q + 0.4]
    sy += [ys]
    ax.plot(sx, sy, color=XANH, lw=2)
    # SDA: bit 1 rồi bit 0, đổi ở cuối Q3 của bit trước
    dx = [x0 - 0.5, x0, x0, x0 + 4 * Q, x0 + 4 * Q, x0 + 8 * Q, x0 + 8 * Q, x0 + 8 * Q + 0.4]
    dy = [yl, yl, yH, yH, yl, yl, yH, yH]
    ax.plot(dx, dy, color=CAM, lw=2)
    ax.text(-0.15, (ys + yh) / 2, "SCL", ha="right", va="center", fontweight="bold", color=XANH)
    ax.text(-0.15, (yl + yH) / 2, "SDA", ha="right", va="center", fontweight="bold", color=CAM)
    ax.text(x0 + 2 * Q, yH + 0.12, "bit n = 1", ha="center", fontsize=8.5, color=XAM)
    ax.text(x0 + 6 * Q, yl + 0.12, "bit n+1 = 0", ha="center", fontsize=8.5, color=XAM)
    # lưới quarter
    for k in range(9):
        x = x0 + k * Q
        ax.plot([x, x], [-0.15, 3.35], color="#bbbbbb", lw=0.7, ls=":", zorder=0)
    for k in range(8):
        ax.text(x0 + (k + 0.5) * Q, 3.5, f"Q{k % 4}", ha="center", fontsize=9, fontweight="bold")
    ax.text(x0 + 2 * Q, 3.95, "một bit = 4 quarter = 10 µs", ha="center", fontsize=8.5, color=XAM)
    ax.annotate("", xy=(x0, 3.8), xytext=(x0 + 4 * Q, 3.8),
                arrowprops=dict(arrowstyle="<|-|>", lw=0.8, color=XAM))
    # hành động ở cuối mỗi quarter (bit đầu)
    hanh_dong = [
        (1, "cuối Q0:\nthả SCL"),
        (2, "cuối Q1:\nlấy mẫu SDA\n(khi đọc / ACK)"),
        (3, "cuối Q2:\nkéo SCL xuống"),
        (4, "cuối Q3:\nđặt bit kế tiếp"),
    ]
    for k, chu in hanh_dong:
        x = x0 + k * Q
        y = 0.05 if k % 2 else -0.75
        ax.plot([x, x], [y + 0.1, 0.25], color=DO, lw=0.7)
        ax.plot([x], [0.25], "v", color=DO, ms=6)
        ax.text(x, y, chu, ha="center", va="top", fontsize=8)
    # chú thích thời gian
    ax.annotate("", xy=(x0 + 3 * Q, -1.55), xytext=(x0 + 4 * Q, -1.55),
                arrowprops=dict(arrowstyle="<|-|>", lw=0.8, color=DO))
    ax.text(x0 + 3.0 * Q, -1.8, "tVD;DAT = 2,5 µs", ha="center", fontsize=8, color=DO)
    ax.annotate("", xy=(x0 + 4 * Q, -1.55), xytext=(x0 + 5 * Q, -1.55),
                arrowprops=dict(arrowstyle="<|-|>", lw=0.8, color=DO))
    ax.text(x0 + 5.0 * Q, -1.8, "tSU;DAT = 2,5 µs", ha="center", fontsize=8, color=DO)
    ax.text(x0 + 6.6 * Q, -1.55, "1 quarter = QDIV = 250 chu kỳ clk 100 MHz = 2,5 µs\n"
            "SCL thấp = Q3 + Q0 = 5 µs, SCL cao = Q1 + Q2 = 5 µs", ha="left", va="center",
            fontsize=8, color=XAM)
    luu(fig, "h3_3_bon_pha.png")


# ---------------------------------------------------------------- Hình 4.1
def moi_truong_tb():
    fig, ax = plt.subplots(figsize=(10, 5.0))
    ax.set_xlim(0, 10)
    ax.set_ylim(0, 5.4)
    ax.axis("off")
    hop(ax, 0.2, 3.7, 2.4, 1.2, "Chuỗi test T1–T21\n(tạo lệnh, dữ liệu,\nreset, seed ngẫu nhiên)",
        fc="#f2f2f2", ec="#666", fs=8.5)
    hop(ax, 3.4, 3.7, 2.4, 1.2, "DUT\ni2c_master", fc="#dce8f7", fs=10, bold=True)
    hop(ax, 6.6, 3.7, 3.2, 1.2, "So sánh kết quả: rdata, ack_err,\ndone, busy, đếm byte;\n"
        "bộ nhớ slave so với mô hình", fc="#f2f2f2", ec="#666", fs=8.5)
    hop(ax, 3.4, 5.0 - 0.05, 2.4, 0.42, "SVA: 15 assertion A1–A15", fc="#fde9e9", ec=DO, fs=8.5)
    mui_ten(ax, (2.6, 4.3), (3.4, 4.3))
    ax.text(3.0, 4.42, "lệnh", ha="center", fontsize=7.5)
    mui_ten(ax, (5.8, 4.3), (6.6, 4.3))
    ax.text(6.2, 4.42, "đầu ra", ha="center", fontsize=7.5)
    # bus
    y_scl, y_sda = 2.95, 2.6
    ax.plot([0.6, 9.6], [y_scl, y_scl], color=XANH, lw=2)
    ax.plot([0.6, 9.6], [y_sda, y_sda], color=CAM, lw=2)
    ax.text(0.5, y_scl, "SCL", ha="right", va="center", fontsize=8.5, color=XANH, fontweight="bold")
    ax.text(0.5, y_sda, "SDA", ha="right", va="center", fontsize=8.5, color=CAM, fontweight="bold")
    ax.text(9.65, (y_scl + y_sda) / 2, "pull-up", fontsize=7.5, va="center", color=XAM)
    for x in (4.3, 4.9):
        ax.plot([x, x], [3.7, y_sda if x == 4.9 else y_scl], color="#333", lw=1.1)
    ax.text(5.0, 3.3, "scl_oe / sda_oe\n(open-drain)", fontsize=7, va="center", color=XAM)
    slaves = [("0x50", "1 thanh ghi"), ("0x3C", "giữ SCL 20 µs,\nNACK byte 3"),
              ("0x54", "EEPROM 256 B,\ncon trỏ tự tăng"), ("0x55", "NACK byte\nthanh ghi"),
              ("0x56", "NACK ADDR+R\nsau Sr")]
    for i, (dc, mt) in enumerate(slaves):
        x = 0.35 + i * 1.62
        hop(ax, x, 0.55, 1.45, 1.15, f"Slave {dc}\n{mt}", fc="#fff4e6", ec=CAM, fs=7.5)
        ax.plot([x + 0.5, x + 0.5], [1.7, y_scl], color="#333", lw=0.9)
        ax.plot([x + 0.95, x + 0.95], [1.7, y_sda], color="#333", lw=0.9)
    hop(ax, 8.55, 0.55, 1.35, 1.15, "2 monitor\nbus: đo\n11 thông số\nthời gian", fc="#eaf6ea",
        ec="#3a7d3a", fs=7.5)
    ax.plot([9.0, 9.0], [1.7, y_scl], color="#3a7d3a", lw=0.9, ls="--")
    ax.plot([9.45, 9.45], [1.7, y_sda], color="#3a7d3a", lw=0.9, ls="--")
    ax.text(5.0, 0.15, "Slave và monitor chỉ nhìn hai dây SCL/SDA, không đọc tín hiệu bên trong DUT.",
            ha="center", fontsize=8, color=XAM)
    luu(fig, "h4_1_moi_truong_tb.png")


# ---------------------------------------------------------------- Dạng sóng T9 / T12
def song_tu_vcd():
    from PIL import Image
    if not VCD.exists():
        print("Bỏ qua dạng sóng: không có", VCD)
        return
    with tempfile.TemporaryDirectory() as td:
        for case in ("T9", "T12"):
            out = OUT / f"song_{case}.png"
            subprocess.run([sys.executable, str(ROOT / "sim" / "plot_vcd.py"), str(VCD),
                            "--case", case, "--output", str(out),
                            "--json", str(Path(td) / f"{case}.json")], check=True)
            # bỏ dòng phụ đề có tên tệp nguồn (vùng y 92..140 của ảnh 2400 px)
            im = Image.open(out)
            w, h = im.size
            top = im.crop((0, 0, w, 92))
            bot = im.crop((0, 140, w, h))
            new = Image.new(im.mode, (w, h - 48), "white")
            new.paste(top, (0, 0))
            new.paste(bot, (0, 92))
            new.save(out)
            print("Đã vẽ", out)


if __name__ == "__main__":
    bus_open_drain()
    khung_byte()
    bon_pha()
    moi_truong_tb()
    song_tu_vcd()
