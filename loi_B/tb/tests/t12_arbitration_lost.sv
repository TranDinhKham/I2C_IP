// T12 arbitration_lost (spec 11), with an auxiliary master on the bus:
//  (a) A1: the other master pulls SDA low during bit 7 (= 1) of address 0xA0
//  (b) A4: the other master owns the bus (START), DUT issues STA|WR
//  (c) A1 on the master NACK bit of a read
//  (d) A6: a foreign START while the DUT is preparing its own START
// Expected: AL = 1, IF = 1, TIP = 0, both DUT lines released, no further DUT
// activity; BUSY = 0 after the other master's STOP; a retry succeeds and the
// accepted retry clears AL.
task automatic t12_check_lost(input string what);
    logic [7:0] st;
    int rise0;
    do reg_rd(A_CMD, st); while (st[1]);
    u_sb.check(st[5] == 1'b1 && st[0] == 1'b1 && st[1] == 1'b0,
               $sformatf("%s: AL=1, IF=1, TIP=0 (STATUS=0x%02h)", what, st));
    u_sb.check(st[6] == 1'b1, $sformatf("%s: BUSY=1 while the other master owns the bus", what));
    u_sb.check(dut_scl_oe === 1'b0 && dut_sda_oe === 1'b0, {what, ": DUT released both lines"});
    // the DUT must stay silent
    rise0 = u_mon.n_scl_rise;
    repeat (2000) begin
        @(posedge PCLK);
        if (dut_scl_oe !== 1'b0 || dut_sda_oe !== 1'b0) begin
            u_sb.error({what, ": DUT drove the bus after losing arbitration"});
            break;
        end
    end
endtask

task automatic t12_recover(input string what);
    logic [7:0] st;
    int n;
    bit ok;
    aux_release_with_stop();
    repeat (50) @(posedge PCLK);
    reg_rd(A_CMD, st);
    u_sb.check(st[6] == 1'b0 && st[5] == 1'b1, $sformatf("%s: BUSY=0 after the other master's STOP, AL still 1 (0x%02h)", what, st));
    u_slv.reset_model();
    tb_pkg::set_al_cause(tb_pkg::AL_NONE);
    expect_al = 1'b0;
    reg_wr(A_CMD, CMD_IACK);
    checks_resume();
    tx_buf[0] = 8'h3C;
    i2c_write(SLV_ADDR, 8'h05, 1, n, ok);
    u_sb.check(ok, {what, ": retry after AL succeeds"});
    u_sb.check(last_st[5] == 1'b0, {what, ": AL cleared by the accepted retry"});
endtask

task automatic t12_arbitration_lost();
    logic [7:0] st;
    realtime t0;
    bit ok;
    $display("---- T12 arbitration_lost ----");
    i2c_init(PRER_100K, 1'b0);

    // (a) A1 on address bit 7
    $display("  (a) A1 on a data/address bit");
    checks_pause();
    expect_al = 1'b1;
    tb_pkg::set_al_cause(tb_pkg::AL_A1_DATA);
    reg_wr(A_DATA, 8'hA0);
    reg_wr(A_CMD, CMD_STA | CMD_WR | CMD_IACK);
    wait (dut_sda_oe === 1'b1 && scl === 1'b1);          // DUT START
    @(negedge scl);                                       // end of START
    #500 aux_sda_oe = 1'b1;                               // other master drives 0 on bit 7
    t12_check_lost("A1 address bit");
    reg_rd(A_CMD, st);
    u_sb.cmp8(st, 8'h61, "STATUS after A1 (RxACK=0, BUSY, AL, IF)");
    t12_recover("A1 address bit");

    // (b) A4: START requested while the bus is busy
    $display("  (b) A4: bus owned by another master");
    checks_pause();
    expect_al = 1'b1;
    tb_pkg::set_al_cause(tb_pkg::AL_A4);
    aux_start();
    reg_rd(A_CMD, st);
    u_sb.check(st[6] == 1'b1, "BUSY = 1 after the other master's START");
    reg_wr(A_DATA, 8'hA0);
    reg_wr(A_CMD, CMD_STA | CMD_WR | CMD_IACK);
    reg_rd(A_CMD, st);
    u_sb.cmp8(st, 8'h61, "A4: AL=1, IF=1, TIP never 1 (read right after the CMD write)");
    t12_check_lost("A4");
    t12_recover("A4");

    // (c) A1 on the master NACK bit of a read
    $display("  (c) A1 on the master NACK bit");
    i2c_read(SLV_ADDR, 8'h05, 1, ok);                     // normal read first (pointer = 0x06)
    u_sb.expect_byte({SLV_ADDR, 1'b1});
    reg_wr(A_DATA, {SLV_ADDR, 1'b1});
    i2c_cmd(CMD_STA | CMD_WR, st);                        // current-address read address
    checks_pause();
    expect_al = 1'b1;
    tb_pkg::set_al_cause(tb_pkg::AL_A1_NACK);
    reg_wr(A_CMD, CMD_RD | CMD_ACK | CMD_IACK);           // RD, master sends NACK
    repeat (8) @(negedge scl);                            // 8 data bits done
    #1000 aux_sda_oe = 1'b1;                              // someone else ACKs (0)
    t12_check_lost("A1 NACK bit");
    t12_recover("A1 NACK bit");

    // (d) A6: foreign START during the DUT's START preparation (tSU;STA window)
    $display("  (d) A6: foreign START during START preparation");
    checks_pause();
    expect_al = 1'b1;
    tb_pkg::set_al_cause(tb_pkg::AL_A6);
    reg_wr(A_DATA, 8'hA0);
    reg_wr(A_CMD, CMD_STA | CMD_WR | CMD_IACK);
    t0 = $realtime;
    #(4 * (PRER_100K + 1) * 10.0 + 1000.0) aux_sda_oe = 1'b1;   // ~1u into STA_SETUP
    #(2500) aux_scl_oe = 1'b1;                            // other master continues its frame
    t12_check_lost("A6");
    u_sb.check(u_mon.n_start >= 1, "foreign START seen");
    t12_recover("A6");
    check_idle("T12 end");
endtask
