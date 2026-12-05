// Review scratch TB: same al / bit_valid collision, but on the 'go' cycle of a
// newly ACCEPTED command. Core owns the bus after STA|WR (TB ACKs); the CPU
// writes CMD=WR as early as possible after TIP=0 (access cycle = first TIP=0
// cycle); a foreign STOP (TB releases its ACK while SCL is still high in the
// filtered domain) is swept so that A5 is detected in the go cycle.
`timescale 1ns/1ps
module tb_race_go;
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
    wire       owner = dut.u_core.bus_owner;

    int n_orphan = 0;
    always @(posedge PCLK) begin
        #1;
        if (PRESETn && bst != 4'd0 && yst == 3'd0 && !tip) begin
            if (n_orphan == 0)
                $display("    [%0t] ORPHAN: bit_ctrl state=%0d while byte_ctrl IDLE, TIP=0, owner=%0b, scl_oe=%0b sda_oe=%0b",
                         $time, bst, owner, dut.u_core.scl_oe, dut.u_core.sda_oe);
            n_orphan++;
        end
    end
    // pin activity by the core after it reported AL with TIP=0 and owner=0
    int n_drive = 0;
    logic scl_oe_q = 0;
    bit armed = 0;
    always @(posedge PCLK) begin
        #1;
        if (armed && !tip && !owner && dut.u_core.scl_oe && !scl_oe_q) begin
            n_drive++;
            $display("    [%0t] core pulls SCL low while TIP=0, owner=0 (AL=%0b)", $time, dut.u_core.u_regs.st_al);
        end
        scl_oe_q = dut.u_core.scl_oe;
    end

    task automatic init();
        PRESETn = 1'b0; ext_sda_oe = 1'b0; armed = 0;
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
        logic [7:0] st;
        for (int off = 0; off <= 9; off++) begin
            init();
            n_orphan = 0; n_drive = 0;
            bfm.apb_write(A_DATA, 8'hA0);
            bfm.apb_write(A_CMD, 8'h90);                          // STA|WR
            fork
                begin
                    // TB slave ACKs the 9th bit, then releases SDA (foreign STOP) at an offset
                    do begin @(posedge PCLK); #1; end while (!(yst == 3'd2 || yst == 3'd4));
                    do begin @(posedge PCLK); #1; end while (!(yst == 3'd4 && bst == 4'd12));
                    ext_sda_oe = 1'b1;
                    do begin @(posedge PCLK); #1; end while (bst != 4'd15);   // first HIGH2 cycle
                    repeat (off) @(posedge PCLK);
                    #2 ext_sda_oe = 1'b0;
                end
                begin
                    // fastest CPU: setup phase of CMD=WR in the cycle where byte_ctrl.done = 1,
                    // access phase = first cycle with TIP = 0
                    do begin @(posedge PCLK); #1; end while (!dut.u_core.byte_done && !dut.u_core.bit_al);
                    if (dut.u_core.byte_done) begin
                        bfm.PSEL = 1; bfm.PWRITE = 1; bfm.PADDR = A_CMD; bfm.PWDATA = 8'h10; bfm.PENABLE = 0;
                        @(posedge PCLK); #1 bfm.PENABLE = 1;
                        @(posedge PCLK); #1 bfm.PSEL = 0; bfm.PENABLE = 0; bfm.PWRITE = 0;
                        $display("    [%0t] CMD=WR write edge, go next cycle", $time - 1);
                    end else $display("    [%0t] first command ended by AL inside the bit (normal A5)", $time);
                    armed = 1;
                end
            join
            repeat (1200) @(posedge PCLK);
            bfm.apb_read(A_CMD, st);
            $display("off=%0d: STATUS=0x%02h owner=%0b orphan cycles=%0d spurious SCL pulls=%0d",
                     off, st, owner, n_orphan, n_drive);
            if (n_orphan) n_bad++;
            if (st[1]) wait_tip(st);
        end
        $display("offsets with orphan bit_ctrl activity: %0d", n_bad);
        $finish;
    end
    initial begin #20ms; $display("TIMEOUT"); $finish; end
endmodule
