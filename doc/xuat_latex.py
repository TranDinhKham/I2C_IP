"""Sinh báo cáo LaTeX từ doc/bao_cao_do_an.md rồi biên dịch bằng XeLaTeX.

Nội dung giữ một nguồn duy nhất là tệp markdown; script này chỉ đổi sang LaTeX
(bìa có logo, trang tóm tắt, mục lục, mỗi chương sang trang mới) và gọi xelatex hai lần
để mục lục đúng số trang.

Chạy từ thư mục gốc gói:
    py doc/xuat_latex.py                      # ra Nhom11_BaoCao_I2C_Master_IP.pdf ở gốc
    py doc/xuat_latex.py --out D:/tmp/a.pdf   # ghi PDF ra chỗ khác
    py doc/xuat_latex.py --chi-tex            # chỉ sinh doc/latex/bao_cao.tex
Cần: XeLaTeX (MiKTeX hoặc TeX Live) với font Latin Modern.
"""
import argparse
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

DOC = Path(__file__).resolve().parent
ROOT = DOC.parent
MD = DOC / "bao_cao_do_an.md"
TEXDIR = DOC / "latex"

# ------------------------------------------------------------------ chữ thường
ESC = {"\\": r"\textbackslash{}", "{": r"\{", "}": r"\}", "$": r"\$", "&": r"\&",
       "#": r"\#", "%": r"\%", "_": r"\_", "~": r"\textasciitilde{}", "^": r"\textasciicircum{}"}


def esc(s):
    return "".join(ESC.get(c, c) for c in s)


def esc_code(s):
    """Chữ trong `code`: thoát ký tự đặc biệt, cho phép ngắt dòng sau / _ . ,"""
    out = []
    for c in s:
        out.append(ESC.get(c, c))
        if c in "/_.,=":
            out.append(r"\allowbreak{}")
    return "".join(out)


def inline(s):
    """Định dạng trong dòng: `code`, **đậm**, *nghiêng*, [chữ](link)."""
    parts = re.split(r"(`[^`]+`)", s)
    out = []
    for p in parts:
        if p.startswith("`") and p.endswith("`") and len(p) > 1:
            out.append(r"\texttt{" + esc_code(p[1:-1]) + "}")
            continue
        p = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", p)          # link: giữ chữ
        p = esc(p).replace("/", r"/\allowbreak{}")
        p = re.sub(r"\*\*(.+?)\*\*", r"\\textbf{\1}", p)
        p = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])", r"\\emph{\1}", p)
        out.append(p)
    return "".join(out)


# ------------------------------------------------------------------ bảng
def tach_dong_bang(line):
    line = line.strip()
    if line.startswith("|"):
        line = line[1:]
    if line.endswith("|"):
        line = line[:-1]
    return [c.strip() for c in line.split("|")]


def bang(rows):
    head, body = rows[0], rows[2:]
    n = len(head)
    # độ rộng cột theo độ dài chữ (căn bậc hai để cột ngắn không quá hẹp)
    lens = []
    for j in range(n):
        cells = [r[j] if j < len(r) else "" for r in [head] + body]
        avg = sum(len(c) for c in cells) / len(cells)
        mx = max(len(c) for c in cells)
        lens.append(max(min(mx, 0.6 * mx + 0.4 * avg), 3) ** 0.5)
    tong = sum(lens)
    nho = r"\small" if n >= 3 or sum(len(c) for c in head) > 40 else ""
    specs = [r">{\raggedright\arraybackslash}p{%.3f\linewidth}" % (0.96 * w / tong - 0.012) for w in lens]
    out = [r"{" + nho + r"\setlength{\tabcolsep}{4pt}\renewcommand{\arraystretch}{1.15}",
           r"\begin{longtable}{|" + "|".join(specs) + "|}"]
    hdr = " & ".join(r"\textbf{" + inline(c) + "}" for c in head) + r" \\ \hline"
    out += [r"\hline", hdr, r"\endfirsthead", r"\hline", hdr, r"\endhead"]
    for r in body:
        r = (r + [""] * n)[:n]
        out.append(" & ".join(inline(c) for c in r) + r" \\ \hline")
    out += [r"\end{longtable}}", ""]
    return out


