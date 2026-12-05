"""Xuất doc/bao_cao_do_an.md thành PDF nộp bài.

Chạy từ thư mục gốc gói:  py doc/xuat_pdf.py [--out Nhom11_BaoCao_I2C_Master_IP.pdf]
Cần: Python `markdown`, `pypdf`, `reportlab`; Chrome hoặc Edge (in bằng chế độ headless).
Hai sơ đồ Mermaid được thay bằng PNG vẽ bởi doc/ve_so_do.py (chạy trước nếu chưa có).
Đường dẫn tệp trong báo cáo được in kèm dạng tương đối tính từ thư mục gốc gói.
"""
import argparse
import html
import io
import os
import posixpath
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import markdown
from markdown.extensions.toc import TocExtension
from pypdf import PdfReader, PdfWriter
from reportlab.pdfgen import canvas

DOC = Path(__file__).resolve().parent
ROOT = DOC.parent
SRC = DOC / "bao_cao_do_an.md"

TEN_DE_TAI = "THIẾT KẾ VÀ KIỂM CHỨNG LÕI IP I2C MASTER TRÊN FPGA SỬ DỤNG VERILOG/SYSTEMVERILOG"
MERMAID_HINH = [
    ("fig/so_do_kien_truc.png", "Hình 3.1. Kiến trúc dữ liệu và điều khiển của lõi A"),
    ("fig/so_do_fsm.png", "Hình 3.2. FSM 10 trạng thái của lõi A (rút gọn đường lặp pha/bit)"),
]

BIA = f"""
<section class="bia">
  <div class="bia-truong">ĐẠI HỌC QUỐC GIA THÀNH PHỐ HỒ CHÍ MINH<br>
  <b>TRƯỜNG ĐẠI HỌC KHOA HỌC TỰ NHIÊN</b></div>
  <div class="bia-gach"></div>
  <div class="bia-loai">BÁO CÁO ĐỒ ÁN MÔN HỌC</div>
  <div class="bia-mon">THIẾT KẾ VI MẠCH SỐ VÀ LÕI IP</div>
  <div class="bia-detai-nhan">Đề tài</div>
  <div class="bia-detai">{TEN_DE_TAI}</div>
  <table class="bia-tt">
    <tr><td>Giảng viên hướng dẫn:</td><td><b>Bùi An Đông</b></td></tr>
    <tr><td>Nhóm thực hiện:</td><td><b>Nhóm 11</b></td></tr>
    <tr><td></td><td>Ngô Việt Hoàng – 23200086</td></tr>
    <tr><td></td><td>Trần Đình Khâm – 23200044</td></tr>
  </table>
  <div class="bia-ky">TP. Hồ Chí Minh – Học kỳ 1, năm học 2025–2026</div>
</section>
"""

