// T04 write_multi: multi-byte writes (2, 8, 16, 32 bytes) at both speeds.
task automatic t04_write_multi();
    int n;
    bit ok;
    int len;
    logic [7:0] ptr;
    $display("---- T04 write_multi ----");
    for (int s = 0; s < 2; s++) begin
        i2c_init(s ? PRER_400K : PRER_100K, 1'b0);
        for (int k = 0; k < 4; k++) begin
            len = (k == 0) ? 2 : (k == 1) ? 8 : (k == 2) ? 16 : 32;
            ptr = rnd32() & 32'hFF;
            for (int i = 0; i < len; i++) tx_buf[i] = rnd32() & 32'hFF;
            i2c_write(SLV_ADDR, ptr, len, n, ok);
            u_sb.check(ok && n == len, $sformatf("write of %0d bytes ACKed", len));
            for (int i = 0; i < 256; i++)
                if (u_slv.mem[i] !== u_sb.ref_mem[i])
                    u_sb.error($sformatf("slave mem[0x%02h]=0x%02h, ref 0x%02h", i, u_slv.mem[i], u_sb.ref_mem[i]));
        end
    end
    check_idle("T04 end");
endtask
