// Scratch TB: foreign START (A6) landing in the 1-cycle IDLE gap between two
// bit commands of one WR command. Checks that after 'al' the bit FSM does not
// start another bit-level command (orphan), and checks P1/P2 on the pins.
// +OFFS=<n> : the foreign master pulls SDA low at the cycle where
//             bit_ctrl is in S_BIT_HIGH2 with tmr_q == n (bit 1 of the byte).
`timescale 1ns/1ps
module tb_orphan;
    localparam logic [4:0] A_PRER_LO = 5'h00, A_PRER_HI = 5'h04, A_CTRL = 5'h08,
                           A_DATA = 5'h0C, A_CMD = 5'h10;
    logic PCLK = 1'b0, PRESETn;
    always #5 PCLK = ~PCLK;
    logic PSEL, PENABLE, PWRITE, PREADY, PSLVERR, irq;
    logic [4:0] PADDR;
    logic [7:0] PWDATA, PRDATA;

    tri1 scl, sda;
    logic s_scl_oe, s_sda_oe;
    logic f_sda_oe = 1'b0;                         // foreign master
    logic m_scl_oe, m_sda_oe;
    assign scl = s_scl_oe ? 1'b0 : 1'bz;
    assign sda = s_sda_oe ? 1'b0 : 1'bz;
    assign sda = f_sda_oe ? 1'b0 : 1'bz;
    assign scl = m_scl_oe ? 1'b0 : 1'bz;
    assign sda = m_sda_oe ? 1'b0 : 1'bz;

    apb_bfm bfm (.PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE),
                 .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA),
                 .PREADY(PREADY), .PSLVERR(PSLVERR));
    i2c_master_top dut (.PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE),
        .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA), .PREADY(PREADY),
        .PSLVERR(PSLVERR), .irq(irq), .scl_i(scl), .sda_i(sda), .scl_oe(m_scl_oe), .sda_oe(m_sda_oe));
    i2c_slave_model #(.ADDR(7'h50)) slave (.scl_i(scl), .sda_i(sda), .scl_oe(s_scl_oe), .sda_oe(s_sda_oe));

    int offs = 8;
    int n_al = 0, n_orphan_cyc = 0, p1_viol = 0, p2_viol = 0, al_seen = 0;
    int bitcount = 0;
    logic prev_scl_oe = 0, prev_sda_oe = 0;
    logic armed = 0, fired = 0;

    // count bits of the second command (WR), fire in bit index 0 (MSB = 1)
    always @(posedge PCLK) begin
        if (armed && !fired && dut.u_bit_ctrl.state_q == 4'd15 && dut.u_bit_ctrl.tmr_q == 18'(offs)) begin
            fired <= 1'b1;
            f_sda_oe <= #2 1'b1;                     // foreign START: SDA low while SCL high
            $display("[%0t] foreign master pulls SDA low (HIGH2, tmr=%0d)", $time, offs);
        end
        if (dut.u_bit_ctrl.al) begin
            n_al++;
            if (!al_seen) $display("[%0t] al pulse (bit_ctrl state now %0d, byte_ctrl state %0d, bit_valid=%0b cmd=%0d)",
                                   $time, dut.u_bit_ctrl.state_q, dut.u_byte_ctrl.state_q,
                                   dut.u_byte_ctrl.bit_valid, dut.u_byte_ctrl.bit_cmd);
            al_seen = 1;
        end
        if (al_seen && dut.u_bit_ctrl.state_q != 4'd0 && dut.u_byte_ctrl.state_q == 3'd0) begin
            if (n_orphan_cyc == 0) $display("[%0t] ORPHAN: bit_ctrl left IDLE (state %0d) after al while byte_ctrl is IDLE",
                                            $time, dut.u_bit_ctrl.state_q);
            n_orphan_cyc++;
        end
        if (PRESETn && fired) begin
            if (m_scl_oe !== prev_scl_oe && m_sda_oe !== prev_sda_oe) begin
                p1_viol++;
                $display("[%0t] P1 VIOLATION: scl_oe %0b->%0b and sda_oe %0b->%0b on the same edge",
                         $time, prev_scl_oe, m_scl_oe, prev_sda_oe, m_sda_oe);
            end
            if (m_sda_oe !== prev_sda_oe && prev_scl_oe == 1'b0 && m_scl_oe == 1'b0 &&
                !(dut.u_bit_ctrl.state_q == 4'd5 || dut.u_bit_ctrl.state_q == 4'd10)) begin
                p2_viol++;
                $display("[%0t] P2 VIOLATION: sda_oe %0b->%0b while scl_oe = 0 (bit_ctrl state %0d)",
                         $time, prev_sda_oe, m_sda_oe, dut.u_bit_ctrl.state_q);
            end
        end
        prev_scl_oe = m_scl_oe;
        prev_sda_oe = m_sda_oe;
    end

    logic [7:0] st;
    initial begin
        if (!$value$plusargs("OFFS=%d", offs)) offs = 8;
        slave.t_hd_ns = 30;
        PRESETn = 1'b0;
        repeat (3) @(posedge PCLK); #2 PRESETn = 1'b1;
        repeat (20) @(posedge PCLK);
        bfm.apb_write(A_PRER_LO, 8'd9);
        bfm.apb_write(A_PRER_HI, 8'd0);
        bfm.apb_write(A_CTRL, 8'h80);
        bfm.apb_write(A_DATA, {7'h50, 1'b0});
        bfm.apb_write(A_CMD, 8'h90);                 // STA|WR
        do bfm.apb_read(A_CMD, st); while (st[1]);
        $display("[%0t] address done, STATUS=0x%02h owner=%0b", $time, st, dut.u_bit_ctrl.owner);
        bfm.apb_write(A_DATA, 8'hBF);                // 1,0,1,1,1,1,1,1
        armed = 1'b1;
        bfm.apb_write(A_CMD, 8'h10);                 // WR
        do bfm.apb_read(A_CMD, st); while (st[1]);
        $display("[%0t] WR ended, STATUS=0x%02h", $time, st);
        repeat (300) @(posedge PCLK);
        f_sda_oe = 1'b0;
        repeat (50) @(posedge PCLK);
        $display("RESULT OFFS=%0d al_pulses=%0d orphan_cycles=%0d P1_viol=%0d P2_viol=%0d",
                 offs, n_al, n_orphan_cyc, p1_viol, p2_viol);
        $finish;
    end
    initial begin #2ms; $display("timeout"); $finish; end
endmodule
