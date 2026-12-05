// T14 interrupt (spec 7.5): irq = IF & IEN at all times; IF set by command
// completion and by AL; IACK clears; IACK + new command in one write; IEN
// toggled while IF = 1. The driver runs in irq mode (waits for irq).
task automatic t14_interrupt();
    int n;
    bit ok;
    logic [7:0] st;
    $display("---- T14 interrupt ----");
    // irq-driven transfers
    i2c_init(PRER_400K, 1'b1);
    use_irq = 1'b1;
    for (int i = 0; i < 4; i++) tx_buf[i] = 8'h90 + i;
    i2c_write(SLV_ADDR, 8'h20, 4, n, ok);
    u_sb.check(ok, "irq-driven write");
    i2c_read(SLV_ADDR, 8'h20, 4, ok);
    u_sb.check(ok, "irq-driven read");
    use_irq = 1'b0;
    u_sb.check(irq === 1'b1, "irq = 1 after the last command (IF = 1, IEN = 1)");
    reg_wr(A_CMD, CMD_IACK);
    @(posedge PCLK); #1;
    u_sb.check(irq === 1'b0, "IACK clears irq");

    // IEN = 0: IF still set, irq stays 0; IEN toggled while IF = 1
    reg_wr(A_CTRL, 8'h80);
    u_sb.expect_byte({SLV_ADDR, 1'b0});
    reg_wr(A_DATA, {SLV_ADDR, 1'b0});
    reg_wr(A_CMD, CMD_STA | CMD_WR | CMD_STO | CMD_IACK);
    // IACK + command in one write: IF cleared at acceptance
    reg_rd(A_CMD, st);
    u_sb.check(st[1] == 1'b1 && st[0] == 1'b0, $sformatf("TIP = 1 and IF = 0 right after CMD|IACK (0x%02h)", st));
    do reg_rd(A_CMD, st); while (st[1]);
    u_sb.check(st[0] == 1'b1 && irq === 1'b0, "IEN = 0: IF = 1 but irq = 0");
    reg_wr(A_CTRL, 8'hC0);
    @(posedge PCLK); #1;
    u_sb.check(irq === 1'b1, "setting IEN while IF = 1 raises irq");
    reg_wr(A_CTRL, 8'h80);
    @(posedge PCLK); #1;
    u_sb.check(irq === 1'b0, "clearing IEN drops irq");
    reg_wr(A_CTRL, 8'hC0);
    reg_wr(A_CMD, CMD_IACK);
    @(posedge PCLK); #1;
    u_sb.check(irq === 1'b0, "IACK with IEN = 1 drops irq");

    // AL raises the interrupt (A4)
    checks_pause();
    aux_start();
    reg_wr(A_DATA, 8'hA0);
    reg_wr(A_CMD, CMD_STA | CMD_WR);
    @(posedge PCLK); #1;
    u_sb.check(irq === 1'b1, "arbitration lost raises irq");
    reg_rd(A_CMD, st);
    u_sb.check(st[5] == 1'b1, "AL = 1");
    aux_stop();
    reg_wr(A_CMD, CMD_IACK);
    @(posedge PCLK); #1;
    u_sb.check(irq === 1'b0, "IACK clears the AL interrupt");
    u_slv.reset_model();
    checks_resume();
    reg_wr(A_CTRL, 8'h80);
    check_idle("T14 end");
endtask
