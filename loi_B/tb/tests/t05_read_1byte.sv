// T05 read_1byte: current-address read of one byte (S {a,R} D NACK P) and a
// one-byte random read with repeated START.
task automatic t05_read_1byte();
    int n;
    bit ok;
    int nack0;
    $display("---- T05 read_1byte ----");
    i2c_init(PRER_100K, 1'b0);
    tx_buf[0] = 8'hC3;
    i2c_write(SLV_ADDR, 8'h20, 1, n, ok);          // slave pointer -> 0x21
    nack0 = u_slv.n_master_nack;
    i2c_read_cur(SLV_ADDR, 1, ok);
    u_sb.check(ok, "current-address read ACKed");
    u_sb.cmp8(rx_buf[0], u_slv.mem[8'h21], "current-address read data");
    i2c_read(SLV_ADDR, 8'h20, 1, ok);
    u_sb.check(ok, "random read ACKed");
    u_sb.cmp8(rx_buf[0], 8'hC3, "random read data");
    u_sb.check(u_slv.n_master_nack == nack0 + 2, "master NACKed the single byte of both reads");
    check_idle("T05 end");
endtask