CSS = """
@page { size: A4; margin: 20mm 18mm 22mm 25mm; }
html { font-family: 'Times New Roman', Times, serif; font-size: 12pt; color: #111; }
body { line-height: 1.42; margin: 0; }
p, li { text-align: justify; }
h1, h2, h3 { font-family: 'Times New Roman', Times, serif; color: #0f2a52; }
h2 { font-size: 16pt; page-break-before: always; border-bottom: 1.5px solid #0f2a52;
     padding-bottom: 3px; margin-top: 0; }
h3 { font-size: 13pt; margin-top: 16px; page-break-after: avoid; }
h4 { font-size: 12pt; page-break-after: avoid; }
table { border-collapse: collapse; width: 100%; margin: 8px 0 12px; font-size: 10pt;
        page-break-inside: auto; }
tr { page-break-inside: avoid; }
th, td { border: 1px solid #9aa7b8; padding: 3px 5px; vertical-align: top; text-align: left; }
th { background: #e6edf7; }
code { font-family: Consolas, 'Courier New', monospace; font-size: 9pt; background: #f3f4f6;
       padding: 0 2px; border-radius: 2px; word-break: break-word; }
pre { background: #f6f7f9; border: 1px solid #dde2ea; padding: 6px 8px; font-size: 8pt;
      white-space: pre-wrap; word-break: break-word; page-break-inside: avoid; }
pre code { background: none; padding: 0; }
blockquote { margin: 8px 0; padding: 4px 10px; border-left: 3px solid #6b8bbf;
             background: #f4f7fc; color: #222; font-size: 11pt; }
blockquote p { text-align: left; }
blockquote code { word-break: break-all; }
figure { margin: 10px 0 14px; text-align: center; page-break-inside: avoid; }
figure img { max-width: 100%; max-height: 150mm; }
figcaption { font-style: italic; font-size: 10.5pt; margin-top: 4px; }
a { color: #1d4e9e; text-decoration: none; }
.duong-dan { font-family: Consolas, monospace; font-size: 7.8pt; color: #666; }
.bia { height: 250mm; display: flex; flex-direction: column; align-items: center;
       text-align: center; border: 3px double #0f2a52; padding: 14mm 12mm; box-sizing: border-box; }
.bia-truong { font-size: 13pt; line-height: 1.5; }
.bia-gach { width: 45%; border-top: 1.5px solid #0f2a52; margin: 6mm 0 22mm; }
.bia-loai { font-size: 15pt; font-weight: bold; letter-spacing: 1px; }
.bia-mon { font-size: 19pt; font-weight: bold; color: #0f2a52; margin: 4mm 0 20mm; }
.bia-detai-nhan { font-size: 12pt; font-style: italic; }
.bia-detai { font-size: 17pt; font-weight: bold; color: #8a1c1c; margin: 3mm 6mm 22mm; line-height: 1.35; }
.bia-tt { width: auto; border: none; font-size: 13pt; margin: 0 auto; }
.bia-tt td { border: none; padding: 2px 8px; }
.bia-ky { margin-top: auto; font-size: 12.5pt; }
.muc-luc { page-break-before: always; }
.muc-luc h2 { page-break-before: avoid; }
.muc-luc ul { list-style: none; padding-left: 0; }
.muc-luc ul ul { padding-left: 18px; }
.muc-luc li { text-align: left; margin: 2px 0; }
.muc-luc > .toc > ul > li > a { font-weight: bold; }
.mo-dau h2:first-child { page-break-before: avoid; }
"""


def slug_github(value, separator="-"):
    """Giống cách GitHub tạo anchor: giữ chữ Unicode, bỏ dấu câu, khoảng trắng thành '-'."""
    value = value.strip().lower()
    value = re.sub(r"[^\w\- ]", "", value, flags=re.UNICODE)
    return value.replace(" ", separator)


def tien_xu_ly(md: str) -> str:
    md = md.replace("\r\n", "\n")
    lines = md.split("\n")
    # bỏ H1 và các dòng thông tin bìa (đã in ở trang bìa)
    bo = re.compile(r"^\*\*(Môn|Nhóm 11|Giảng viên hướng dẫn|Học kỳ|Trường|Ngày cập nhật|Trạng thái):\*\*")
    out = []
    for ln in lines:
        if ln.startswith("# ") and not out:
            continue
        if bo.match(ln):
            continue
        out.append(ln)
    md = "\n".join(out)

    # thay khối mermaid bằng hình
    it = iter(MERMAID_HINH)

    def thay(_m):
        src, cap = next(it)
        return f'\n<figure><img src="{src}" alt=""><figcaption>{cap}</figcaption></figure>\n'

    md = re.sub(r"```mermaid\n.*?\n```", thay, md, flags=re.S)

    # hình markdown -> figure có chú thích
    def hinh(m):
        alt, src = m.group(1), m.group(2)
        return f'<figure><img src="{src}" alt=""><figcaption>{html.escape(alt)}</figcaption></figure>'

    md = re.sub(r"^!\[([^\]]*)\]\(([^)]+)\)\s*$", hinh, md, flags=re.M)
    return md


