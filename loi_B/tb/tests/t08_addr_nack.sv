// T08 addr_nack: absent slave (write and read address) and a present slave
// that NACKs its address: RxACK = 1 after STA|WR, STO frees the bus.
task automatic t08_addr_nack();
    logic [7:0] st, ab;
    int n;
    bit ok;
    $display("---- T08 addr_nack ----");
    i2c_init(PRER_100K, 1'b0);
    for (int k = 0; k < 3; k++) begin
        if (k == 0)      ab = {7'h23, 1'b0};
        else if (k == 1) ab = {7'h23, 1'b1};
        else begin
            ab = {SLV_ADDR, 1'b0};
            u_slv.nack_addr = 1'b1;
        end
        u_sb.expect_byte(ab);
        reg_wr(A_DATA, ab);
        i2c_cmd(CMD_STA | CMD_WR, st);
        u_sb.check(st[7] == 1'b1, $sformatf("RxACK = 1 for address byte 0x%02h (STATUS=0x%02h)", ab, st));
        u_sb.check(st[6] == 1'b1, "BUSY = 1 while the master holds the bus");
        i2c_cmd(CMD_STO, st);
        u_sb.check(st[6] == 1'b0, "BUSY = 0 after STO");
    end
    u_slv.nack_addr = 1'b0;
    // the slave answers normally again
    tx_buf[0] = 8'h77;
    i2c_write(SLV_ADDR, 8'h30, 1, n, ok);
    u_sb.check(ok, "write after NACK cases works");
    check_idle("T08 end");
endtask
