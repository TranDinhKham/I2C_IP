// T19 bus_busy_external (spec 10): another master uses the bus.
//  (1) EN = 0: full write by the other master; BUSY follows START/STOP, the
//      DUT never drives the bus
//  (2) EN = 1, DUT idle: same
//  (3) DUT transaction after the other master's STOP
//  (4) EN 1->0 while the other master holds the bus clears BUSY (spec 7.6)
bit t19_watch;
int t19_busy_seen;

task automatic t19_watch_dut();
    logic [7:0] st;
    t19_busy_seen = 0;
    while (t19_watch) begin
        if (dut_scl_oe !== 1'b0 || dut_sda_oe !== 1'b0) u_sb.error("T19: DUT drove the bus during the other master's transfer");
        reg_rd(A_CMD, st);
        if (st[6]) t19_busy_seen++;
        #2000;
    end
endtask

task automatic t19_aux_write(input logic [7:0] ptr, input logic [7:0] d);
    logic ack;
    u_sb.expect_byte({SLV_ADDR, 1'b0});
    u_sb.expect_byte(ptr);
    u_sb.expect_byte(d);
    aux_start();
    aux_byte({SLV_ADDR, 1'b0}, ack); u_sb.check(ack == 1'b0, "slave ACKs the other master's address");
    aux_byte(ptr, ack);
    aux_byte(d, ack);                u_sb.check(ack == 1'b0, "slave ACKs the other master's data");
    aux_stop();
    u_sb.ref_mem[ptr] = d;
    u_sb.ref_ptr = ptr + 1;
endtask

task automatic t19_bus_busy_external();
    logic [7:0] st;
    int n;
    bit ok;
    $display("---- T19 bus_busy_external ----");
    i2c_init(PRER_100K, 1'b0);
    for (int k = 0; k < 2; k++) begin
        reg_wr(A_CTRL, (k == 0) ? 8'h00 : 8'h80);
        t19_watch = 1'b1;
        fork
            t19_watch_dut();
            begin
                t19_aux_write(8'h33 + k, 8'hA7 + k);
                t19_watch = 1'b0;
            end
        join
        u_sb.check(t19_busy_seen > 5, $sformatf("BUSY = 1 during the other master's transfer (EN=%0d)", k));
        reg_rd(A_CMD, st);
        u_sb.check(st[6] == 1'b0, $sformatf("BUSY = 0 after the other master's STOP (EN=%0d)", k));
        u_sb.cmp8(u_slv.mem[8'h33 + k], 8'hA7 + k, "slave written by the other master");
    end
    // (3) the DUT uses the bus afterwards
    tx_buf[0] = 8'h4D;
    i2c_write(SLV_ADDR, 8'h35, 1, n, ok);
    u_sb.check(ok, "DUT write after the other master's transaction");
    i2c_read(SLV_ADDR, 8'h33, 3, ok);
    u_sb.check(ok, "DUT read back of both masters' data");
    // (4) EN 1->0 clears BUSY while the other master holds the bus
    checks_pause();
    aux_start();
    reg_rd(A_CMD, st);
    u_sb.check(st[6] == 1'b1, "BUSY = 1 after a foreign START");
    reg_wr(A_CTRL, 8'h00);
    reg_rd(A_CMD, st);
    u_sb.check(st[6] == 1'b0, "BUSY cleared when EN goes 1 -> 0");
    aux_stop();
    reg_rd(A_CMD, st);
    u_sb.check(st[6] == 1'b0, "BUSY stays 0 after the foreign STOP");
    u_slv.reset_model();
    checks_resume();
    reg_wr(A_CTRL, 8'h80);
    check_idle("T19 end");
endtask