def hau_xu_ly(body: str) -> str:
    def a_tag(m):
        href, text = m.group(1), m.group(2)
        if href.startswith("#") or re.match(r"^[a-z]+:", href):
            return m.group(0)
        path, _, frag = href.partition("#")
        rel = posixpath.normpath(posixpath.join("doc", path))
        hien = rel + (("#" + frag) if frag else "")
        return f'{text} <span class="duong-dan">({html.escape(hien)})</span>'

    body = re.sub(r'<a href="([^"]+)">(.*?)</a>', a_tag, body, flags=re.S)

    def img(m):
        src = m.group(1)
        if re.match(r"^[a-z]+:", src):
            return m.group(0)
        p = (DOC / src).resolve()
        return f'<img src="{p.as_uri()}"'

    return re.sub(r'<img src="([^"]+)"', img, body)


def tim_trinh_duyet():
    for p in [
        r"C:\Program Files\Google\Chrome\Application\chrome.exe",
        r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
    ]:
        if os.path.exists(p):
            return p
    for name in ("google-chrome", "chromium", "chrome", "msedge"):
        w = shutil.which(name)
        if w:
            return w
    sys.exit("Không tìm thấy Chrome/Edge")


def danh_so_trang(pdf_in: Path, pdf_out: Path):
    writer = PdfWriter(clone_from=str(pdf_in))
    n = len(writer.pages)
    for i, page in enumerate(writer.pages):
        if i == 0:
            continue
        w = float(page.mediabox.width)
        buf = io.BytesIO()
        c = canvas.Canvas(buf, pagesize=(w, float(page.mediabox.height)))
        c.setFont("Times-Roman", 10)
        c.drawCentredString(w / 2, 28, f"{i + 1} / {n}")
        c.save()
        buf.seek(0)
        page.merge_page(PdfReader(buf).pages[0])
    writer.add_metadata({"/Title": TEN_DE_TAI.title(), "/Author": "Nhóm 11",
                         "/Subject": "Thiết kế vi mạch số và lõi IP"})
    with open(pdf_out, "wb") as f:
        writer.write(f)
    return n


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "Nhom11_BaoCao_I2C_Master_IP.pdf"))
    ap.add_argument("--html", help="giữ lại tệp HTML trung gian tại đường dẫn này")
    args = ap.parse_args()

    for src, _ in MERMAID_HINH:
        if not (DOC / src).exists():
            sys.exit(f"Thiếu {src}: chạy py doc/ve_so_do.py trước")

    md_text = tien_xu_ly(SRC.read_text(encoding="utf-8"))
    conv = markdown.Markdown(extensions=[
        "tables", "fenced_code", "sane_lists",
        TocExtension(slugify=slug_github, toc_depth="2-3", title=""),
    ])
    body = hau_xu_ly(conv.convert(md_text))
    toc = conv.toc
    page = f"""<!DOCTYPE html><html lang="vi"><head><meta charset="utf-8">
<title>{TEN_DE_TAI}</title><style>{CSS}</style></head><body>
{BIA}
<section class="muc-luc"><h2>Mục lục</h2>{toc}</section>
<section class="mo-dau">{body}</section>
</body></html>"""

    with tempfile.TemporaryDirectory() as td:
        td = Path(td)
        h = td / "bao_cao.html"
        h.write_text(page, encoding="utf-8")
        if args.html:
            Path(args.html).write_text(page, encoding="utf-8")
        raw = td / "raw.pdf"
        cmd = [tim_trinh_duyet(), "--headless=new", "--disable-gpu", "--no-first-run",
               "--no-pdf-header-footer", "--allow-file-access-from-files",
               f"--user-data-dir={td / 'profile'}", f"--print-to-pdf={raw}", h.as_uri()]
        subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                       timeout=180)
        if not raw.exists():
            sys.exit("Trình duyệt không tạo được PDF")
        n = danh_so_trang(raw, Path(args.out))
    print(f"Đã xuất {args.out} ({n} trang)")


if __name__ == "__main__":
    main()
