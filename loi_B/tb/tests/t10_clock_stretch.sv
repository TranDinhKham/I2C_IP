// T10 clock_stretch: the slave holds SCL low (byte level: 50 us after every
// ACK bit; bit level: 3 us after every SCL fall) during writes and reads at
// both speeds. Data must be intact, the monitor must see stretched low phases,
// tHIGH after a stretch must still meet UM10204.
task automatic t10_clock_stretch();
    int n;
    bit ok;
    int str0;
    $display("---- T10 clock_stretch ----");
    for (int k = 0; k < 4; k++) begin
        i2c_init((k % 2) ? PRER_400K : PRER_100K, 1'b0);
        u_slv.stretch_mode = (k < 2) ? 1 : 2;
        u_slv.stretch_ns   = (k < 2) ? 50_000 : 10_000;   // must exceed the DUT low phase (6 us at Sm)
        str0 = u_slv.n_stretch;
        for (int i = 0; i < 4; i++) tx_buf[i] = rnd32() & 32'hFF;
        i2c_write(SLV_ADDR, 8'hA0 + 8 * k, 4, n, ok);
        u_sb.check(ok && n == 4, $sformatf("write with stretching (mode %0d) ACKed", u_slv.stretch_mode));
        u_sb.check(mon_txn_stretch == 1'b1, "monitor detected stretching in the write");
        i2c_read(SLV_ADDR, 8'hA0 + 8 * k, 4, ok);
        u_sb.check(ok, "read with stretching ACKed");
        for (int i = 0; i < 4; i++) u_sb.cmp8(rx_buf[i], tx_buf[i], $sformatf("read byte %0d with stretching", i));
        u_sb.check(mon_txn_stretch == 1'b1, "monitor detected stretching in the read");
        u_sb.check(u_slv.n_stretch > str0, "slave really stretched SCL");
    end
    u_slv.stretch_mode = 0;
    u_slv.stretch_ns   = 0;
    check_idle("T10 end");
endtask
