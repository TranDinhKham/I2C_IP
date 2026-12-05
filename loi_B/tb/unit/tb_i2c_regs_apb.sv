// ============================================================================
// Unit test : tb_i2c_regs_apb
// DUT       : i2c_regs_apb alone; the core-side inputs (done, al_evt, rxack,
//             rxd, busy, owner) are driven by the testbench.
// Checks    : reset values, APB protocol (PREADY=1, PSLVERR=0, PRDATA=0 when
//             not reading), RW registers, PRER write lock when EN=1,
//             PADDR[1:0] aliasing, unmapped addresses, full command
//             validation matrix (STA/STO/RD/WR x owner x busy), EN/TIP gating,
//             A4 at acceptance, TXR latch at acceptance, TIP/IF/AL/RxACK/RXR
//             update rules incl. same-cycle "set wins", IACK, irq.
// Ends with "TEST PASSED" or "TEST FAILED".
// ============================================================================
`timescale 1ns/1ps
module tb_i2c_regs_apb;
    localparam real TCLK = 10.0;
    localparam logic [4:0] A_PRER_LO = 5'h00, A_PRER_HI = 5'h04, A_CTRL = 5'h08,
                           A_DATA = 5'h0C, A_CMD = 5'h10;

    logic PCLK = 1'b0, PRESETn;
    always #(TCLK/2) PCLK = ~PCLK;

    logic PSEL, PENABLE, PWRITE, PREADY, PSLVERR, irq;
    logic [4:0] PADDR;
    logic [7:0] PWDATA, PRDATA;
    logic ctrl_en, go, c_sta, c_sto, c_rd, c_wr, c_ack;
    logic [15:0] prer;
    logic [7:0] c_txd;
    logic done = 0, al_evt = 0, rxack_in = 0, busy_in = 0, owner_in = 0;
    logic [7:0] rxd_in = 8'h00;

    apb_bfm bfm (.PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE),
                 .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA),
                 .PREADY(PREADY), .PSLVERR(PSLVERR));

    i2c_regs_apb #(.PRER_RST(16'd199)) dut (
        .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE), .PWRITE(PWRITE),
        .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA), .PREADY(PREADY), .PSLVERR(PSLVERR),
        .irq(irq), .ctrl_en(ctrl_en), .prer(prer), .go(go),
        .cmd_sta(c_sta), .cmd_sto(c_sto), .cmd_rd(c_rd), .cmd_wr(c_wr), .cmd_ack(c_ack),
        .cmd_txd(c_txd), .done(done), .al_evt(al_evt), .rxack_in(rxack_in), .rxd_in(rxd_in),
        .busy_in(busy_in), .owner_in(owner_in));

    int errors = 0, checks = 0;
    task automatic check(input bit cond, input string msg);
        checks++;
        if (!cond) begin errors++; $display("[%0t] ERROR: %s", $time, msg); end
    endtask
    task automatic rd_check(input logic [4:0] a, input logic [7:0] exp, input string what);
        logic [7:0] d;
        bfm.apb_read(a, d);
        check(d === exp, $sformatf("%s: read 0x%02h at 0x%02h, expected 0x%02h", what, d, a, exp));
    endtask

    // go / a4 observation: count go pulses
    int n_go = 0;
    always @(posedge PCLK) if (go) n_go++;

    // one-cycle pulse on a core-side input, aligned so that it is sampled
    // at the next rising edge
    task automatic pulse_done();
        @(posedge PCLK); #1 done = 1'b1; @(posedge PCLK); #1 done = 1'b0;
    endtask
    task automatic pulse_al();
        @(posedge PCLK); #1 al_evt = 1'b1; @(posedge PCLK); #1 al_evt = 1'b0;
    endtask

    // expected validity of a command (spec 7.2)
    function automatic bit exp_valid(input logic sta, sto, rd, wr, own);
        return ( wr & ~rd & (sta | own))
             | ( rd & ~wr & ~sta & own)
             | ( sto & ~sta & ~rd & ~wr & own);
    endfunction

    initial begin
        logic [7:0] d;
        int go0;
        $dumpfile("tb_i2c_regs_apb.vcd");
        $dumpvars(0, tb_i2c_regs_apb);

        PRESETn = 1'b0;
        #1;
        // ---------------- reset values (also readable during reset) ----------------
        check(irq === 1'b0 && PREADY === 1'b1 && PSLVERR === 1'b0, "irq=0, PREADY=1, PSLVERR=0 in reset");
        check(PRDATA === 8'h00, "PRDATA = 0 when PSEL = 0");
        repeat (3) @(posedge PCLK); #2 PRESETn = 1'b1;
        rd_check(A_PRER_LO, 8'hC7, "reset PRER_LO");
        rd_check(A_PRER_HI, 8'h00, "reset PRER_HI");
        rd_check(A_CTRL,    8'h00, "reset CTRL");
        rd_check(A_DATA,    8'h00, "reset RXR");
        rd_check(A_CMD,     8'h00, "reset STATUS");
        rd_check(5'h14, 8'h00, "unmapped 0x14");
        rd_check(5'h18, 8'h00, "unmapped 0x18");
        rd_check(5'h1C, 8'h00, "unmapped 0x1C");

        // ---------------- RW registers ----------------
        bfm.apb_write(A_PRER_LO, 8'h31);
        bfm.apb_write(A_PRER_HI, 8'hA5);
        rd_check(A_PRER_LO, 8'h31, "PRER_LO write");
        rd_check(A_PRER_HI, 8'hA5, "PRER_HI write");
        check(prer == 16'hA531, "prer output");
        bfm.apb_write(A_CTRL, 8'hFF);
        rd_check(A_CTRL, 8'hC0, "CTRL reserved bits read 0");
        // PRER locked while EN = 1
        bfm.apb_write(A_PRER_LO, 8'h11);
        bfm.apb_write(A_PRER_HI, 8'h22);
        rd_check(A_PRER_LO, 8'h31, "PRER_LO write ignored when EN=1");
        rd_check(A_PRER_HI, 8'hA5, "PRER_HI write ignored when EN=1");
        bfm.apb_write(A_CTRL, 8'h00);
        // PADDR[1:0] ignored (0x01 aliases 0x00)
        bfm.apb_write(5'h01, 8'h63);
        rd_check(5'h03, 8'h63, "PADDR[1:0] ignored");
        bfm.apb_write(A_PRER_HI, 8'h00);
        // unmapped write has no effect
        bfm.apb_write(5'h14, 8'hFF);
        rd_check(A_PRER_LO, 8'h63, "unmapped write: PRER_LO unchanged");
        rd_check(A_CTRL, 8'h00, "unmapped write: CTRL unchanged");
        rd_check(A_CMD, 8'h00, "unmapped write: STATUS unchanged");
        // TXR is write-only: 0x0C reads RXR
        bfm.apb_write(A_DATA, 8'h5A);
        rd_check(A_DATA, 8'h00, "0x0C reads RXR, not TXR");

        // ---------------- command validation matrix ----------------
        bfm.apb_write(A_CTRL, 8'h80);                // EN = 1
        for (int own = 0; own < 2; own++) begin
            for (int bsy = 0; bsy < 2; bsy++) begin
                for (int c = 1; c < 16; c++) begin
                    logic sta, sto, rd, wr;
                    bit   v, a4;
                    {sta, sto, rd, wr} = 4'(c);
                    owner_in = own[0]; busy_in = bsy[0];
                    v  = exp_valid(sta, sto, rd, wr, own[0]);
                    a4 = v & sta & ~own[0] & bsy[0];
                    go0 = n_go;
                    bfm.apb_write(A_CMD, {sta, sto, rd, wr, 4'b0000});
                    @(posedge PCLK); #1;
                    bfm.apb_read(A_CMD, d);
                    if (v && !a4) begin
                        check(n_go == go0 + 1, $sformatf("cmd %04b own=%0d busy=%0d must be accepted", c[3:0], own, bsy));
                        check(d[1] == 1'b1, $sformatf("cmd %04b: TIP = 1 after acceptance", c[3:0]));
                        check({c_sta, c_sto, c_rd, c_wr} == c[3:0], "latched command bits");
                        pulse_done();
                        @(posedge PCLK); #1;
                        bfm.apb_read(A_CMD, d);
                        check(d[1] == 1'b0 && d[0] == 1'b1, $sformatf("cmd %04b: TIP=0, IF=1 after done", c[3:0]));
                    end else if (a4) begin
                        check(n_go == go0, $sformatf("cmd %04b A4: no go", c[3:0]));
                        check(d[1] == 1'b0 && d[5] == 1'b1 && d[0] == 1'b1,
                              $sformatf("cmd %04b A4: TIP=0, AL=1, IF=1 (STATUS=0x%02h)", c[3:0], d));
                    end else begin
                        check(n_go == go0, $sformatf("cmd %04b own=%0d busy=%0d must be ignored", c[3:0], own, bsy));
                        check(d[1] == 1'b0, $sformatf("cmd %04b ignored: TIP stays 0", c[3:0]));
                    end
                    bfm.apb_write(A_CMD, 8'h01);         // IACK
                end
            end
        end
        owner_in = 1'b0; busy_in = 1'b0;
        rd_check(A_CMD, 8'h00, "after matrix: IF cleared by IACK, AL cleared by later accepts");

        // ---------------- EN = 0: command ignored ----------------
        bfm.apb_write(A_CTRL, 8'h00);
        go0 = n_go;
        bfm.apb_write(A_CMD, 8'h90);
        @(posedge PCLK); #1;
        check(n_go == go0, "command ignored while EN = 0");
        rd_check(A_CMD, 8'h00, "EN=0: command ignored, STATUS unchanged");

        // ---------------- accept clears AL, TXR latched at acceptance ----------------
        // an AL event while EN = 0 belongs to an aborted command: ignored
        pulse_al();
        rd_check(A_CMD, 8'h00, "al_evt ignored while EN = 0");
        bfm.apb_write(A_CTRL, 8'h80);
        pulse_al();                                  // AL event while idle, EN = 1
        bfm.apb_write(A_CMD, 8'h01);
        rd_check(A_CMD, 8'h20, "AL set by al_evt, kept after IACK");
        bfm.apb_write(A_DATA, 8'hA0);
        bfm.apb_write(A_CMD, 8'h90);                 // STA|WR
        check(c_txd == 8'hA0, "TXR latched at acceptance");
        rd_check(A_CMD, 8'h02, "accept clears AL, TIP = 1");
        bfm.apb_write(A_DATA, 8'h33);                // TXR write while TIP = 1
        check(c_txd == 8'hA0, "TXR write during TIP does not change the latched byte");
        // CMD while TIP = 1 is ignored
        go0 = n_go;
        bfm.apb_write(A_CMD, 8'h10);
        @(posedge PCLK); #1;
        check(n_go == go0, "CMD ignored while TIP = 1");
        // completion: RxACK committed for WR
        rxack_in = 1'b1;
        pulse_done();
        rxack_in = 1'b0;
        rd_check(A_CMD, 8'h81, "WR done: RxACK = 1, IF = 1, TIP = 0");
        bfm.apb_write(A_CMD, 8'h01);

        // ---------------- RD completion: RXR, RxACK unchanged ----------------
        owner_in = 1'b1;
        bfm.apb_write(A_CMD, 8'h28);                 // RD|ACK(NACK)
        check(c_rd && c_ack, "RD with ACK bit latched");
        rxd_in = 8'h96; rxack_in = 1'b0;
        pulse_done();
        rd_check(A_DATA, 8'h96, "RXR updated by RD");
        rd_check(A_CMD, 8'h81, "RD done: RxACK unchanged (still 1)");
        bfm.apb_write(A_CMD, 8'h01);

        // ---------------- AL during a command: RxACK/RXR unchanged ----------------
        bfm.apb_write(A_CMD, 8'h20);                 // RD
        rxd_in = 8'h11;
        pulse_al();
        rd_check(A_CMD, 8'hA1, "AL: AL=1, IF=1, TIP=0, RxACK unchanged");
        rd_check(A_DATA, 8'h96, "AL: RXR unchanged");

        // ---------------- interrupt ----------------
        check(irq == 1'b0, "irq = 0 while IEN = 0");
        bfm.apb_write(A_CTRL, 8'hC0);                // EN | IEN
        check(irq == 1'b1, "irq = IF & IEN");
        bfm.apb_write(A_CMD, 8'h01);
        check(irq == 1'b0, "IACK clears IF and irq");

        // ---------------- same-cycle: done vs IACK (set wins) ----------------
        bfm.apb_write(A_CMD, 8'h20);                 // RD (owner = 1)
        fork
            bfm.apb_write(A_CMD, 8'h01);             // IACK ...
            begin                                    // ... with done in the same cycle
                @(posedge PCLK); @(posedge PCLK); #1 done = 1'b1;
                @(posedge PCLK); #1 done = 1'b0;
            end
        join
        rd_check(A_CMD, 8'h81, "IF set wins over same-cycle IACK");
        bfm.apb_write(A_CMD, 8'h01);

        // ---------------- same-cycle: al vs accept (set wins) ----------------
        fork
            bfm.apb_write(A_CMD, 8'h10);             // WR accepted ...
            begin                                    // ... with al_evt on the same edge
                @(posedge PCLK); @(posedge PCLK); #1 al_evt = 1'b1;
                @(posedge PCLK); #1 al_evt = 1'b0;
            end
        join
        rd_check(A_CMD, 8'hA3, "AL set wins over same-cycle accept clear (new command running)");
        pulse_done();
        bfm.apb_write(A_CMD, 8'h01);

        // ---------------- EN = 0 clears TIP without IF ----------------
        bfm.apb_write(A_CMD, 8'h10);
        rd_check(A_CMD, 8'h02, "TIP = 1 (AL cleared by accept; RxACK=0 from the previous WR)");
        bfm.apb_write(A_CTRL, 8'h40);
        rd_check(A_CMD, 8'h00, "EN=0: TIP cleared, IF not set");
        check(ctrl_en == 1'b0, "ctrl_en output");

        // ---------------- async reset in operation ----------------
        bfm.apb_write(A_CTRL, 8'hC0);
        #3 PRESETn = 1'b0;
        #1 check(irq === 1'b0 && ctrl_en === 1'b0 && prer === 16'd199, "async reset restores reset values");
        repeat (2) @(posedge PCLK); #2 PRESETn = 1'b1;
        rd_check(A_CMD, 8'h00, "STATUS after reset");
        check(bfm.n_err == 0, "no APB protocol errors");

        repeat (5) @(posedge PCLK);
        $display("tb_i2c_regs_apb: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED");
        $finish;
    end

    initial begin
        #2ms;
        $display("ERROR: timeout");
        $display("TEST FAILED");
        $finish;
    end
endmodule
