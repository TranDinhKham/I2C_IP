// Review scratch TB: A5 (foreign STOP) detected in the exact cycle where
// bit_ctrl presents cmd_done of the 9th bit of a WR|STO command.
// bit_ctrl registers 'al' while byte_ctrl registers bit_valid(BC_STOP) on the
// same edge -> byte_ctrl aborts on bit_al, bit_ctrl (IDLE, owner=0) accepts
// the BC_STOP anyway -> orphan bit-level sequence while TIP=0.
// Then a second command STA|WR is issued as soon as TIP=0.
`timescale 1ns/1ps
module tb_race_orphan;
    localparam real TCLK = 10.0;
    localparam logic [4:0] A_PRER_LO = 5'h00, A_PRER_HI = 5'h04, A_CTRL = 5'h08,
                           A_DATA = 5'h0C, A_CMD = 5'h10;
    logic PCLK = 1'b0, PRESETn = 1'b0;
    always #(TCLK/2) PCLK = ~PCLK;

    logic PSEL, PENABLE, PWRITE, PREADY, PSLVERR, irq;
    logic [4:0] PADDR;
    logic [7:0] PWDATA, PRDATA;

    tri1 scl, sda;
    logic ext_sda_oe = 1'b0;
    assign sda = ext_sda_oe ? 1'b0 : 1'bz;

    apb_bfm bfm (.PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE),
                 .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA),
                 .PREADY(PREADY), .PSLVERR(PSLVERR));
    i2c_master_pad_wrapper dut (
        .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE), .PWRITE(PWRITE),
        .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA), .PREADY(PREADY), .PSLVERR(PSLVERR),
        .irq(irq), .scl(scl), .sda(sda));

    // probes
    wire [3:0] bst   = dut.u_core.bit_state;
    wire [2:0] yst   = dut.u_core.byte_state;
    wire       tip   = dut.u_core.u_regs.st_tip;
    wire       owner = dut.u_core.bus_owner;
    wire       busy  = dut.u_core.bus_busy;
    wire       m_scl_oe = dut.u_core.scl_oe;
    wire       m_sda_oe = dut.u_core.sda_oe;

    // bus monitor
    int n_sta = 0, n_sto = 0;
    bit mon_on = 0;
    always @(negedge sda) if (scl === 1'b1 && mon_on) begin n_sta++; $display("    [%0t] BUS START", $time); end
    always @(posedge sda) if (scl === 1'b1 && mon_on) begin n_sto++; $display("    [%0t] BUS STOP", $time);  end

    // orphan detector: bit_ctrl busy while byte_ctrl idle and TIP = 0
    int n_orphan = 0;
    int n_p2 = 0;
    logic sda_oe_q = 0, scl_oe_q = 0;
    logic [3:0] bst_q = 0;
    always @(posedge PCLK) if (PRESETn) begin
        if (bst != 4'd0 && yst == 3'd0 && !tip) begin
            if (n_orphan == 0) $display("    [%0t] ORPHAN: bit_ctrl state=%0d, byte_ctrl IDLE, TIP=0, owner=%0b", $time, bst, owner);
            n_orphan++;
        end
    end
    // P2 at pins: sda_oe 0->1 while scl_oe = 0 is only allowed at START step 4
    always @(posedge PCLK) begin
        #0.5;
        if (PRESETn && mon_on && (m_sda_oe && !sda_oe_q) && !scl_oe_q && bst_q != 4'd4) begin
            n_p2++;
            $display("    [%0t] P2 VIOLATION: sda_oe 0->1 while scl_oe=0 (bit_ctrl prev state %0d, owner=%0b, TIP=%0b)",
                     $time, bst_q, owner, tip);
        end
        sda_oe_q = m_sda_oe; scl_oe_q = m_scl_oe; bst_q = bst;
    end

    int visited_sta = 0;   // S_STA_HOLD_STA visits
    logic [3:0] bst_v = 0;
    always @(posedge PCLK) begin #1; if (bst == 4'd5 && bst_v != 4'd5) visited_sta++; bst_v = bst; end

    // cycle trace around the race (enabled per offset)
    bit trace = 0;
    always @(posedge PCLK) if (trace) begin
        #1;
        $display("      t=%0t bit_st=%2d byte_st=%0d bit_done=%0b bit_al=%0b bit_valid=%0b bit_cmd=%0d owner=%0b busy=%0b TIP=%0b AL=%0b IF=%0b scl_oe=%0b sda_oe=%0b sto_det=%0b",
                 $time, bst, yst, dut.u_core.bit_done, dut.u_core.bit_al, dut.u_core.bit_valid,
                 dut.u_core.bit_cmd, owner, busy, tip, dut.u_core.u_regs.st_al, dut.u_core.u_regs.st_if,
                 m_scl_oe, m_sda_oe, dut.u_core.u_bit_ctrl.sto_det);
    end

    task automatic init();
        PRESETn = 1'b0; ext_sda_oe = 1'b0; mon_on = 0;
        repeat (3) @(posedge PCLK); #2 PRESETn = 1'b1;
        repeat (20) @(posedge PCLK);
        bfm.apb_write(A_PRER_LO, 8'd9);
        bfm.apb_write(A_PRER_HI, 8'd0);
        bfm.apb_write(A_CTRL, 8'h80);
    endtask

    task automatic wait_tip(output logic [7:0] st);
        do bfm.apb_read(A_CMD, st); while (st[1]);
    endtask

    int n_bad = 0;

    initial begin
        logic [7:0] st, st1, st2, st3;
        int vs0;
        for (int off = 0; off <= 12; off++) begin
            init();
            // STA|WR address (no slave -> NACK) : owner = 1 afterwards
            bfm.apb_write(A_DATA, 8'hA0);
            bfm.apb_write(A_CMD, 8'h90);
            wait_tip(st);
            bfm.apb_write(A_CMD, 8'h01);          // IACK
            n_orphan = 0; n_p2 = 0; n_sta = 0; n_sto = 0; mon_on = 1;
            bfm.apb_write(A_DATA, 8'h55);
            fork
                begin
                    bfm.apb_write(A_CMD, 8'h50);  // WR|STO
                    bfm.apb_write(A_DATA, 8'hA0); // preload TXR for the next command
                end
                begin
                    // TB "slave": ACK the 9th bit, then release SDA while SCL is high
                    do begin @(posedge PCLK); #1; end while (!(yst == 3'd4 && bst == 4'd12));
                    ext_sda_oe = 1'b1;                       // ACK (SCL low)
                    do begin @(posedge PCLK); #1; end while (bst != 4'd15);   // S_BIT_HIGH2
                    repeat (off) @(posedge PCLK);
                    #2 ext_sda_oe = 1'b0;                    // foreign STOP
                    if (off == 1) begin
                        repeat (6) @(posedge PCLK);
                        trace = 1;
                        repeat (8) @(posedge PCLK);
                        trace = 0;
                    end
                end
            join
            // wait for TIP = 0 (internal probe), then issue the next command at once
            do begin @(posedge PCLK); #1; end while (tip);
            vs0 = visited_sta;
            bfm.apb_write(A_CMD, 8'h91);                     // STA|WR|IACK
            wait_tip(st2);
            // try a WR that needs owner = 1
            bfm.apb_write(A_CMD, 8'h11);
            @(posedge PCLK); #1;
            bfm.apb_read(A_CMD, st3);
            $display("off=%2d: after WR|STO+2nd STA|WR: STATUS=0x%02h owner=%0b, START state visited by 2nd cmd=%0d, orphan cycles=%0d, P2 viol=%0d, bus S=%0d P=%0d, WR(owner) accepted=%0b",
                     off, st2, owner, visited_sta - vs0, n_orphan, n_p2, n_sta, n_sto, st3[1]);
            if (n_orphan > 0 || n_p2 > 0) n_bad++;
            if (st3[1]) wait_tip(st3);
            mon_on = 0;
        end
        $display("offsets with orphan/P2 violation: %0d", n_bad);
        $finish;
    end

    initial begin #20ms; $display("TIMEOUT"); $finish; end
endmodule
