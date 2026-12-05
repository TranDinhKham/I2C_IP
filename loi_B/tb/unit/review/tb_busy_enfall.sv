// Scratch test (review, lens timing/arbitration).
// EN is cleared in the cycle in which the core's own START (S_STA_HOLD_STA)
// is detected. Spec 7.6: BUSY = 0 at the first edge after the EN-clear edge.
// Then software immediately re-enables and issues STA|WR|STO.
// Sweep the EN-clear offset around the own-START detection.
`timescale 1ns/1ps
module tb_busy_enfall;
    localparam real TCLK = 10.0;
    localparam logic [4:0] A_PRER_LO = 5'h00, A_CTRL = 5'h08, A_DATA = 5'h0C, A_CMD = 5'h10;
    logic PCLK = 1'b0, PRESETn;
    always #(TCLK/2) PCLK = ~PCLK;
    logic PSEL, PENABLE, PWRITE, PREADY, PSLVERR, irq;
    logic [4:0] PADDR;
    logic [7:0] PWDATA, PRDATA;
    logic m_scl_oe, m_sda_oe;
    wire  scl = ~m_scl_oe;
    wire  sda = ~m_sda_oe;
    apb_bfm bfm (.PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE),
                 .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA),
                 .PREADY(PREADY), .PSLVERR(PSLVERR));
    i2c_master_top dut (
        .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE), .PWRITE(PWRITE),
        .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA), .PREADY(PREADY), .PSLVERR(PSLVERR),
        .irq(irq), .scl_i(scl), .sda_i(sda), .scl_oe(m_scl_oe), .sda_oe(m_sda_oe));

    initial begin
        logic [7:0] st;
        int busy_w1;
        for (int t = 60; t <= 75; t++) begin
            PRESETn = 1'b0;
            repeat (3) @(posedge PCLK); #2 PRESETn = 1'b1;
            repeat (30) @(posedge PCLK);
            bfm.apb_write(A_PRER_LO, 8'd9);
            bfm.apb_write(A_CTRL, 8'h80);
            bfm.apb_write(A_DATA, 8'hA0);
            fork
                bfm.apb_write(A_CMD, 8'hD0);
                begin repeat (t + 2) @(posedge PCLK); #1; end
            join
            bfm.apb_write(A_CTRL, 8'h00);                 // EN 1 -> 0 (abort)
            #0 busy_w1 = -1;
            @(posedge PCLK); #1 busy_w1 = dut.u_bit_ctrl.busy;   // first edge after EN-clear edge
            bfm.apb_write(A_CTRL, 8'h80);                 // re-enable
            bfm.apb_write(A_CMD, 8'hD1);                  // STA|WR|STO|IACK (TXR still 0xA0)
            repeat (3) @(posedge PCLK);
            bfm.apb_read(A_CMD, st);
            $display("EN-clear offset %0d: BUSY at first edge after EN-clear = %0d | STATUS just after re-issued STA|WR|STO = %02h (AL=%0b TIP=%0b IF=%0b)",
                     t, busy_w1, st, st[5], st[1], st[0]);
            repeat (1500) @(posedge PCLK);
        end
        $finish;
    end
endmodule