# ------------------------------------------------------------------ hình
def hinh(alt, path):
    m = re.match(r"(Hình\s+[\d.]+)\.?\s*(.*)", alt)
    so, cap = (m.group(1).rstrip("."), m.group(2)) if m else ("", alt)
    src = (DOC / path).resolve()
    rel = Path("..") / path                     # .tex nằm trong doc/latex/
    try:
        from PIL import Image
        w, h = Image.open(src).size
    except Exception:
        w, h = 1000, 600
    ratio = w / h
    width = r"\linewidth" if ratio > 1.6 else (r"0.8\linewidth" if ratio > 1.1 else r"0.6\linewidth")
    return [r"\begin{figure}[H]", r"\centering",
            r"\includegraphics[width=" + width + r",height=0.42\textheight,keepaspectratio]{" + rel.as_posix() + "}",
            r"\caption*{\small\textbf{" + esc(so) + r".} " + inline(cap) + "}",
            r"\end{figure}", ""]


# ------------------------------------------------------------------ chuyển cả tệp
def chuyen(md_text):
    lines = md_text.replace("\r\n", "\n").split("\n")
    meta, title, i = {}, "", 0
    # bìa: H1 + các dòng **Khóa:** giá trị cho tới tiêu đề ## đầu tiên
    while i < len(lines) and not lines[i].startswith("## "):
        ln = lines[i].strip()
        if ln.startswith("# "):
            title = ln[2:].strip()
        m = re.match(r"\*\*(.+?):\*\*\s*(.*)", ln)
        if m:
            meta[m.group(1)] = m.group(2).strip().rstrip(".")
        i += 1

    body, abstract, keywords = [], [], ""
    para, lst = [], None          # lst: 'itemize' | 'enumerate'
    in_abs = False

    def flush_para():
        if para:
            (abstract if in_abs else body).append(inline(" ".join(para)))
            (abstract if in_abs else body).append("")
            para.clear()

    def close_list():
        nonlocal lst
        if lst:
            body.append(r"\end{" + lst + "}")
            body.append("")
            lst = None

    while i < len(lines):
        ln = lines[i]
        s = ln.strip()
        # khối code
        if s.startswith("```"):
            flush_para(); close_list()
            i += 1
            code = []
            while i < len(lines) and not lines[i].strip().startswith("```"):
                code.append(lines[i])
                i += 1
            # tự dựng khung code: listings không ngắt được dòng có chữ tiếng Việt dưới XeLaTeX
            dong = [esc(c.rstrip()).replace(" ", r"\ ") or r"\mbox{}" for c in code]
            body.append(r"\begin{khungcode}" + r"\par ".join(dong) + r"\end{khungcode}")
            body.append("")
            i += 1
            continue
        # tiêu đề
        m = re.match(r"(#{2,4})\s+(.*)", s)
        if m:
            flush_para(); close_list()
            lv, text = len(m.group(1)), m.group(2).strip()
            in_abs = False
            if lv == 2:
                if text.lower().startswith("tóm tắt"):
                    in_abs = True
                else:
                    text = re.sub(r"^\d+\.\s*", "", text)
                    body += [r"\section{" + inline(text) + "}", ""]
            elif lv == 3:
                mm = re.match(r"^\d+\.\d+\s+(.*)", text)
                if mm:
                    body += [r"\subsection{" + inline(mm.group(1)) + "}", ""]
                else:
                    body += [r"\subsection*{" + inline(text) + "}",
                             r"\addcontentsline{toc}{subsection}{" + inline(text) + "}", ""]
            else:
                body += [r"\subsubsection*{" + inline(text) + "}", ""]
            i += 1
            continue
        # bảng
        if s.startswith("|"):
            flush_para(); close_list()
            rows = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                rows.append(tach_dong_bang(lines[i]))
                i += 1
            body += bang(rows)
            continue
        # hình
        m = re.match(r"!\[(.*)\]\((.+)\)\s*$", s)
        if m:
            flush_para(); close_list()
            body += hinh(m.group(1), m.group(2))
            i += 1
            continue
        # danh sách
        m = re.match(r"([-*]|\d+\.)\s+(.*)", s)
        if m and not ln.startswith("    "):
            flush_para()
            kind = "enumerate" if m.group(1)[0].isdigit() else "itemize"
            if lst != kind:
                close_list()
                body.append(r"\begin{" + kind + "}")
                lst = kind
            item = [m.group(2)]
            i += 1
            while i < len(lines) and lines[i].startswith("  ") and lines[i].strip() \
                    and not re.match(r"\s*([-*]|\d+\.)\s", lines[i]):
                item.append(lines[i].strip())
                i += 1
            body.append(r"\item " + inline(" ".join(item)))
            continue
        # dòng trống
        if not s:
            flush_para(); close_list()
            i += 1
            continue
        # từ khóa trong phần tóm tắt
        if in_abs:
            mk = re.match(r"\*\*Từ khóa:\*\*\s*(.*)", s)
            if mk:
                flush_para()
                keywords = mk.group(1).strip()
                i += 1
                continue
        close_list()
        para.append(s)
        i += 1
    flush_para(); close_list()
    return title, meta, abstract, keywords, body


