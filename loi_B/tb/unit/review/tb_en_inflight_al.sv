// Review scratch TB: CTRL.EN cleared one edge BEFORE the completion edge.
// Spec 7.4/7.6: completion is honoured only if the EN-clear write edge
// coincides with the completion edge (TIP->0, IF->1); otherwise the command
// is cancelled: TIP=0, IF not set, AL/RxACK/RXR unchanged.
// Sweep the CTRL=0x00 write edge across the end of an RD|ACK command
// (no slave -> reads 0xFF, RXR before = 0x00).
`timescale 1ns/1ps
module tb_en_inflight_al;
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

    wire [3:0] bst = dut.u_core.bit_state;
    wire [2:0] yst = dut.u_core.byte_state;
    wire       tip = dut.u_core.u_regs.st_tip;
    wire       st_if = dut.u_core.u_regs.st_if;

    task automatic init();
        PRESETn = 1'b0;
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
        logic [7:0] st, rxr, ctrl;
        logic tip_acc, tip_after, if_after;
        for (int off = 4; off <= 14; off++) begin
            init();
            bfm.apb_write(A_DATA, 8'hA0);
            bfm.apb_write(A_CMD, 8'h90);            // STA|WR (NACK) -> owner = 1
            wait_tip(st);
            bfm.apb_write(A_CMD, 8'h01);            // IACK
            bfm.apb_write(A_CMD, 8'h28);            // RD|ACK(=NACK), reads 0xFF
            // foreign device pulls SDA low during the master NACK bit -> A1 at the sample point
            do begin @(posedge PCLK); #1; end while (!(yst == 3'd4 && bst == 4'd12));
            ext_sda_oe = 1'b1;
            do begin @(posedge PCLK); #1; end while (!(yst == 3'd4 && bst == 4'd14));   // S_BIT_HIGH1
            repeat (off) @(posedge PCLK);
            // direct APB write CTRL = 0x00: setup, access, write edge
            #1 bfm.PSEL = 1; bfm.PWRITE = 1; bfm.PADDR = A_CTRL; bfm.PWDATA = 8'h00; bfm.PENABLE = 0;
            @(posedge PCLK); #1 bfm.PENABLE = 1;
            #3 tip_acc = tip;                       // TIP in the access cycle
            @(posedge PCLK);                        // write edge Ew
            #1 bfm.PSEL = 0; bfm.PENABLE = 0; bfm.PWRITE = 0;
            tip_after = tip; if_after = st_if;      // just after Ew
            repeat (10) @(posedge PCLK);
            ext_sda_oe = 1'b0;
            bfm.apb_read(A_CMD, st);
            bfm.apb_read(A_DATA, rxr);
            $display("off=%2d: TIP@access=%0b TIP/IF right after EN-clear edge=%0b/%0b -> final STATUS=0x%02h (IF=%0b) RXR=0x%02h%s",
                     off, tip_acc, tip_after, if_after, st, st[0], rxr,
                     (tip_acc && tip_after && st[0]) ? "   <-- EN cleared while TIP=1 and not on the AL edge, yet AL=1/IF=1" : "");
            if (tip_acc && tip_after && st[0]) n_bad++;
        end
        $display("violating offsets: %0d", n_bad);
        $finish;
    end
    initial begin #20ms; $display("TIMEOUT"); $finish; end
endmodule
