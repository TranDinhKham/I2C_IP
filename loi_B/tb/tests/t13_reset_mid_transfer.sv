// T13 reset_mid_transfer (spec 12):
//  (a) PRESETn asserted while the DUT transmits the pointer byte of a write
//  (b) PRESETn asserted while the slave drives SDA low during a read
// Expected: pins and irq = 0 as soon as PRESETn = 0; after reset every
// register (incl. BUSY) has its reset value; in (b) a STA|WR with SDA stuck
// low ends with AL (A2); once the slave is idle again a full transaction
// passes.
task automatic t13_regs_reset_values(input string what);
    logic [7:0] d;
    reg_rd(A_PRER_LO, d); u_sb.cmp8(d, 8'hC7, {what, ": PRER_LO after reset"});
    reg_rd(A_PRER_HI, d); u_sb.cmp8(d, 8'h00, {what, ": PRER_HI after reset"});
    reg_rd(A_CTRL, d);    u_sb.cmp8(d, 8'h00, {what, ": CTRL after reset"});
    reg_rd(A_DATA, d);    u_sb.cmp8(d, 8'h00, {what, ": RXR after reset"});
    reg_rd(A_CMD, d);     u_sb.cmp8(d, 8'h00, {what, ": STATUS after reset (BUSY = 0)"});
endtask

task automatic t13_reset_now(input string what);
    PRESETn = 1'b0;
    #1;
    u_sb.check(dut_scl_oe === 1'b0 && dut_sda_oe === 1'b0 && irq === 1'b0,
               {what, ": scl_oe, sda_oe, irq = 0 immediately when PRESETn = 0"});
    repeat (10) @(posedge PCLK);
    #2 PRESETn = 1'b1;
    repeat (30) @(posedge PCLK);
endtask

// copy the slave memory into the reference model (the slave may have
// stored part of an interrupted write)
task automatic t13_resync_ref();
    for (int i = 0; i < 256; i++) u_sb.ref_mem[i] = u_slv.mem[i];
    u_sb.ref_ptr = u_slv.ptr;
endtask

task automatic t13_reset_mid_transfer();
    int n;
    bit ok;
    logic [7:0] st;
    $display("---- T13 reset_mid_transfer ----");

    // (a) reset while the DUT sends the pointer byte
    $display("  (a) reset during a DUT-driven byte");
    i2c_init(PRER_100K, 1'b1);
    checks_pause();
    reg_wr(A_DATA, {SLV_ADDR, 1'b0});
    reg_wr(A_CMD, CMD_STA | CMD_WR | CMD_IACK);
    do reg_rd(A_CMD, st); while (st[1]);
    reg_wr(A_DATA, 8'h5C);
    reg_wr(A_CMD, CMD_WR | CMD_IACK);
    repeat (3) @(negedge scl);                       // in the middle of the byte
    #3000;
    t13_reset_now("(a)");
    t13_regs_reset_values("(a)");
    u_slv.reset_model();
    t13_resync_ref();
    checks_resume();
    i2c_init(PRER_100K, 1'b0);
    for (int i = 0; i < 3; i++) tx_buf[i] = 8'hD0 + i;
    i2c_write(SLV_ADDR, 8'h60, 3, n, ok);
    u_sb.check(ok, "(a) full write after reset");
    i2c_read(SLV_ADDR, 8'h60, 3, ok);
    u_sb.check(ok, "(a) full read after reset");

    // (b) reset while the slave holds SDA low (reading a 0x00 byte)
    $display("  (b) reset while the slave drives SDA low");
    tx_buf[0] = 8'h00;
    i2c_write(SLV_ADDR, 8'h70, 1, n, ok);
    u_sb.expect_byte({SLV_ADDR, 1'b0}); reg_wr(A_DATA, {SLV_ADDR, 1'b0}); i2c_cmd(CMD_STA | CMD_WR, st);
    u_sb.expect_byte(8'h70);            reg_wr(A_DATA, 8'h70);            i2c_cmd(CMD_WR, st);
    u_sb.expect_byte({SLV_ADDR, 1'b1}); reg_wr(A_DATA, {SLV_ADDR, 1'b1}); i2c_cmd(CMD_STA | CMD_WR, st);
    checks_pause();
    reg_wr(A_CMD, CMD_RD | CMD_IACK);
    repeat (2) @(negedge scl);
    #3000;
    u_sb.check(slv_sda_oe === 1'b1, "(b) slave is driving SDA low at the reset");
    t13_reset_now("(b)");
    u_sb.check(sda === 1'b0, "(b) SDA still held low by the slave after reset");
    t13_regs_reset_values("(b)");                     // BUSY = 0: no false START
    // SDA stuck low: a START cannot be generated -> arbitration lost (A2)
    i2c_init(PRER_100K, 1'b0);
    reg_wr(A_DATA, {SLV_ADDR, 1'b0});
    reg_wr(A_CMD, CMD_STA | CMD_WR | CMD_IACK);
    do reg_rd(A_CMD, st); while (st[1]);
    u_sb.check(st[5] == 1'b1 && st[0] == 1'b1, $sformatf("(b) STA|WR with SDA stuck low ends with AL (STATUS=0x%02h)", st));
    u_sb.check(dut_scl_oe === 1'b0 && dut_sda_oe === 1'b0, "(b) DUT released the bus after A2");
    // system-level recovery of the slave, then a full transaction
    u_slv.reset_model();
    repeat (50) @(posedge PCLK);
    reg_rd(A_CMD, st);
    u_sb.check(st[6] == 1'b0, "(b) bus free once the slave releases SDA");
    reg_wr(A_CMD, CMD_IACK);
    t13_resync_ref();
    checks_resume();
    for (int i = 0; i < 2; i++) tx_buf[i] = 8'hE0 + i;
    i2c_write(SLV_ADDR, 8'h70, 2, n, ok);
    u_sb.check(ok, "(b) full write after recovery");
    i2c_read(SLV_ADDR, 8'h70, 2, ok);
    u_sb.check(ok, "(b) full read after recovery");
    check_idle("T13 end");
endtask