PREAMBLE = r"""\documentclass[12pt,a4paper]{article}
\usepackage{fontspec}
\setmainfont{Latin Modern Roman}
\setsansfont{Latin Modern Sans}
\setmonofont{Latin Modern Mono}
\usepackage[left=3cm,right=2.5cm,top=3.2cm,bottom=2.8cm]{geometry}
\usepackage{graphicx}
\usepackage{float}
\usepackage{caption}
\captionsetup{font=small,justification=centering,skip=4pt}
\usepackage{longtable}
\usepackage{array}
\usepackage{xcolor}
\usepackage{enumitem}
\setlist{itemsep=2pt,topsep=4pt}
\usepackage{titlesec}
\usepackage{fancyhdr}
\usepackage{newunicodechar}
\newunicodechar{≈}{\ensuremath{\approx}}
\newunicodechar{≤}{\ensuremath{\leq}}
\newunicodechar{≥}{\ensuremath{\geq}}
\usepackage[hidelinks]{hyperref}
\hypersetup{pdftitle={@TITLE@},pdfauthor={@AUTHOR@}}
\setlength{\parindent}{0pt}
\setlength{\parskip}{6pt plus 2pt}
\emergencystretch=3em
% tiếng Việt không ngắt âm tiết: tắt ngắt từ kiểu tiếng Anh
\hyphenpenalty=10000
\exhyphenpenalty=10000
\renewcommand{\contentsname}{Mục lục}
% mỗi chương sang trang mới, có đường kẻ ngang phía trên tiêu đề như mẫu
\newcommand{\vachngang}{\noindent\rule{\textwidth}{0.6pt}\par\vspace{14pt}}
\titleformat{\section}{\normalfont\Large\bfseries}{\thesection}{0.8em}{}[]
\titleformat{\subsection}{\normalfont\large\bfseries}{\thesubsection}{0.8em}{}
\titlespacing*{\section}{0pt}{0pt}{12pt}
\titlespacing*{\subsection}{0pt}{14pt}{6pt}
\let\oldsection\section
\renewcommand{\section}{\clearpage\vachngang\oldsection}
\newenvironment{khungcode}
  {\par\vspace{2pt}\noindent\begin{lrbox}{0}\begin{minipage}{\dimexpr\linewidth-2\fboxsep-2\fboxrule\relax}%
   \ttfamily\footnotesize\raggedright\setlength{\parskip}{0pt}\everypar{\hangindent=2em\hangafter=1}}
  {\end{minipage}\end{lrbox}\fcolorbox{black!40}{black!3}{\usebox{0}}\par\vspace{2pt}}
\pagestyle{fancy}
\fancyhf{}
\fancyhead[L]{\small\textit{@SHORT@}}
\fancyhead[R]{\small\textit{Nhóm 11}}
\fancyfoot[C]{\small\thepage}
\renewcommand{\headrulewidth}{0pt}
\fancypagestyle{plain}{\fancyhf{}\fancyfoot[C]{\small\thepage}\renewcommand{\headrulewidth}{0pt}}
"""


