// T18 glitch_filter (spec 9): spikes <= 50 ns, not aligned to PCLK, on SCL and
// SDA (1) on an idle bus and (2) during transfers at 100 kHz. The DUT must not
// see a START/STOP (BUSY unchanged), must not lose arbitration, and the data
// must be intact. The slave model has a 50 ns spike filter like a Fm device.
// The bus monitor (no filter) is disabled during this test.
bit t18_run;
int t18_n;

task automatic t18_spike_gen();
    int w, k;
    t18_n = 0;
    while (t18_run) begin
        #(rnd_range(800, 4000) * 1.0 + 3.7);
        w = rnd_range(10, 50);
        k = rnd_range(0, 3);
        if (k == 0 && scl === 1'b0) begin                 // positive SCL spike in a low phase
            glitch_scl_hi = 1'b1; #(w); glitch_scl_hi = 1'b0; t18_n++;
        end else if (k == 1 && scl === 1'b1 && sda === 1'b1) begin   // negative SDA spike, SCL high
            aux_sda_oe = 1'b1; #(w); aux_sda_oe = 1'b0; t18_n++;
        end else if (k == 2 && scl === 1'b1 && sda === 1'b0) begin   // positive SDA spike, SCL high
            glitch_sda_hi = 1'b1; #(w); glitch_sda_hi = 1'b0; t18_n++;
        end else if (k == 3 && scl === 1'b1) begin        // negative SCL spike in a high phase
            aux_scl_oe = 1'b1; #(w); aux_scl_oe = 1'b0; t18_n++;
        end
    end
endtask

task automatic t18_glitch_filter();
    logic [7:0] st;
    int n, s0;
    bit ok;
    $display("---- T18 glitch_filter ----");
    i2c_init(PRER_100K, 1'b0);
    u_mon.enable = 1'b0;
    u_sb.bus_check_en = 1'b0;
    // (1) idle bus
    s0 = u_slv.n_start;
    for (int w = 10; w <= 50; w += 10) begin
        @(posedge PCLK); #3.3;
        aux_sda_oe = 1'b1; #(w); aux_sda_oe = 1'b0;      // would be a START
        repeat (40) @(posedge PCLK);
        reg_rd(A_CMD, st);
        u_sb.check(st[6] == 1'b0, $sformatf("idle SDA spike of %0d ns: no START seen (BUSY = 0)", w));
        @(posedge PCLK); #6.1;
        aux_scl_oe = 1'b1; #(w); aux_scl_oe = 1'b0;
        repeat (40) @(posedge PCLK);
        reg_rd(A_CMD, st);
        u_sb.check(st[6] == 1'b0, $sformatf("idle SCL spike of %0d ns: no effect (BUSY = 0)", w));
    end
    u_sb.check(u_slv.n_start == s0, "slave did not see a START either");
    // (2) spikes during transfers
    for (int i = 0; i < 8; i++) tx_buf[i] = rnd32() & 32'hFF;
    t18_run = 1'b1;
    fork
        t18_spike_gen();
        begin
            i2c_write(SLV_ADDR, 8'h50, 8, n, ok);
            u_sb.check(ok && n == 8, "write with spikes on the bus");
            i2c_read(SLV_ADDR, 8'h50, 8, ok);
            u_sb.check(ok, "read with spikes on the bus");
            for (int i = 0; i < 8; i++) u_sb.cmp8(rx_buf[i], tx_buf[i], $sformatf("read byte %0d with spikes", i));
            t18_run = 1'b0;
        end
    join
    $display("  %0d spikes injected during the transfers", t18_n);
    u_sb.check(t18_n > 20, "enough spikes injected");
    u_mon.resync();
    u_mon.enable = 1'b1;
    u_sb.bus_check_en = 1'b1;
    check_idle("T18 end");
endtask
