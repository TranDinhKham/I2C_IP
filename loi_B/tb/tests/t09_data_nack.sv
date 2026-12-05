// T09 data_nack: the slave NACKs the 3rd data byte of a 5-byte write; the
// software sees RxACK = 1, sends STO; only 2 bytes are stored. Then a NACK on
// the last byte of a WR|STO command.
task automatic t09_data_nack();
    int n;
    bit ok;
    $display("---- T09 data_nack ----");
    i2c_init(PRER_100K, 1'b0);
    for (int i = 0; i < 5; i++) tx_buf[i] = 8'h60 + i;
    u_slv.nack_after = 3;
    i2c_write(SLV_ADDR, 8'h80, 5, n, ok);
    u_sb.check(!ok && n == 2, $sformatf("2 bytes ACKed then NACK (n=%0d)", n));
    u_sb.check(last_st[6] == 1'b0, "bus released after the STO that follows the NACK");
    u_sb.cmp8(u_slv.mem[8'h80], 8'h60, "mem[0x80]");
    u_sb.cmp8(u_slv.mem[8'h81], 8'h61, "mem[0x81]");
    u_sb.cmp8(u_slv.mem[8'h82], u_sb.ref_mem[8'h82], "mem[0x82] not written");
    // NACK on the last byte (WR|STO in the same command)
    u_slv.nack_after = 2;
    i2c_write(SLV_ADDR, 8'h90, 2, n, ok);
    u_sb.check(!ok && n == 1, "NACK on the last byte");
    u_sb.check(last_st[7] == 1'b1 && last_st[6] == 1'b0, "RxACK = 1 and BUSY = 0 after WR|STO with NACK");
    u_slv.nack_after = 0;
    for (int i = 0; i < 256; i++)
        if (u_slv.mem[i] !== u_sb.ref_mem[i]) u_sb.error($sformatf("slave mem[0x%02h] differs from reference", i));
    check_idle("T09 end");
endtask
