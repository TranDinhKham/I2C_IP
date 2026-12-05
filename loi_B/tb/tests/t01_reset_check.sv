// T01 reset_check: reset values of every register (spec 6.1), pins during and
// after reset (spec 4.1), reads during reset, unmapped addresses, idle bus.
task automatic t01_reset_check();
    logic [7:0] d;
    $display("---- T01 reset_check ----");
    // pins and reads while PRESETn is low
    PRESETn = 1'b0;
    repeat (3) @(posedge PCLK); #1;
    u_sb.check(dut_scl_oe === 1'b0 && dut_sda_oe === 1'b0, "scl_oe/sda_oe = 0 during reset");
    u_sb.check(irq === 1'b0, "irq = 0 during reset");
    u_sb.check(PREADY === 1'b1 && PSLVERR === 1'b0, "PREADY = 1, PSLVERR = 0 during reset");
    u_sb.check(PRDATA === 8'h00, "PRDATA = 0 when PSEL = 0");
    reg_rd(A_PRER_LO, d); u_sb.cmp8(d, 8'hC7, "PRER_LO read during reset");
    reg_rd(A_CMD, d);     u_sb.cmp8(d, 8'h00, "STATUS read during reset");
    #2 PRESETn = 1'b1;
    repeat (20) @(posedge PCLK);
    // after reset
    reg_rd(A_PRER_LO, d); u_sb.cmp8(d, 8'hC7, "PRER_LO reset value");
    reg_rd(A_PRER_HI, d); u_sb.cmp8(d, 8'h00, "PRER_HI reset value");
    reg_rd(A_CTRL, d);    u_sb.cmp8(d, 8'h00, "CTRL reset value");
    reg_rd(A_DATA, d);    u_sb.cmp8(d, 8'h00, "RXR reset value");
    reg_rd(A_CMD, d);     u_sb.cmp8(d, 8'h00, "STATUS reset value");
    reg_rd(5'h14, d);     u_sb.cmp8(d, 8'h00, "unmapped 0x14 reads 0");
    reg_rd(5'h18, d);     u_sb.cmp8(d, 8'h00, "unmapped 0x18 reads 0");
    reg_rd(5'h1C, d);     u_sb.cmp8(d, 8'h00, "unmapped 0x1C reads 0");
    reg_rd(5'h01, d);     u_sb.cmp8(d, 8'hC7, "PADDR[1:0] ignored (0x01 aliases PRER_LO)");
    reg_rd(5'h02, d);     u_sb.cmp8(d, 8'hC7, "PADDR[1:0] ignored (0x02 aliases PRER_LO)");
    reg_rd(5'h03, d);     u_sb.cmp8(d, 8'hC7, "PADDR[1:0] ignored (0x03 aliases PRER_LO)");
    u_sb.check(dut_scl_oe === 1'b0 && dut_sda_oe === 1'b0 && irq === 1'b0, "pins idle after reset");
    u_sb.check(scl === 1'b1 && sda === 1'b1, "bus idle (pulled up) after reset");
    u_sb.check(u_mon.n_scl_rise == 0 && u_mon.n_start == 0, "no bus activity");
endtask
