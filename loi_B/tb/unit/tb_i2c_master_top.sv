// ============================================================================
// Unit test : tb_i2c_master_top (smoke test of the integrated core)
// DUT       : i2c_master_pad_wrapper (i2c_master_top + tri-state pads) on a
//             bus with pullup() and the behavioural EEPROM slave model.
// Checks    : register reset values over APB, programming sequence from spec
//             section 13: write 3 bytes, read them back with repeated START,
//             address NACK, irq/IACK, BUSY after STOP. Fast prescaler
//             (PRER = 9) to keep the run short.
// Ends with "TEST PASSED" or "TEST FAILED".
// ============================================================================
`timescale 1ns/1ps
module tb_i2c_master_top;
    localparam real TCLK = 10.0;
    localparam logic [4:0] A_PRER_LO = 5'h00, A_PRER_HI = 5'h04, A_CTRL = 5'h08,
                           A_DATA = 5'h0C, A_CMD = 5'h10;
    localparam logic [7:0] CMD_STA = 8'h80, CMD_STO = 8'h40, CMD_RD = 8'h20,
                           CMD_WR = 8'h10, CMD_ACK = 8'h08, CMD_IACK = 8'h01;

    logic PCLK = 1'b0, PRESETn;
    always #(TCLK/2) PCLK = ~PCLK;

    logic PSEL, PENABLE, PWRITE, PREADY, PSLVERR, irq;
    logic [4:0] PADDR;
    logic [7:0] PWDATA, PRDATA;

    // open-drain bus with pull-ups
    tri1 scl, sda;
    logic s_scl_oe, s_sda_oe;
    assign scl = s_scl_oe ? 1'b0 : 1'bz;
    assign sda = s_sda_oe ? 1'b0 : 1'bz;

    apb_bfm bfm (.PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE),
                 .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA),
                 .PREADY(PREADY), .PSLVERR(PSLVERR));

    i2c_master_pad_wrapper dut (
        .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE), .PWRITE(PWRITE),
        .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA), .PREADY(PREADY), .PSLVERR(PSLVERR),
        .irq(irq), .scl(scl), .sda(sda));

    i2c_slave_model #(.ADDR(7'h50)) slave (
        .scl_i(scl), .sda_i(sda), .scl_oe(s_scl_oe), .sda_oe(s_sda_oe));

    int errors = 0, checks = 0;
    task automatic check(input bit cond, input string msg);
        checks++;
        if (!cond) begin errors++; $display("[%0t] ERROR: %s", $time, msg); end
    endtask

    // wait until TIP = 0, return STATUS
    task automatic wait_tip(output logic [7:0] st);
        do bfm.apb_read(A_CMD, st); while (st[1]);
    endtask

    task automatic cmd(input logic [7:0] c, output logic [7:0] st);
        bfm.apb_write(A_CMD, c);
        wait_tip(st);
    endtask

    initial begin
        logic [7:0] st, d;
        logic [7:0] wdata [3];
        wdata = '{8'h11, 8'hC4, 8'h7E};
        $dumpfile("tb_i2c_master_top.vcd");
        $dumpvars(0, tb_i2c_master_top);

        slave.t_hd_ns = 30;                              // u = 100 ns in this test
        PRESETn = 1'b0;
        repeat (3) @(posedge PCLK); #2 PRESETn = 1'b1;
        repeat (20) @(posedge PCLK);

        // reset values
        bfm.apb_read(A_PRER_LO, d); check(d == 8'hC7, "PRER_LO reset = 0xC7");
        bfm.apb_read(A_PRER_HI, d); check(d == 8'h00, "PRER_HI reset = 0x00");
        bfm.apb_read(A_CMD, d);     check(d == 8'h00, "STATUS reset = 0x00");
        check(scl === 1'b1 && sda === 1'b1, "bus idle after reset");

        // init: PRER = 9, EN | IEN
        bfm.apb_write(A_PRER_LO, 8'd9);
        bfm.apb_write(A_PRER_HI, 8'd0);
        bfm.apb_write(A_CTRL, 8'hC0);

        // ---- write 3 bytes at pointer 0x10 ----
        bfm.apb_write(A_DATA, {7'h50, 1'b0});
        cmd(CMD_STA | CMD_WR, st);
        check(st[7] == 1'b0 && st[6] == 1'b1, "address ACKed, BUSY = 1");
        check(irq == 1'b1, "irq after command (IEN = 1)");
        bfm.apb_write(A_CMD, CMD_IACK);
        check(irq == 1'b0, "IACK clears irq");
        bfm.apb_write(A_DATA, 8'h10);
        cmd(CMD_WR | CMD_IACK, st);
        check(st[7] == 1'b0, "pointer ACKed");
        for (int i = 0; i < 3; i++) begin
            bfm.apb_write(A_DATA, wdata[i]);
            cmd((i == 2 ? (CMD_WR | CMD_STO) : CMD_WR) | CMD_IACK, st);
            check(st[7] == 1'b0, $sformatf("data byte %0d ACKed", i));
        end
        check(st[6] == 1'b0, "BUSY = 0 after STOP");
        for (int i = 0; i < 3; i++)
            check(slave.mem[8'h10 + i] == wdata[i], $sformatf("slave mem[0x%02h] = 0x%02h", 8'h10 + i, slave.mem[8'h10 + i]));

        // ---- read them back with repeated START ----
        bfm.apb_write(A_DATA, {7'h50, 1'b0});
        cmd(CMD_STA | CMD_WR | CMD_IACK, st);
        bfm.apb_write(A_DATA, 8'h10);
        cmd(CMD_WR | CMD_IACK, st);
        bfm.apb_write(A_DATA, {7'h50, 1'b1});
        cmd(CMD_STA | CMD_WR | CMD_IACK, st);
        check(st[7] == 1'b0, "read address ACKed after repeated START");
        for (int i = 0; i < 3; i++) begin
            cmd((i == 2 ? (CMD_RD | CMD_ACK | CMD_STO) : CMD_RD) | CMD_IACK, st);
            bfm.apb_read(A_DATA, d);
            check(d == wdata[i], $sformatf("read byte %0d = 0x%02h, expected 0x%02h", i, d, wdata[i]));
        end
        check(st[6] == 1'b0 && st[5] == 1'b0, "BUSY = 0, AL = 0 at the end");
        check(slave.n_master_nack == 1, "master NACKed the last byte");

        // ---- address NACK ----
        bfm.apb_write(A_DATA, {7'h23, 1'b0});
        cmd(CMD_STA | CMD_WR | CMD_IACK, st);
        check(st[7] == 1'b1, "absent slave: RxACK = 1");
        cmd(CMD_STO | CMD_IACK, st);
        check(st[6] == 1'b0, "STOP after NACK frees the bus");

        check(bfm.n_err == 0, "no APB errors");
        check(slave.n_start == 4 && slave.n_stop == 3, $sformatf("bus saw %0d START/Sr and %0d STOP", slave.n_start, slave.n_stop));
        repeat (10) @(posedge PCLK);
        $display("tb_i2c_master_top: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED");
        $finish;
    end

    initial begin
        #20ms;
        $display("ERROR: timeout");
        $display("TEST FAILED");
        $finish;
    end
endmodule
