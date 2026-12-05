// T02 reg_rw: RW registers over APB (spec 5, 6): walking 1/0 and random
// patterns, reserved bits, TXR write-only / RXR, PRER lock while EN=1,
// PADDR[1:0] aliasing, unmapped writes, CMD without command bits.
task automatic t02_reg_rw();
    logic [7:0] d, v;
    logic [4:0] a;
    int rise0;
    $display("---- T02 reg_rw ----");
    rise0 = u_mon.n_scl_rise;
    // PRER_LO / PRER_HI: walking ones, walking zeros, random
    for (int r = 0; r < 2; r++) begin
        a = (r == 0) ? A_PRER_LO : A_PRER_HI;
        for (int i = 0; i < 8; i++) begin
            v = 8'h01 << i;
            reg_wr(a, v); reg_rd(a, d); u_sb.cmp8(d, v, $sformatf("reg 0x%02h walking 1", a));
            v = ~v;
            reg_wr(a, v); reg_rd(a, d); u_sb.cmp8(d, v, $sformatf("reg 0x%02h walking 0", a));
        end
        for (int i = 0; i < 8; i++) begin
            v = rnd32() & 32'hFF;
            reg_wr(a, v); reg_rd(a, d); u_sb.cmp8(d, v, $sformatf("reg 0x%02h random", a));
        end
    end
    // CTRL: reserved bits read 0
    reg_wr(A_CTRL, 8'hFF); reg_rd(A_CTRL, d); u_sb.cmp8(d, 8'hC0, "CTRL = 0xFF -> reads 0xC0");
    reg_wr(A_CTRL, 8'h3F); reg_rd(A_CTRL, d); u_sb.cmp8(d, 8'h00, "CTRL reserved bits only");
    reg_wr(A_CTRL, 8'h40); reg_rd(A_CTRL, d); u_sb.cmp8(d, 8'h40, "CTRL IEN only");
    // PRER locked while EN = 1
    reg_wr(A_CTRL, 8'h00);
    reg_wr(A_PRER_LO, 8'h31); reg_wr(A_PRER_HI, 8'h00);
    reg_wr(A_CTRL, 8'h80);
    reg_wr(A_PRER_LO, 8'hAA); reg_wr(A_PRER_HI, 8'h55);
    reg_rd(A_PRER_LO, d); u_sb.cmp8(d, 8'h31, "PRER_LO write ignored while EN = 1");
    reg_rd(A_PRER_HI, d); u_sb.cmp8(d, 8'h00, "PRER_HI write ignored while EN = 1");
    reg_wr(A_CTRL, 8'h00);
    reg_wr(A_PRER_LO, 8'hAA); reg_rd(A_PRER_LO, d); u_sb.cmp8(d, 8'hAA, "PRER_LO writable again with EN = 0");
    // PADDR[1:0] ignored
    reg_wr(5'h05, 8'h3C); reg_rd(5'h07, d); u_sb.cmp8(d, 8'h3C, "0x05/0x07 alias PRER_HI");
    // TXR is write-only: 0x0C reads RXR (0 after reset)
    reg_wr(A_DATA, 8'h96); reg_rd(A_DATA, d); u_sb.cmp8(d, 8'h00, "0x0C reads RXR, not TXR");
    // unmapped writes have no effect
    reg_wr(5'h14, 8'hFF); reg_wr(5'h18, 8'hFF); reg_wr(5'h1C, 8'hFF);
    reg_rd(A_PRER_LO, d); u_sb.cmp8(d, 8'hAA, "PRER_LO unchanged by unmapped writes");
    reg_rd(A_PRER_HI, d); u_sb.cmp8(d, 8'h3C, "PRER_HI unchanged by unmapped writes");
    reg_rd(A_CTRL, d);    u_sb.cmp8(d, 8'h00, "CTRL unchanged by unmapped writes");
    // CMD with only reserved / ACK bits: no command, STATUS unchanged
    reg_wr(A_CTRL, 8'h80);
    reg_wr(A_CMD, 8'h0E);
    repeat (20) @(posedge PCLK);
    reg_rd(A_CMD, d); u_sb.cmp8(d, 8'h00, "CMD without STA/STO/RD/WR does nothing");
    u_sb.check(u_mon.n_scl_rise == rise0 && dut_scl_oe === 1'b0 && dut_sda_oe === 1'b0, "no bus activity in T02");
    // restore defaults
    reg_wr(A_CTRL, 8'h00);
    reg_wr(A_PRER_LO, 8'hC7); reg_wr(A_PRER_HI, 8'h00);
endtask
