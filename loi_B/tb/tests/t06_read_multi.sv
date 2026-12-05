// T06 read_multi: 16-byte random read, ACK for 15 bytes and NACK for the last,
// at both speeds.
task automatic t06_read_multi();
    int n;
    bit ok;
    int rd0, nack0;
    $display("---- T06 read_multi ----");
    for (int s = 0; s < 2; s++) begin
        i2c_init(s ? PRER_400K : PRER_100K, 1'b0);
        for (int i = 0; i < 16; i++) tx_buf[i] = rnd32() & 32'hFF;
        i2c_write(SLV_ADDR, 8'h40, 16, n, ok);
        rd0 = u_slv.n_rd_bytes;
        nack0 = u_slv.n_master_nack;
        i2c_read(SLV_ADDR, 8'h40, 16, ok);
        u_sb.check(ok, "16-byte read ACKed");
        for (int i = 0; i < 16; i++) u_sb.cmp8(rx_buf[i], tx_buf[i], $sformatf("read byte %0d", i));
        u_sb.check(u_slv.n_rd_bytes - rd0 == 16, "slave sent 16 bytes");
        u_sb.check(u_slv.n_master_nack - nack0 == 1, "exactly one master NACK (last byte)");
    end
    check_idle("T06 end");
endtask
