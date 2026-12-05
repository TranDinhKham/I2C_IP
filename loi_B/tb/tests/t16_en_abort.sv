// T16 en_abort (spec 7.6): CTRL.EN is cleared while the DUT is in every state
// of i2c_bit_ctrl (RTL: waits for the exact state; netlist: time offsets),
// during a read byte, and while the DUT holds the bus between two commands.
// Expected after each abort: SDA released first, SCL at most one cycle later,
// TIP = 0, IF = 0 (not set by the abort), BUSY = 0; the bus works again after
// the slave is returned to idle.
//
// scenario 0: STA|WR from idle           (STA_* states)
// scenario 1: Sr while the slave stretches after an ACK  (STA_WAIT_SCL)
// scenario 2: STO after an address byte  (STO_* states)
// scenario 3: STO while the slave stretches (STO_WAIT_SCL)
// scenario 4: WR after an address byte   (BIT_* states, byte WRITE)
// scenario 5: WR with bit-level stretching (BIT_WAIT_SCL)
// scenario 6: RD after a read address    (BIT_* states, byte READ)
task automatic t16_abort_case(input int scen, input int target, input real gate_u);
    logic [7:0] st, c;
    logic       scl0, sda0;
    int         n;
    i2c_init(PRER_400K, 1'b0);
    // bring the DUT into the starting situation
    if (scen == 1 || scen == 3) begin
        u_slv.stretch_mode = 1; u_slv.stretch_ns = 40_000;
    end
    if (scen == 5) begin
        u_slv.stretch_mode = 2; u_slv.stretch_ns = 20_000;
    end
    if (scen != 0) begin
        u_sb.expect_byte({SLV_ADDR, (scen == 6) ? 1'b1 : 1'b0});
        reg_wr(A_DATA, {SLV_ADDR, (scen == 6) ? 1'b1 : 1'b0});
        i2c_cmd(CMD_STA | CMD_WR, st);
    end
    checks_pause();
    case (scen)
        0, 1:    begin reg_wr(A_DATA, {SLV_ADDR, 1'b0}); c = CMD_STA | CMD_WR; end
        2, 3:    c = CMD_STO;
        4, 5:    begin reg_wr(A_DATA, 8'h55); c = CMD_WR; end
        default: c = CMD_RD;
    endcase
    reg_wr(A_CMD, c | CMD_IACK);
`ifdef GATE_SIM
    #(gate_u * (PRER_400K + 1) * 10.0);
`else
    n = 0;
    while (dut.bit_state != 4'(target) && n < 200_000) begin @(posedge PCLK); n++; end
    if (dut.bit_state != 4'(target)) u_sb.error($sformatf("T16: state %0d never reached (scenario %0d)", target, scen));
    if (scen == 6) u_sb.check(dut.byte_state == 3'd3, "T16: abort happens during a READ byte");
`endif
    // abort
    reg_wr(A_CTRL, 8'h00);
    scl0 = dut_scl_oe; sda0 = dut_sda_oe;            // values just after the EN-clear edge
    @(posedge PCLK); #1;
    u_sb.check(dut_sda_oe === 1'b0, $sformatf("T16 s%0d/%0d: SDA released on the first edge", scen, target));
    if (scl0 && sda0) u_sb.check(dut_scl_oe === 1'b1, $sformatf("T16 s%0d/%0d: SCL released after SDA", scen, target));
    @(posedge PCLK); #1;
    u_sb.check(dut_scl_oe === 1'b0, $sformatf("T16 s%0d/%0d: SCL released by the second edge", scen, target));
    reg_rd(A_CMD, st);
    u_sb.check(st[1] == 1'b0 && st[0] == 1'b0 && st[6] == 1'b0,
               $sformatf("T16 s%0d/%0d: TIP=0, IF=0, BUSY=0 after abort (STATUS=0x%02h)", scen, target, st));
    // recovery
    u_slv.stretch_mode = 0; u_slv.stretch_ns = 0;
    #50_000;
    u_slv.reset_model();
    t13_resync_ref();
    checks_resume();
endtask

task automatic t16_en_abort();
    int n;
    bit ok;
    logic [7:0] st;
    $display("---- T16 en_abort ----");
    // START states from idle: STA_HOLD(1) STA_REL_SDA(2) STA_SETUP(4) STA_HOLD_STA(5)
    t16_abort_case(0, 1, 0.5);
    t16_abort_case(0, 2, 2.0);
    t16_abort_case(0, 4, 4.5);
    t16_abort_case(0, 5, 7.5);
    t16_abort_case(1, 3, 4.0);           // STA_WAIT_SCL (slave stretches)
    // STOP states: STO_HOLD(6) STO_LOW_SDA(7) STO_SETUP(9) STO_BUF(10)
    t16_abort_case(2, 6, 0.5);
    t16_abort_case(2, 7, 2.0);
    t16_abort_case(2, 9, 4.5);
    t16_abort_case(2, 10, 7.5);
    t16_abort_case(3, 8, 4.0);           // STO_WAIT_SCL (slave stretches)
    // bit states of a WR byte: BIT_HOLD(11) BIT_SETUP(12) BIT_HIGH1(14) BIT_HIGH2(15)
    t16_abort_case(4, 11, 0.5);
    t16_abort_case(4, 12, 2.0);
    t16_abort_case(4, 14, 3.5);
    t16_abort_case(4, 15, 4.6);
    t16_abort_case(5, 13, 4.0);          // BIT_WAIT_SCL (slave stretches)
    // read byte
    t16_abort_case(6, 12, 2.0);
    // abort while the DUT holds the bus between two commands (owner = 1, TIP = 0)
    $display("  abort while holding the bus");
    i2c_init(PRER_400K, 1'b0);
    u_sb.expect_byte({SLV_ADDR, 1'b0});
    reg_wr(A_DATA, {SLV_ADDR, 1'b0});
    i2c_cmd(CMD_STA | CMD_WR, st);
    u_sb.check(dut_scl_oe === 1'b1, "DUT holds SCL low between commands");
    checks_pause();
    reg_wr(A_CTRL, 8'h00);
    repeat (3) @(posedge PCLK); #1;
    u_sb.check(dut_scl_oe === 1'b0 && dut_sda_oe === 1'b0, "lines released after EN = 0 between commands");
    reg_rd(A_CMD, st);
    u_sb.check(st[6] == 1'b0 && st[1] == 1'b0, "BUSY = 0, TIP = 0 after abort between commands");
    #20_000;
    u_slv.reset_model();
    t13_resync_ref();
    checks_resume();
    // the bus works again
    i2c_init(PRER_100K, 1'b0);
    for (int i = 0; i < 2; i++) tx_buf[i] = 8'h1A + i;
    i2c_write(SLV_ADDR, 8'hC0, 2, n, ok);
    u_sb.check(ok, "write after the aborts");
    i2c_read(SLV_ADDR, 8'hC0, 2, ok);
    u_sb.check(ok, "read after the aborts");
    check_idle("T16 end");
endtask
