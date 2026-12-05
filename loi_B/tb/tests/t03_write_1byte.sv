// T03 write_1byte: S {0x50,W} ptr data P at 100 kHz (spec 13).
task automatic t03_write_1byte();
    int n;
    bit ok;
    $display("---- T03 write_1byte ----");
    i2c_init(PRER_100K, 1'b0);
    tx_buf[0] = 8'h5A;
    i2c_write(SLV_ADDR, 8'h10, 1, n, ok);
    u_sb.check(ok && n == 1, "write of 1 byte fully ACKed");
    u_sb.cmp8(u_slv.mem[8'h10], 8'h5A, "slave mem[0x10]");
    u_sb.check(u_mon.n_start == 1 && u_mon.n_stop == 1 && u_mon.n_bytes == 3, "bus: S + 3 bytes + P");
    check_idle("T03 end");
endtask
