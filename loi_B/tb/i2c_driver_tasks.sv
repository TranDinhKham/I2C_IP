// ============================================================================
// File        : i2c_driver_tasks.sv   (included inside module tb_top)
// Description : High-level driver tasks for the I2C master IP, written after
//               the programming sequences of spec section 13.
//   do_reset(n)                     - assert PRESETn for n cycles
//   reg_wr / reg_rd                 - APB register access
//   i2c_init(prer, ien)             - EN=0, program PRER, EN=1 (+IEN)
//   i2c_cmd(cmd, st)                - write CMD (with IACK), wait for TIP=0
//   i2c_write(a, reg, len, nack, ok)- EEPROM write of tx_buf[0..len-1]
//   i2c_read(a, reg, len, ok)       - EEPROM random read (repeated START)
//   i2c_read_cur(a, len, ok)        - current-address read
//   aux_*                           - bit-banged "other master" on the bus
//   finish_test()                   - collect all checker results, verdict
// Every task updates the scoreboard reference model and pushes the bytes that
// must appear on the bus; STATUS is checked after every command.
// ============================================================================

    // register offsets and command bits (spec section 6)
    localparam logic [4:0] A_PRER_LO = 5'h00, A_PRER_HI = 5'h04, A_CTRL = 5'h08,
                           A_DATA    = 5'h0C, A_CMD     = 5'h10;
    localparam logic [7:0] CMD_STA = 8'h80, CMD_STO = 8'h40, CMD_RD = 8'h20,
                           CMD_WR  = 8'h10, CMD_ACK = 8'h08, CMD_IACK = 8'h01;
    localparam logic [7:0] ST_RXACK = 8'h80, ST_BUSY = 8'h40, ST_AL = 8'h20,
                           ST_TIP   = 8'h02, ST_IF   = 8'h01;
    localparam int PRER_100K = 199, PRER_400K = 49;
    localparam logic [6:0] SLV_ADDR = 7'h50;

    int         cur_prer = PRER_100K;
    bit         use_irq  = 1'b0;          // wait for irq instead of polling TIP
    bit         expect_al = 1'b0;         // the next command may end with AL
    logic [7:0] tx_buf [0:255];
    logic [7:0] rx_buf [0:255];
    logic [7:0] last_st;

    // ---------------- basic ----------------
    task automatic do_reset(input int ncyc);
        PRESETn = 1'b0;
        repeat (ncyc) @(posedge PCLK);
        #2 PRESETn = 1'b1;
        repeat (5) @(posedge PCLK);
    endtask

    task automatic reg_wr(input logic [4:0] a, input logic [7:0] d);
        u_bfm.apb_write(a, d);
        if (a[4:2] == A_CMD[4:2]) u_mon.t_last_cmd = $realtime;   // command boundary for the monitor
    endtask

    task automatic reg_rd(input logic [4:0] a, output logic [7:0] d);
        u_bfm.apb_read(a, d);
    endtask

    task automatic set_speed_info(input int prer);
        cur_prer       = prer;
        u_mon.u_cycles = prer + 1;
        u_mon.mode     = (5 * (prer + 1) * 10 < 10000) ? 1 : 0;   // nominal period < 10 us -> Fm limits
        u_chk.u_cycles = prer + 1;
    endtask

    task automatic i2c_init(input int prer, input bit ien);
        reg_wr(A_CTRL, 8'h00);
        reg_wr(A_PRER_LO, prer[7:0]);
        reg_wr(A_PRER_HI, prer[15:8]);
        reg_wr(A_CTRL, {1'b1, ien, 6'b0});
        set_speed_info(prer);
    endtask

    // wait for the end of the current command; returns STATUS
    task automatic i2c_wait(output logic [7:0] st);
        int n;
        n = 0;
        if (use_irq) begin
            while (irq !== 1'b1 && n < 4_000_000) begin @(posedge PCLK); n++; end
            if (irq !== 1'b1) u_sb.error("timeout waiting for irq");
            reg_rd(A_CMD, st);
        end else begin
            do begin
                reg_rd(A_CMD, st);
                n++;
            end while (st[1] && n < 1_000_000);
            if (st[1]) u_sb.error("timeout waiting for TIP = 0");
        end
        last_st = st;
    endtask

    // write CMD (always with IACK so IF reflects only this command) and wait
    task automatic i2c_cmd(input logic [7:0] c, output logic [7:0] st);
        reg_wr(A_CMD, c | CMD_IACK);
        u_mon.t_last_cmd = $realtime;
        i2c_wait(st);
        u_sb.check(st[0] == 1'b1, $sformatf("IF must be 1 after command 0x%02h (STATUS=0x%02h)", c, st));
        if (!expect_al) u_sb.check(st[5] == 1'b0, $sformatf("unexpected AL after command 0x%02h (STATUS=0x%02h)", c, st));
        if (c & CMD_STO) begin
            if (!expect_al) u_sb.check(st[6] == 1'b0, $sformatf("BUSY must be 0 after a STO command (STATUS=0x%02h)", st));
        end else if (!expect_al) begin
            u_sb.check(st[6] == 1'b1, $sformatf("BUSY must stay 1 while the bus is held (STATUS=0x%02h)", st));
        end
    endtask

    // ---------------- EEPROM write ----------------
    // n_ok: data bytes ACKed; ok = 1 when every byte (addr, ptr, data) was ACKed
    task automatic i2c_write(input logic [6:0] a, input logic [7:0] ptr, input int len,
                             output int n_ok, output bit ok);
        logic [7:0] st;
        n_ok = 0;
        ok   = 1'b0;
        u_sb.expect_byte({a, 1'b0});
        reg_wr(A_DATA, {a, 1'b0});
        i2c_cmd(CMD_STA | CMD_WR, st);
        if (st[7]) begin                                   // address NACK
            i2c_cmd(CMD_STO, st);
            return;
        end
        u_sb.expect_byte(ptr);
        reg_wr(A_DATA, ptr);
        i2c_cmd((len == 0) ? (CMD_WR | CMD_STO) : CMD_WR, st);
        if (st[7]) begin
            if (len != 0) i2c_cmd(CMD_STO, st);
            return;
        end
        u_sb.ref_ptr = ptr;
        for (int i = 0; i < len; i++) begin
            u_sb.expect_byte(tx_buf[i]);
            reg_wr(A_DATA, tx_buf[i]);
            i2c_cmd((i == len - 1) ? (CMD_WR | CMD_STO) : CMD_WR, st);
            if (st[7]) begin                               // data NACK: byte not stored
                if (i != len - 1) i2c_cmd(CMD_STO, st);
                return;
            end
            u_sb.ref_mem[u_sb.ref_ptr] = tx_buf[i];
            u_sb.ref_ptr++;
            n_ok++;
        end
        ok = 1'b1;
    endtask

    // ---------------- reads ----------------
    task automatic read_bytes(input int len);
        logic [7:0] st, d;
        for (int i = 0; i < len; i++) begin
            u_sb.expect_byte(u_sb.ref_mem[u_sb.ref_ptr]);
            i2c_cmd((i == len - 1) ? (CMD_RD | CMD_ACK | CMD_STO) : CMD_RD, st);
            reg_rd(A_DATA, d);
            rx_buf[i] = d;
            u_sb.cmp8(d, u_sb.ref_mem[u_sb.ref_ptr], $sformatf("read byte %0d (mem[0x%02h])", i, u_sb.ref_ptr));
            u_sb.ref_ptr++;
        end
    endtask

    // random read: S {a,W} ptr Sr {a,R} data... NACK P
    task automatic i2c_read(input logic [6:0] a, input logic [7:0] ptr, input int len, output bit ok);
        logic [7:0] st;
        ok = 1'b0;
        u_sb.expect_byte({a, 1'b0});
        reg_wr(A_DATA, {a, 1'b0});
        i2c_cmd(CMD_STA | CMD_WR, st);
        if (st[7]) begin i2c_cmd(CMD_STO, st); return; end
        u_sb.expect_byte(ptr);
        reg_wr(A_DATA, ptr);
        i2c_cmd(CMD_WR, st);
        if (st[7]) begin i2c_cmd(CMD_STO, st); return; end
        u_sb.ref_ptr = ptr;
        u_sb.expect_byte({a, 1'b1});
        reg_wr(A_DATA, {a, 1'b1});
        i2c_cmd(CMD_STA | CMD_WR, st);                     // repeated START
        if (st[7]) begin i2c_cmd(CMD_STO, st); return; end
        read_bytes(len);
        ok = 1'b1;
    endtask

    // current-address read: S {a,R} data... NACK P
    task automatic i2c_read_cur(input logic [6:0] a, input int len, output bit ok);
        logic [7:0] st;
        ok = 1'b0;
        u_sb.expect_byte({a, 1'b1});
        reg_wr(A_DATA, {a, 1'b1});
        i2c_cmd(CMD_STA | CMD_WR, st);
        if (st[7]) begin i2c_cmd(CMD_STO, st); return; end
        read_bytes(len);
        ok = 1'b1;
    endtask

    // check that the DUT is idle and the bus is free (via APB and pins)
    task automatic check_idle(input string where);
        logic [7:0] st;
        reg_rd(A_CMD, st);
        u_sb.check(st[1] == 1'b0 && st[6] == 1'b0, $sformatf("%s: TIP=0 and BUSY=0 expected (STATUS=0x%02h)", where, st));
        u_sb.check(dut_scl_oe === 1'b0 && dut_sda_oe === 1'b0, {where, ": DUT must release SCL/SDA"});
    endtask

    // ---------------- auxiliary "other master" (bit-banged, Sm timing) ----------------
    localparam real AUX_Q = 2500.0;     // quarter of a 10 us bit

    task automatic aux_start();          // bus must be idle
        aux_sda_oe = 1'b1; #(2 * AUX_Q);
        aux_scl_oe = 1'b1; #(AUX_Q);
    endtask
    task automatic aux_bit(input logic b, output logic rb);   // SCL low on entry and exit
        aux_sda_oe = ~b;   #(AUX_Q);
        aux_scl_oe = 1'b0; wait (scl === 1'b1); #(AUX_Q);
        rb = sda;          #(AUX_Q);
        aux_scl_oe = 1'b1; #(AUX_Q);
    endtask
    task automatic aux_byte(input logic [7:0] b, output logic ack);
        logic rb;
        for (int i = 7; i >= 0; i--) aux_bit(b[i], rb);
        aux_bit(1'b1, ack);
    endtask
    task automatic aux_stop();           // SCL low on entry
        aux_sda_oe = 1'b1; #(AUX_Q);
        aux_scl_oe = 1'b0; wait (scl === 1'b1); #(2 * AUX_Q);
        aux_sda_oe = 1'b0; #(2 * AUX_Q);
    endtask
    // other master gives up the bus with a STOP from any state (SDA held or not)
    task automatic aux_release_with_stop();
        aux_scl_oe = 1'b0;
        wait (scl === 1'b1);
        #(AUX_Q);
        if (sda === 1'b1) begin aux_sda_oe = 1'b1; #(AUX_Q); end
        aux_sda_oe = 1'b0;
        #(2 * AUX_Q);
    endtask

    // ---------------- abnormal-window helpers ----------------
    // Around intentionally broken frames (AL, abort, reset) the bus monitor
    // framing check, the tLOW port check and the bus-byte compare are paused.
    task automatic checks_pause();
        u_mon.proto_en    = 1'b0;
        u_mon.timing_en   = 1'b0;
        u_chk.exempt      = 1'b1;
        u_sb.bus_check_en = 1'b0;
        u_sb.exp_q.delete();
    endtask
    task automatic checks_resume();
        u_mon.resync();
        u_mon.proto_en    = 1'b1;
        u_mon.timing_en   = 1'b1;
        u_chk.exempt      = 1'b0;
        u_sb.bus_check_en = 1'b1;
    endtask

    // ---------------- end of test ----------------
    task automatic finish_test();
        int other;
        string desc;
        repeat (50) @(posedge PCLK);
        u_mon.report();
        other = u_mon.n_timing_err + u_mon.n_proto_err + u_bfm.n_err + tb_pkg::ast_fail;
        desc  = $sformatf("monitor timing errors=%0d, monitor protocol errors=%0d, APB errors=%0d, assertion failures=%0d, AS11 low phases checked=%0d",
                          u_mon.n_timing_err, u_mon.n_proto_err, u_bfm.n_err, tb_pkg::ast_fail, u_chk.n_low_checked);
`ifdef COVERAGE
  `ifndef GATE_SIM
        $display(" coverage: cg_bit_fsm=%0.1f%% cg_byte_fsm=%0.1f%% cg_cmd=%0.1f%%",
                 u_cov.cg_bit_fsm_i.get_coverage(), u_cov.cg_byte_fsm_i.get_coverage(), u_cov.cg_cmd_i.get_coverage());
  `endif
        $display(" coverage: cg_byte=%0.1f%% cg_master_ack=%0.1f%% cg_txn=%0.1f%% cg_al=%0.1f%%",
                 u_cov.cg_byte_i.get_coverage(), u_cov.cg_master_ack_i.get_coverage(),
                 u_cov.cg_txn_i.get_coverage(), u_cov.cg_al_i.get_coverage());
`endif
        u_sb.final_report(test_name, other, desc);
        $finish;
    endtask
