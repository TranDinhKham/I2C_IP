// T11 speed_100k_400k: program PRER = 199 then 49 (EN = 0 while changing),
// run write, random read (Sr) and current read. The bus monitor checks every
// SCL period inside a byte against 5(PRER+1) + L + c cycles (+-1) and every
// UM10204 parameter of spec table 8.5; the measured min/max are printed by
// the monitor report at the end of the test.
task automatic t11_speed_100k_400k();
    int n;
    bit ok;
    logic [7:0] d;
    $display("---- T11 speed_100k_400k ----");
    u_mon.exact_period_en = 1'b1;
    for (int s = 0; s < 2; s++) begin
        i2c_init(s ? PRER_400K : PRER_100K, 1'b0);
        reg_rd(A_PRER_LO, d);
        u_sb.cmp8(d, s ? 8'd49 : 8'd199, "PRER_LO programmed");
        for (int i = 0; i < 8; i++) tx_buf[i] = rnd32() & 32'hFF;
        i2c_write(SLV_ADDR, 8'h10, 8, n, ok);
        u_sb.check(ok, "write at programmed speed");
        i2c_read(SLV_ADDR, 8'h10, 8, ok);
        u_sb.check(ok, "random read at programmed speed");
        for (int i = 0; i < 8; i++) u_sb.cmp8(rx_buf[i], tx_buf[i], "read back");
        i2c_read_cur(SLV_ADDR, 2, ok);
        u_sb.check(ok, "current-address read at programmed speed");
        $display("  PRER=%0d: DUT SCL period inside bytes = %0d .. %0d PCLK cycles (expected %0d)",
                 cur_prer, u_mon.per_cyc_min[s], u_mon.per_cyc_max[s], 5 * (cur_prer + 1) + u_mon.lc_cycles);
        u_sb.check(u_mon.per_cyc_min[s] >= 5 * (cur_prer + 1) + u_mon.lc_cycles - 1 &&
                   u_mon.per_cyc_max[s] <= 5 * (cur_prer + 1) + u_mon.lc_cycles + 1,
                   "SCL period = 5(PRER+1) + L + c cycles");
    end
    // maximum prescaler (functional only, not a UM10204 speed): one START with
    // u = 65536 cycles exercises every bit of the 18-bit timer (3P+2 = 196607)
    $display("  PRER = 0xFFFF: START only, then abort with EN = 0");
    i2c_init(16'hFFFF, 1'b0);
    checks_pause();
    reg_wr(A_DATA, {SLV_ADDR, 1'b0});
    reg_wr(A_CMD, CMD_STA | CMD_WR | CMD_IACK);
    wait (dut_scl_oe === 1'b1);                       // START completed (SCL pulled low)
    u_sb.check(($realtime - u_mon.t_last_cmd) >= 9.0 * 65536 * 10.0,
               "START with PRER = 0xFFFF takes at least 9u");
    reg_wr(A_CTRL, 8'h00);
    repeat (5) @(posedge PCLK);
    reg_rd(A_CMD, d);
    u_sb.check(d[1] == 1'b0 && d[6] == 1'b0, "abort after the slow START: TIP = 0, BUSY = 0");
    #20_000;
    u_slv.reset_model();
    checks_resume();
    i2c_init(PRER_100K, 1'b0);
    check_idle("T11 end");
endtask
