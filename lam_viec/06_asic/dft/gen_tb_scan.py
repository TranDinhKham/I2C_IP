#!/usr/bin/env python3
"""
gen_tb_scan.py - Sinh testbench chay vector ATPG tren netlist scan (mo hinh cell that)

  python 06_asic/dft/gen_tb_scan.py <i2c_master_scan.v> <thu_muc_atpg>

Doc thu tu PI/PO tu dau patterns.txt (do atpg.py ghi), sinh:
  patterns.mem      - moi dong 1 mau nhi phan (PI | nap chain | PO ky vong | chup ky vong)
  tb_scan_atpg.sv   - TB:
    1. Chain test: test_mode = 1, scan_en = 1, day mau 0,0,1,1,... qua 2N chu ky,
       scan_out phai lap lai dung mau tre N chu ky (chain lien, dung thu tu, dung N).
    2. Moi mau ATPG: shift N chu ky nap chain (dong thoi do ra phan chup cua mau
       truoc, so voi ky vong), scan_en = 0 + dat PI, kiem PO ky vong, 1 xung clk
       chup. Mau cuoi duoc do ra bang N chu ky shift cuoi.
  Ket qua: SCAN_ATPG checks=.. errors=.. -> SCAN_ATPG_PASSED / FAILED
Truoc canh shift t (t = 0..N-1): scan_out = FF(N-1-t), scan_in = nap[N-1-t].
"""
import re
import sys
from pathlib import Path

NET, D = Path(sys.argv[1]), Path(sys.argv[2])
lines = (D / "patterns.txt").read_text(encoding="utf-8").splitlines()
PI = lines[0].split(":", 1)[1].split()
PO = lines[1].split(":", 1)[1].split()
N = int(re.search(r"chain: (\d+)", lines[2]).group(1))
pats = [ln.replace("_", "") for ln in lines[3:] if ln.strip()]
NPI, NPO = len(PI), len(PO)
Wd = NPI + N + NPO + N
assert all(len(p) == Wd for p in pats)
(D / "patterns.mem").write_text("// sinh boi gen_tb_scan.py\n" + "\n".join(pats) + "\n", encoding="utf-8")

txt = NET.read_text(encoding="utf-8")
decl = re.findall(r"^\s*(input|output)\s+(?:\[(\d+):0\]\s+)?(\w+);", txt, re.M)
tb_decl, conn = [], []
for d, r, n in decl:
    w = f"[{r}:0] " if r else ""
    if n == "clk":
        tb_decl.append("reg clk = 0;")
    elif d == "input":
        tb_decl.append(f"reg {w}{n} = 0;")
    else:
        tb_decl.append(f"wire {w}{n};")
    conn.append(f".{n}({n})")

apply_pi = "\n".join(f"        {p} = v[{Wd - 1 - i}];" for i, p in enumerate(PI))
check_po = "\n".join(
    f"        if ({p} !== v[{Wd - 1 - (NPI + N + j)}]) begin errors = errors + 1; if (errors < 20) "
    f"$display(\"[FAIL] mau %0d PO {p} = %b, ky vong %b\", k, {p}, v[{Wd - 1 - (NPI + N + j)}]); end checks = checks + 1;"
    for j, p in enumerate(PO))

tb = f"""// Sinh boi 06_asic/dft/gen_tb_scan.py - KHONG sua tay
`timescale 1ns/1ps
module tb_scan_atpg;
    localparam integer N = {N}, NPI = {NPI}, NPO = {NPO}, W = {Wd}, P = {len(pats)};
    {chr(10).join('    ' + x for x in tb_decl).strip()}
    i2c_master_scan dut ({', '.join(conn)});
    always #5 clk = ~clk;

    reg [W-1:0] mem [0:P-1];
    reg [W-1:0] v, vprev;
    integer checks = 0, errors = 0, k, t;

    task apply_pi;
        begin
{apply_pi}
        end
    endtask
    task check_po;
        begin
{check_po}
        end
    endtask

    // dat tin hieu o canh xuong, so sanh truoc canh len
    initial begin
        $readmemb("patterns.mem", mem);
        rst_n = 1; test_mode = 1; scan_en = 1; scan_in = 0;
        repeat (3) @(negedge clk);

        // ---- 1. chain test: mau 0011 lap lai, 2N chu ky ----
        for (t = 0; t < 2 * N; t = t + 1) begin
            @(negedge clk);
            if (t >= N) begin
                checks = checks + 1;
                if (scan_out !== (((t - N) >> 1) & 1)) begin
                    errors = errors + 1;
                    if (errors < 20) $display("[FAIL] chain test t=%0d scan_out=%b", t, scan_out);
                end
            end
            scan_in = (t >> 1) & 1;
        end
        $display("CHAIN_TEST N=%0d checks=%0d errors=%0d", N, checks, errors);

        // ---- 2. vector ATPG ----
        for (k = 0; k <= P; k = k + 1) begin
            if (k < P) v = mem[k];
            for (t = 0; t < N; t = t + 1) begin
                @(negedge clk);
                scan_en = 1;     // bat SAU canh chup (canh len ngay truoc canh xuong nay)
                if (k > 0) begin
                    checks = checks + 1;
                    if (scan_out !== vprev[N - 1 - t]) begin
                        errors = errors + 1;
                        if (errors < 20) $display("[FAIL] mau %0d do ra FF%0d = %b, ky vong %b", k - 1, N - 1 - t, scan_out, vprev[N - 1 - t]);
                    end
                end
                scan_in = (k < P) ? v[W - 1 - NPI - (N - 1 - t)] : 1'b0;
            end
            if (k < P) begin
                @(negedge clk);
                scan_en = 0;
                apply_pi;
                #1 check_po;
                // phan chup ky vong cua mau nay, chi so 0..N-1
                for (t = 0; t < N; t = t + 1) vprev[t] = v[N - 1 - t];
            end
        end
        $display("SCAN_ATPG patterns=%0d checks=%0d errors=%0d", P, checks, errors);
        if (errors == 0) $display("SCAN_ATPG_PASSED"); else $display("SCAN_ATPG_FAILED");
        $finish;
    end
endmodule
"""
(D / "tb_scan_atpg.sv").write_text(tb, encoding="utf-8")
print(f"gen_tb_scan: {len(pats)} mau, chain {N}, PI {NPI}, PO {NPO} -> tb_scan_atpg.sv")
