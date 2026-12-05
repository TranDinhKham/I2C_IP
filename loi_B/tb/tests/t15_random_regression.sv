// T15 random_regression: N random transactions (+N=, default 200) with the
// deterministic TB generator seeded by +SEED: slave present or absent,
// write / random read (Sr) / current-address read, length 1..40, speed
// 100k / 400k, optional clock stretching (byte or bit level) and optional
// data NACK. Every transfer is checked against the reference model (bus bytes,
// read data, slave memory).
task automatic t15_random_regression();
    int ntx, n, len, op, sel, spd;
    bit ok;
    logic [7:0] ptr;
    logic [6:0] a;
    int cnt_wr = 0, cnt_rd = 0, cnt_cur = 0, cnt_abs = 0, cnt_str = 0, cnt_nack = 0;
    $display("---- T15 random_regression ----");
    if (!$value$plusargs("N=%d", ntx)) ntx = 200;
    $display("  N = %0d transactions, SEED = %0d, RNG state = %08h", ntx, seed, rng_state);
    i2c_init(PRER_100K, 1'b0);
    for (int t = 0; t < ntx; t++) begin
        // speed change from time to time (EN = 0 while programming)
        // random values go through a variable first: Verilator 5.055 (--timing)
        // re-evaluates a task argument expression at every use inside the task
        if (t % 10 == 0) begin
            spd = rnd_range(0, 1);
            i2c_init((spd == 1) ? PRER_400K : PRER_100K, 1'b0);
        end
        // clock stretching
        if (rnd_range(0, 3) == 0) begin
            u_slv.stretch_mode = rnd_range(1, 2);
            // (no function calls inside ?: - some simulators evaluate both arms)
            if (u_slv.stretch_mode == 1) u_slv.stretch_ns = rnd_range(1000, 20000);
            else                         u_slv.stretch_ns = rnd_range(1000, 8000);
            cnt_str++;
        end else begin
            u_slv.stretch_mode = 0;
            u_slv.stretch_ns   = 0;
        end
        // length: 1 / 2 / 3..15 / 16..40
        sel = rnd_range(0, 9);
        if (sel == 0)      len = 1;
        else if (sel == 1) len = 2;
        else if (sel <= 6) len = rnd_range(3, 15);
        else               len = rnd_range(16, 40);
        ptr = rnd32() & 32'hFF;
        op  = rnd_range(0, 19);
        if (op < 9) begin                                   // write
            for (int i = 0; i < len; i++) tx_buf[i] = rnd32() & 32'hFF;
            if (rnd_range(0, 9) == 0) begin
                u_slv.nack_after = rnd_range(1, len);
                cnt_nack++;
            end
            i2c_write(SLV_ADDR, ptr, len, n, ok);
            if (u_slv.nack_after > 0) u_sb.check(n == u_slv.nack_after - 1, "random write stopped at the NACKed byte");
            else                      u_sb.check(ok && n == len, "random write fully ACKed");
            u_slv.nack_after = 0;
            cnt_wr++;
        end else if (op < 16) begin                         // random read with Sr
            i2c_read(SLV_ADDR, ptr, len, ok);
            u_sb.check(ok, "random read ACKed");
            cnt_rd++;
        end else if (op < 18) begin                         // current-address read
            u_sb.check(u_sb.ref_ptr == u_slv.ptr, "reference address pointer = slave pointer");
            i2c_read_cur(SLV_ADDR, len, ok);
            u_sb.check(ok, "current-address read ACKed");
            cnt_cur++;
        end else begin                                      // absent slave
            a = 7'h08 + 7'(rnd_range(0, 63));
            if (a == SLV_ADDR) a = 7'h21;
            tx_buf[0] = 8'hFF;
            i2c_write(a, ptr, 1, n, ok);
            u_sb.check(!ok && n == 0, "absent slave NACKs its address");
            cnt_abs++;
        end
        if (t % 10 == 9 || t == ntx - 1)
            for (int i = 0; i < 256; i++)
                if (u_slv.mem[i] !== u_sb.ref_mem[i])
                    u_sb.error($sformatf("txn %0d: slave mem[0x%02h]=0x%02h, ref 0x%02h", t, i, u_slv.mem[i], u_sb.ref_mem[i]));
    end
    u_slv.stretch_mode = 0;
    u_slv.stretch_ns   = 0;
    $display("  RNG state at the end = %08h (identical on every simulator for the same seed)", rng_state);
    $display("  mix: write=%0d (with NACK=%0d) random-read=%0d current-read=%0d absent=%0d stretched=%0d",
             cnt_wr, cnt_nack, cnt_rd, cnt_cur, cnt_abs, cnt_str);
    check_idle("T15 end");
endtask
