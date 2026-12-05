// T07 repeated_start: random reads (one Sr) at both speeds and a transaction
// with two repeated STARTs: S {a,W} p1 Sr {a,W} p2 Sr {a,R} D D NACK P.
task automatic t07_repeated_start();
    bit ok;
    int sr0, stop0;
    logic [7:0] st;
    $display("---- T07 repeated_start ----");
    for (int s = 0; s < 2; s++) begin
        i2c_init(s ? PRER_400K : PRER_100K, 1'b0);
        sr0 = u_mon.n_sr;
        stop0 = u_mon.n_stop;
        i2c_read(SLV_ADDR, 8'h40, 3, ok);
        u_sb.check(ok && u_mon.n_sr - sr0 == 1 && u_mon.n_stop - stop0 == 1, "one Sr and one P per random read");
    end
    // two repeated STARTs in one transaction (pointer set twice)
    sr0 = u_mon.n_sr;
    stop0 = u_mon.n_stop;
    u_sb.expect_byte({SLV_ADDR, 1'b0}); reg_wr(A_DATA, {SLV_ADDR, 1'b0}); i2c_cmd(CMD_STA | CMD_WR, st);
    u_sb.expect_byte(8'h11);            reg_wr(A_DATA, 8'h11);            i2c_cmd(CMD_WR, st);
    u_sb.expect_byte({SLV_ADDR, 1'b0}); reg_wr(A_DATA, {SLV_ADDR, 1'b0}); i2c_cmd(CMD_STA | CMD_WR, st);
    u_sb.expect_byte(8'h42);            reg_wr(A_DATA, 8'h42);            i2c_cmd(CMD_WR, st);
    u_sb.check(u_mon.n_stop == stop0, "no STOP between repeated STARTs");
    u_sb.ref_ptr = 8'h42;
    u_sb.expect_byte({SLV_ADDR, 1'b1}); reg_wr(A_DATA, {SLV_ADDR, 1'b1}); i2c_cmd(CMD_STA | CMD_WR, st);
    read_bytes(2);
    u_sb.check(u_mon.n_sr - sr0 == 2 && u_mon.n_stop - stop0 == 1, "two Sr then one P");
    check_idle("T07 end");
endtask
