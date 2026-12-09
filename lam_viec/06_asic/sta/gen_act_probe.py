#!/usr/bin/env python3
"""
gen_act_probe.py - Sinh module SystemVerilog dem so lan doi trang thai cua TUNG net
trong netlist mo phong GLS (thay cho VCD/SAIF: luot GLS ~7 trieu chu ky, VCD toan
netlist se len hang GB).

  python 06_asic/sta/gen_act_probe.py <netlist_chuc_nang.v> <act_probe.sv>

Module act_probe (top-level thu hai khi bien dich voi tb_i2c_master):
  - moi net dut.<ten> co mot always @(...) tang bo dem;
  - dem canh len clk cua TB de ra so chu ky;
  - cuoi mo phong ghi file +ACT=<duong_dan>: dong 1 "CYCLES <n>", sau do "<net> <so_lan_doi>".
sta.py doc file nay (bien moi truong STA_ACT) -> alpha(net) = so_lan_doi / so_chu_ky
(chuyen/chu ky, cung don vi voi ALPHA mac dinh 0.1). Lan doi x->0/1 luc reset bi
dem them 1 lan moi net, khong dang ke so voi hang trieu chu ky.
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sta  # noqa: E402

net_f, out_f = sys.argv[1], Path(sys.argv[2])
_, cells = sta.parse_netlist(net_f)
nets = sorted({n for c in cells for n in c["pins"].values()
               if n and not re.match(r"^\d", n) and n != "clk"})
L = ["// Sinh boi 06_asic/sta/gen_act_probe.py - KHONG sua tay",
     f"// Netlist: {Path(net_f).name}, {len(nets)} net",
     "`timescale 1ns/1ps",
     "module act_probe;",
     f"  longint cnt [0:{len(nets) - 1}];",
     "  longint cycles = 0;",
     "  string  f_out;",
     "  integer fd, i;",
     f"  initial for (i = 0; i < {len(nets)}; i = i + 1) cnt[i] = 0;",
     "  always @(posedge tb_i2c_master.clk) cycles = cycles + 1;"]
for i, n in enumerate(nets):
    L.append(f"  always @(tb_i2c_master.dut.{n}) cnt[{i}] = cnt[{i}] + 1;")
L += ["  final begin",
      '    if (!$value$plusargs("ACT=%s", f_out)) f_out = "act.txt";',
      '    fd = $fopen(f_out, "w");',
      '    $fdisplay(fd, "CYCLES %0d", cycles);']
for i, n in enumerate(nets):
    L.append(f'    $fdisplay(fd, "{n} %0d", cnt[{i}]);')
L += ["    $fclose(fd);", "  end", "endmodule", ""]
out_f.write_text("\n".join(L), encoding="utf-8")
print(f"ACT_PROBE: {len(nets)} net -> {out_f}")
