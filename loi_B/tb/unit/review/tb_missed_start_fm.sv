// Scratch test (review, lens timing/arbitration).
// Two identical cores (A, B) on one open-drain bus, PRER = 9, no slave.
// B issues STA|WR 0xA0 first; A issues STA|WR 0xA0 k cycles later.
// For every k we record whether A detects B's START (A4 at acceptance,
// A4 in bit_ctrl, or A6 during START preparation) and what A does next.
`timescale 1ns/1ps
module tb_missed_start_fm;
    localparam real TCLK = 10.0;
    localparam logic [4:0] A_PRER_LO = 5'h00, A_PRER_HI = 5'h04, A_CTRL = 5'h08,
                           A_DATA = 5'h0C, A_CMD = 5'h10;

    logic PCLK = 1'b0, PRESETn;
    always #(TCLK/2) PCLK = ~PCLK;

    // APB A
    logic aPSEL, aPENABLE, aPWRITE, aPREADY, aPSLVERR, airq;
    logic [4:0] aPADDR; logic [7:0] aPWDATA, aPRDATA;
    // APB B
    logic bPSEL, bPENABLE, bPWRITE, bPREADY, bPSLVERR, birq;
    logic [4:0] bPADDR; logic [7:0] bPWDATA, bPRDATA;

    logic a_scl_oe, a_sda_oe, b_scl_oe, b_sda_oe;
    wire  scl = ~(a_scl_oe | b_scl_oe);
    wire  sda = ~(a_sda_oe | b_sda_oe);

    apb_bfm bfa (.PCLK(PCLK), .PRESETn(PRESETn), .PSEL(aPSEL), .PENABLE(aPENABLE),
                 .PWRITE(aPWRITE), .PADDR(aPADDR), .PWDATA(aPWDATA), .PRDATA(aPRDATA),
                 .PREADY(aPREADY), .PSLVERR(aPSLVERR));
    apb_bfm bfb (.PCLK(PCLK), .PRESETn(PRESETn), .PSEL(bPSEL), .PENABLE(bPENABLE),
                 .PWRITE(bPWRITE), .PADDR(bPADDR), .PWDATA(bPWDATA), .PRDATA(bPRDATA),
                 .PREADY(bPREADY), .PSLVERR(bPSLVERR));

    i2c_master_top ua (
        .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(aPSEL), .PENABLE(aPENABLE), .PWRITE(aPWRITE),
        .PADDR(aPADDR), .PWDATA(aPWDATA), .PRDATA(aPRDATA), .PREADY(aPREADY), .PSLVERR(aPSLVERR),
        .irq(airq), .scl_i(scl), .sda_i(sda), .scl_oe(a_scl_oe), .sda_oe(a_sda_oe));
    i2c_master_top ub (
        .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(bPSEL), .PENABLE(bPENABLE), .PWRITE(bPWRITE),
        .PADDR(bPADDR), .PWDATA(bPWDATA), .PRDATA(bPRDATA), .PREADY(bPREADY), .PSLVERR(bPSLVERR),
        .irq(birq), .scl_i(scl), .sda_i(sda), .scl_oe(b_scl_oe), .sda_oe(b_sda_oe));

    // ---------------- monitors (A's view) ----------------
    int  cyc = 0;
    always @(posedge PCLK) cyc++;
    int  c_bstart_det;          // cycle A's detector flags B's START
    int  a_state_at_det;        // A bit_ctrl state in that cycle
    bit  a_valid_at_det;        // A bit_ctrl cmd_valid in that cycle
    int  c_a_al;                // cycle of A's first al pulse (bit_ctrl)
    int  c_a_sda_pull;          // cycle A pulls SDA low in S_STA_SETUP -> HOLD_STA
    bit  a_sda_pull_scl_low;    // bus SCL was low when A made its "START"
    bit  first_det;
    int  n_bus_start;
    always @(posedge PCLK) begin
        if (ua.u_bit_ctrl.sta_det && !first_det) begin
            first_det      = 1;
            c_bstart_det   = cyc;
            a_state_at_det = ua.u_bit_ctrl.state_o;
            a_valid_at_det = ua.u_bit_ctrl.cmd_valid;
        end
        if (ua.u_bit_ctrl.al && c_a_al < 0) c_a_al = cyc;
        if (ua.u_bit_ctrl.state_o == 4 && ua.u_bit_ctrl.state_d == 5 && c_a_sda_pull < 0) begin
            c_a_sda_pull = cyc;
            a_sda_pull_scl_low = (scl === 1'b0);
        end
    end
    always @(negedge sda) if (scl === 1'b1) n_bus_start++;
    realtime t_r = 0; realtime min_high = 1e9; int nb = 0; logic [15:0] bits;
    always @(posedge scl) begin t_r = $realtime; #50 bits = {bits[14:0], sda}; nb++; end
    always @(negedge scl) if ($realtime - t_r < min_high && t_r > 0) min_high = $realtime - t_r;

    task automatic init(ref logic dummy);
    endtask

    initial begin
        logic [7:0] sta, stb;
        int k;
        for (k = 300; k <= 340; k++) begin
            min_high = 1e9; nb = 0; bits = 0; t_r = 0; first_det = 0; c_a_al = -1; c_a_sda_pull = -1; a_sda_pull_scl_low = 0; n_bus_start = 0;
            PRESETn = 1'b0;
            repeat (3) @(posedge PCLK); #2 PRESETn = 1'b1;
            repeat (20) @(posedge PCLK);
            fork
                begin bfa.apb_write(A_PRER_LO, 8'd49); bfa.apb_write(A_CTRL, 8'h80); bfa.apb_write(A_DATA, 8'hA0); end
                begin bfb.apb_write(A_PRER_LO, 8'd49); bfb.apb_write(A_CTRL, 8'h80); bfb.apb_write(A_DATA, 8'hA0); end
            join
            repeat (5) @(posedge PCLK);
            fork
                bfb.apb_write(A_CMD, 8'h90);
                begin repeat (k) @(posedge PCLK); bfa.apb_write(A_CMD, 8'h90); end
            join
            repeat (6000) @(posedge PCLK);
            bfa.apb_read(A_CMD, sta);
            bfb.apb_read(A_CMD, stb);
            $display("k=%0d: B-START seen by A at cyc %0d (A bit_state=%0d cmd_valid=%0b) | A al @%0d (%0s) | A pulls SDA @%0d (bus SCL low=%0b) | A: AL=%0b TIP=%0b IF=%0b owner=%0b | B: AL=%0b TIP=%0b IF=%0b | bus START conds=%0d | bus: min tHIGH=%0.0f ns, SCL pulses=%0d, first 9 bits=%09b",
                     k, c_bstart_det, a_state_at_det, a_valid_at_det,
                     c_a_al, (c_a_al < 0) ? "none" : $sformatf("+%0d cyc after det", c_a_al - c_bstart_det),
                     c_a_sda_pull, a_sda_pull_scl_low, sta[5], sta[1], sta[0], ua.u_bit_ctrl.owner,
                     stb[5], stb[1], stb[0], n_bus_start, min_high, nb, (nb >= 9) ? (bits >> (nb - 9)) : 0);
        end
        $finish;
    end
endmodule
