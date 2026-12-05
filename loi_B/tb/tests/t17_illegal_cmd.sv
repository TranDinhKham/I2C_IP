// T17 illegal_cmd (spec 7.1, 7.2): every invalid STA/STO/RD/WR combination
// with owner = 0 and owner = 1, a CMD while TIP = 1, a CMD while EN = 0, and
// IACK together with an invalid command. An ignored command must cause no bus
// activity, TIP must stay 0 and IF must not be set (IACK still clears IF).
function automatic bit t17_valid(input logic [3:0] c, input bit own);
    logic sta, sto, rd, wr;
    {sta, sto, rd, wr} = c;
    return (wr & ~rd & (sta | own)) | (rd & ~wr & ~sta & own) | (sto & ~sta & ~rd & ~wr & own);
endfunction

task automatic t17_try(input logic [7:0] c, input string what);
    logic [7:0] st0, st;
    int rise0, s0, p0;
    logic scl0, sda0;
    reg_rd(A_CMD, st0);
    rise0 = u_mon.n_scl_rise; s0 = u_mon.n_start; p0 = u_mon.n_stop;
    scl0 = dut_scl_oe; sda0 = dut_sda_oe;
    reg_wr(A_CMD, c);
    repeat (300) @(posedge PCLK);
    reg_rd(A_CMD, st);
    u_sb.check(st[1] == 1'b0, $sformatf("%s: CMD 0x%02h ignored, TIP stays 0", what, c));
    u_sb.check(st[0] == ((c & CMD_IACK) ? 1'b0 : st0[0]), $sformatf("%s: CMD 0x%02h does not set IF", what, c));
    u_sb.check(st[5] == st0[5], $sformatf("%s: CMD 0x%02h leaves AL unchanged", what, c));
    u_sb.check(u_mon.n_scl_rise == rise0 && u_mon.n_start == s0 && u_mon.n_stop == p0 &&
               dut_scl_oe === scl0 && dut_sda_oe === sda0,
               $sformatf("%s: CMD 0x%02h causes no bus activity", what, c));
endtask

task automatic t17_illegal_cmd();
    logic [7:0] st;
    int rise0, p0;
    int n;
    bit ok;
    $display("---- T17 illegal_cmd ----");
    i2c_init(PRER_400K, 1'b0);
    // owner = 0
    for (int c = 1; c < 16; c++)
        if (!t17_valid(4'(c), 1'b0)) t17_try({4'(c), 4'b0000}, "owner=0");
    // owner = 1 (after an ACKed address byte)
    u_sb.expect_byte({SLV_ADDR, 1'b0});
    reg_wr(A_DATA, {SLV_ADDR, 1'b0});
    i2c_cmd(CMD_STA | CMD_WR, st);
    for (int c = 1; c < 16; c++)
        if (!t17_valid(4'(c), 1'b1)) t17_try({4'(c), 4'b0000}, "owner=1");
    // CMD while TIP = 1: only the first command is executed
    rise0 = u_mon.n_scl_rise; p0 = u_mon.n_stop;
    u_sb.expect_byte(8'h12);
    reg_wr(A_DATA, 8'h12);
    reg_wr(A_CMD, CMD_WR | CMD_IACK);
    reg_wr(A_CMD, CMD_STO);
    reg_wr(A_CMD, CMD_STA | CMD_WR);
    i2c_wait(st);
    u_sb.check(u_mon.n_scl_rise - rise0 == 9 && u_mon.n_stop == p0, "commands written while TIP = 1 are ignored");
    i2c_cmd(CMD_STO, st);
    // CMD while EN = 0
    reg_wr(A_CTRL, 8'h00);
    t17_try(CMD_STA | CMD_WR, "EN=0");
    reg_wr(A_CTRL, 8'h80);
    // IACK together with an invalid command
    u_sb.expect_byte({SLV_ADDR, 1'b0});
    reg_wr(A_DATA, {SLV_ADDR, 1'b0});
    reg_wr(A_CMD, CMD_STA | CMD_WR | CMD_STO);       // valid: leaves IF = 1
    i2c_wait(st);
    u_sb.check(st[0] == 1'b1, "IF = 1 before the invalid command");
    t17_try(CMD_STA | CMD_STO | CMD_IACK, "IACK+invalid");
    // the core still works
    tx_buf[0] = 8'h99;
    i2c_write(SLV_ADDR, 8'h44, 1, n, ok);
    u_sb.check(ok, "write after the illegal commands");
    check_idle("T17 end");
endtask