def tex_doc(title, meta, abstract, keywords, body):
    nhom = meta.get("Nhóm 11", "")
    pre = (PREAMBLE.replace("@TITLE@", esc(title))
           .replace("@AUTHOR@", esc("Nhóm 11: " + nhom))
           .replace("@SHORT@", "Lõi IP I2C Master trên FPGA"))
    ten = [inline(x.strip()) for x in nhom.split(";") if x.strip()]
    cover = [r"\begin{document}", r"\begin{titlepage}", r"\centering",
             r"{\large\textbf{ĐẠI HỌC QUỐC GIA THÀNH PHỐ HỒ CHÍ MINH}\\[2pt]",
             r"\textbf{TRƯỜNG ĐẠI HỌC KHOA HỌC TỰ NHIÊN}\par}",
             r"\vspace{1.6cm}",
             r"\includegraphics[width=4.2cm]{../hinh/logo_khtn.png}\par",
             r"\vspace{1.4cm}",
             r"{\large BÁO CÁO ĐỒ ÁN MÔN HỌC\par}\vspace{4pt}",
             r"{\large " + inline(meta.get("Môn", "")) + r"\par}",
             r"\vspace{1.2cm}",
             r"{\LARGE\bfseries " + inline(title) + r"\par}",
             r"\vspace{2cm}",
             r"{\large\textbf{Nhóm 11}\par}\vspace{6pt}",
             r"{\large " + r"\\[3pt] ".join(ten) + r"\par}",
             r"\vfill",
             r"{\large Giảng viên hướng dẫn: " + inline(meta.get("Giảng viên hướng dẫn", "")) + r"\par}",
             r"\vspace{8pt}",
             r"{\large " + inline(meta.get("Học kỳ", "")) + r"\par}",
             r"\vspace{8pt}",
             r"{\large TP. Hồ Chí Minh, tháng 12/2026\par}",
             r"\end{titlepage}", ""]
    front = [r"\pagenumbering{roman}", r"\setcounter{page}{2}",
             r"\vachngang", r"{\noindent\Large\bfseries Tóm tắt\par}", r"\vspace{18pt}",
             r"\addcontentsline{toc}{section}{Tóm tắt}"]
    front += abstract
    if keywords:
        front += [r"\vspace{12pt}", r"\noindent\textit{Từ khóa: " + inline(keywords) + "}", ""]
    front += [r"\tableofcontents", r"\clearpage",
              r"\pagenumbering{arabic}", ""]
    return "\n".join([pre] + cover + front + body + [r"\end{document}", ""])


def bien_dich(tex, out_pdf):
    xe = shutil.which("xelatex")
    if not xe:
        sys.exit("Không tìm thấy xelatex trong PATH")
    with tempfile.TemporaryDirectory() as td:
        for lan in (1, 2):
            r = subprocess.run([xe, "-interaction=nonstopmode", "-halt-on-error",
                                "-output-directory", td, tex.name],
                               cwd=tex.parent, capture_output=True, text=True,
                               encoding="utf-8", errors="replace")
            if r.returncode != 0:
                log = Path(td) / (tex.stem + ".log")
                tail = log.read_text(encoding="utf-8", errors="replace")[-3000:] if log.exists() else r.stdout[-3000:]
                sys.exit(f"xelatex lỗi ở lượt {lan}:\n{tail}")
        log = (Path(td) / (tex.stem + ".log")).read_text(encoding="utf-8", errors="replace")
        thieu = sorted(set(re.findall(r"Missing character: There is no (\S+)", log)))
        if thieu:
            print("Cảnh báo, font thiếu ký tự:", " ".join(thieu))
        tran = len(re.findall(r"Overfull \\hbox \((\d+\.\d+)pt", log))
        print(f"Overfull hbox: {tran}")
        shutil.copyfile(Path(td) / (tex.stem + ".pdf"), out_pdf)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "Nhom11_BaoCao_I2C_Master_IP.pdf"))
    ap.add_argument("--chi-tex", action="store_true", help="chỉ sinh tệp .tex, không biên dịch")
    a = ap.parse_args()
    TEXDIR.mkdir(exist_ok=True)
    tex = TEXDIR / "bao_cao.tex"
    tex.write_text(tex_doc(*chuyen(MD.read_text(encoding="utf-8"))), encoding="utf-8", newline="\n")
    print("Đã sinh", tex)
    if a.chi_tex:
        return
    bien_dich(tex, Path(a.out))
    try:
        from pypdf import PdfReader
        print(f"Đã xuất {a.out} ({len(PdfReader(a.out).pages)} trang)")
    except Exception:
        print("Đã xuất", a.out)


if __name__ == "__main__":
    main()
