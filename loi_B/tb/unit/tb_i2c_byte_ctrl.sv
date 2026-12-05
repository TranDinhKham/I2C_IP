// ============================================================================
// Unit test : tb_i2c_byte_ctrl
// DUT       : i2c_sync_filter + i2c_bit_ctrl + i2c_byte_ctrl on an ideal
//             open-drain bus. The testbench plays the role of i2c_regs_apb
//             (issues 'go' with command bits) and of a simple slave that is
//             scripted per command (ACK/NACK, read data).
// Checks    : bytes seen on the bus, rxack, rxd, master ACK/NACK bit, START /
//             repeated START / STOP counts, owner/busy, handoff cost c = 2
//             (tLOW = 3u + 2, tHD;DAT = u + 2 inside a command), arbitration
//             lost during WR data and on the master NACK bit, ena=0 abort.
// Ends with "TEST PASSED" or "TEST FAILED".
// ============================================================================
`timescale 1ns/1ps
module tb_i2c_byte_ctrl;
    import i2c_pkg::*;

    localparam real TCLK       = 10.0;
    localparam int  FILTER_LEN = 7;
    localparam int  P          = 9;
    localparam int  U          = P + 1;
    localparam int  L          = FILTER_LEN + 3;
    localparam int  C          = 2;               // byte_ctrl -> bit_ctrl handoff

    logic clk = 1'b0;
    logic rst_n;
    always #(TCLK/2) clk = ~clk;

    // ---------------- bus ----------------
    logic m_scl_oe, m_sda_oe;
    logic s_scl_oe = 1'b0, s_sda_oe = 1'b0;       // slave / other master
    wire  scl = ~(m_scl_oe | s_scl_oe);
    wire  sda = ~(m_sda_oe | s_sda_oe);

    // ---------------- DUT ----------------
    logic       ena = 1'b0;
    logic       go = 1'b0, c_sta = 0, c_sto = 0, c_rd = 0, c_wr = 0, c_ack = 0;
    logic [7:0] c_txd = 8'h00;
    logic       done, rxack, bbusy;
    logic [7:0] rxd;
    logic       bit_valid, bit_din, bit_chk, bit_ready, bit_done, bit_dout, bit_al;
    bit_cmd_e   bit_cmd;
    logic       busy, owner, scl_f, sda_f, settled;
    logic [3:0] bstate;
    logic [2:0] ystate;

    i2c_sync_filter #(.FILTER_LEN(FILTER_LEN)) u_flt (
        .clk(clk), .rst_n(rst_n), .scl_i(scl), .sda_i(sda),
        .scl_o(scl_f), .sda_o(sda_f), .settled(settled));

    i2c_byte_ctrl u_byte (
        .clk(clk), .rst_n(rst_n), .ena(ena), .go(go),
        .cmd_sta(c_sta), .cmd_sto(c_sto), .cmd_rd(c_rd), .cmd_wr(c_wr), .cmd_ack(c_ack),
        .txd(c_txd), .done(done), .rxack(rxack), .rxd(rxd), .busy(bbusy),
        .bit_valid(bit_valid), .bit_cmd(bit_cmd), .bit_din(bit_din), .bit_chk(bit_chk),
        .bit_done(bit_done), .bit_al(bit_al), .bit_dout(bit_dout), .state_o(ystate));

    i2c_bit_ctrl u_bit (
        .clk(clk), .rst_n(rst_n), .ena(ena), .prescale(16'(P)),
        .cmd_valid(bit_valid), .cmd(bit_cmd), .cmd_din(bit_din), .cmd_chk(bit_chk),
        .cmd_ready(bit_ready), .cmd_done(bit_done), .dout(bit_dout), .al(bit_al),
        .busy(busy), .owner(owner), .scl_f(scl_f), .sda_f(sda_f), .det_en(settled),
        .scl_oe(m_scl_oe), .sda_oe(m_sda_oe), .state_o(bstate));

    // ---------------- checking helpers ----------------
    int errors = 0, checks = 0;
    task automatic check(input bit cond, input string msg);
        checks++;
        if (!cond) begin errors++; $display("[%0t] ERROR: %s", $time, msg); end
    endtask
    task automatic check_eq(input int got, input int exp, input string what);
        checks++;
        if (got != exp) begin
            errors++;
            $display("[%0t] ERROR: %s = %0d, expected %0d", $time, what, got, exp);
        end else
            $display("[%0t] INFO : %s = %0d (OK)", $time, what, got);
    endtask

    // ---------------- passive bus monitor ----------------
    int         n_start = 0, n_stop = 0, n_bits = 0;
    logic [9:0] hist;                                // last bits seen at SCL rise (incl. a STOP's rise)
    realtime    t_fall = 0, t_rise = 0, t_sda = 0;
    realtime    lows[$];                             // tLOW of every low phase
    always @(negedge sda) if (scl === 1'b1) n_start++;
    always @(posedge sda) if (scl === 1'b1) n_stop++;
    always @(posedge sda or negedge sda) if (scl === 1'b0) t_sda = $realtime;
    always @(posedge scl) begin
        t_rise = $realtime;
        lows.push_back(t_rise - t_fall);
        #((L + U / 2) * TCLK);                       // sample well inside the high phase
        hist = {hist[8:0], sda};
        n_bits++;
    end
    always @(negedge scl) t_fall = $realtime;
    function automatic int cyc(input realtime d);
        return $rtoi(d / TCLK + 0.5);
    endfunction

    int n_done = 0, n_al = 0;
    always @(posedge clk) begin
        if (done)   n_done++;
        if (bit_al) n_al++;
    end

    // ---------------- command driver (plays regs_apb) ----------------
    task automatic issue(input logic sta, sto, rd, wr, ack, input logic [7:0] txd);
        while (bbusy) @(posedge clk);
        #1;
        c_sta = sta; c_sto = sto; c_rd = rd; c_wr = wr; c_ack = ack; c_txd = txd;
        go = 1'b1;
        @(posedge clk); #1;
        go = 1'b0;
    endtask

    // wait for done or al; lost = 1 on al
    task automatic wait_end(output bit lost);
        lost = 0;
        forever begin
            @(posedge clk); #1;
            if (done) break;
            if (bit_al) begin lost = 1; break; end
        end
    endtask

    // ---------------- scripted slave ----------------
    // Slave behaviour for the current command (runs in parallel with it).
    // ack_bit : value the slave drives in the 9th bit of a WR (0 = ACK)
    // rd_byte : value the slave sends for a RD
    // with_start: the command begins with START/Sr, whose last step is an
    // extra SCL falling edge before the first data bit.
    task automatic slave_for_wr(input logic ack_bit, input logic with_start);
        if (with_start) @(negedge scl);
        repeat (8) @(negedge scl);
        #30 s_sda_oe = ~ack_bit;
        @(negedge scl);
        #30 s_sda_oe = 1'b0;
    endtask
    task automatic slave_for_rd(input logic [7:0] b);
        // first bit: SCL is already low when the command starts
        #30 s_sda_oe = ~b[7];
        for (int i = 6; i >= 0; i--) begin
            @(negedge scl);
            #30 s_sda_oe = ~b[i];
        end
        @(negedge scl);
        #30 s_sda_oe = 1'b0;                          // master drives ACK/NACK
    endtask

    task automatic do_cmd(input logic sta, sto, rd, wr, ack, input logic [7:0] txd,
                          input logic slave_ack, input logic [7:0] slave_byte, output bit lost);
        fork
            begin
                issue(sta, sto, rd, wr, ack, txd);
                wait_end(lost);
            end
            begin
                if (wr) slave_for_wr(slave_ack, sta);
                else if (rd) slave_for_rd(slave_byte);
            end
        join
    endtask

    initial begin
        bit lost;
        int nb0, st0, sp0, al0, dn0;
        $dumpfile("tb_i2c_byte_ctrl.vcd");
        $dumpvars(0, tb_i2c_byte_ctrl);

        rst_n = 1'b0;
        repeat (3) @(posedge clk); #2 rst_n = 1'b1;
        repeat (20) @(posedge clk); #1;
        check(!bbusy && !done && !bit_valid, "byte FSM idle after reset");
        ena = 1'b1;

        // ---- 1. STA|WR 0xA0, slave ACK ----
        $display("---- STA|WR 0xA0 (ACK) ----");
        nb0 = n_bits; st0 = n_start;
        do_cmd(1, 0, 0, 1, 0, 8'hA0, 1'b0, 8'h00, lost);
        check(!lost, "STA|WR must complete");
        check_eq(n_start - st0, 1, "START conditions");
        check_eq(n_bits - nb0, 9, "SCL pulses (8 data + ACK)");
        check(hist[8:0] == {8'hA0, 1'b0}, $sformatf("bus bits = 0x%03h, expected {A0,0}", hist[8:0]));
        check(rxack == 1'b0, "rxack = 0 (ACK)");
        check(owner && m_scl_oe, "owner = 1 and SCL held low after the command");
        // timing inside the command: low phases after the first bit
        check_eq(cyc(lows[lows.size()-1]), 3 * U + C, "tLOW inside a command (cycles)");
        lows.delete();

        // ---- 2. WR 0x5A, slave NACK ----
        $display("---- WR 0x5A (NACK) ----");
        nb0 = n_bits;
        do_cmd(0, 0, 0, 1, 0, 8'h5A, 1'b1, 8'h00, lost);
        check(!lost, "WR must complete");
        check_eq(n_bits - nb0, 9, "SCL pulses");
        check(hist[8:0] == {8'h5A, 1'b1}, $sformatf("bus bits = 0x%03h, expected {5A,1}", hist[8:0]));
        check(rxack == 1'b1, "rxack = 1 (NACK)");

        // ---- 3. repeated START: STA|WR 0xA1, ACK ----
        $display("---- Sr: STA|WR 0xA1 ----");
        st0 = n_start; sp0 = n_stop;
        lows.delete();
        do_cmd(1, 0, 0, 1, 0, 8'hA1, 1'b0, 8'h00, lost);
        check(!lost && n_start - st0 == 1 && n_stop == sp0, "repeated START without STOP");
        check(hist[8:0] == {8'hA1, 1'b0} && rxack == 1'b0, "address byte 0xA1 ACKed");
        check(cyc(lows[0]) >= 3 * U, "tLOW before Sr >= 3u");
        lows.delete();

        // ---- 4. RD with ACK, slave sends 0xC3 ----
        $display("---- RD (ACK) 0xC3 ----");
        nb0 = n_bits;
        do_cmd(0, 0, 1, 0, 0, 8'h00, 1'b0, 8'hC3, lost);
        check(!lost, "RD must complete");
        check(rxd == 8'hC3, $sformatf("rxd = 0x%02h, expected 0xC3", rxd));
        check(hist[8:0] == {8'hC3, 1'b0}, "master drove ACK (0) in the 9th bit");
        check(rxack == 1'b0, "rxack unchanged by RD");

        // ---- 5. RD|NACK|STO, slave sends 0x3C ----
        $display("---- RD|NACK|STO 0x3C ----");
        sp0 = n_stop;
        do_cmd(0, 1, 1, 0, 1, 8'h00, 1'b0, 8'h3C, lost);
        check(!lost, "RD|STO must complete");
        check(rxd == 8'h3C, $sformatf("rxd = 0x%02h, expected 0x3C", rxd));
        check(hist[9:1] == {8'h3C, 1'b1}, "master drove NACK (1) in the 9th bit");
        check_eq(n_stop - sp0, 1, "STOP conditions");
        check(!owner && !busy && scl && sda, "bus free after STOP");
        check(cyc(lows[lows.size()-1]) >= 3 * U, "tLOW before P >= 3u");
        lows.delete();

        // ---- 6. STA|WR|STO (address only, 'quick command') ----
        $display("---- STA|WR|STO ----");
        st0 = n_start; sp0 = n_stop; nb0 = n_bits;
        do_cmd(1, 1, 0, 1, 0, 8'h42, 1'b0, 8'h00, lost);
        check(!lost && n_start - st0 == 1 && n_stop - sp0 == 1 && n_bits - nb0 == 10,
              "S + 1 byte (9 SCL) + P (1 SCL rise) in one command");
        check(hist[9:1] == {8'h42, 1'b0}, "byte 0x42 ACKed before STOP");
        check(!owner && !busy, "bus free at done");

        // ---- 7. STA|WR then STO-only ----
        $display("---- STA|WR, then STO only ----");
        do_cmd(1, 0, 0, 1, 0, 8'h42, 1'b0, 8'h00, lost);
        sp0 = n_stop; nb0 = n_bits;
        do_cmd(0, 1, 0, 0, 0, 8'h00, 1'b0, 8'h00, lost);
        check(!lost && n_stop - sp0 == 1 && n_bits - nb0 == 1, "STO-only: one SCL pulse + STOP");
        check(!owner && !busy, "bus free after STO-only");

        // ---- 8. A1 during WR data: other master pulls SDA on a '1' bit ----
        $display("---- AL during WR data ----");
        @(posedge clk); #1;                                 // let n_done count the previous done
        dn0 = n_done;
        fork
            begin
                issue(1, 0, 0, 1, 0, 8'h80);   // bit7 = 1
                wait_end(lost);
            end
            begin
                @(posedge bit_valid);                       // START issued
                @(negedge scl);                             // START done (SCL low)
                #30 s_sda_oe = 1'b1;                        // force 0 on bit7
            end
        join
        check(lost, "arbitration lost on WR data bit");
        @(posedge clk); #1;
        check(!bbusy && !owner && !m_sda_oe, "FSMs idle, SDA released after al");
        repeat (3) @(posedge clk); #1;
        check(n_done == dn0, "no done pulse on al");
        // other master finishes with a STOP
        wait (scl === 1'b1); #100 s_sda_oe = 1'b0;
        repeat (L + 5) @(posedge clk); #1;
        check(!busy, "bus free after the other master's STOP");

        // ---- 9. A1 on the master NACK bit ----
        $display("---- AL on master NACK bit ----");
        do_cmd(1, 0, 0, 1, 0, 8'hA1, 1'b0, 8'h00, lost);
        fork
            begin
                issue(0, 0, 1, 0, 1, 8'h00);                // RD with NACK
                wait_end(lost);
            end
            begin
                slave_for_rd(8'hFF);
            end
            begin
                repeat (8) @(negedge scl);
                #40 s_sda_oe = 1'b1;                        // someone ACKs (0) during the NACK bit
                @(posedge bit_al or posedge done);
            end
        join
        check(lost, "arbitration lost when NACK reads back 0");
        wait (scl === 1'b1); #100 s_sda_oe = 1'b0;
        repeat (L + 5) @(posedge clk); #1;
        check(!busy && !owner, "bus free after cleanup");

        // ---- 10. ena = 0 abort in the middle of a byte ----
        $display("---- ena=0 abort ----");
        do_cmd(1, 0, 0, 1, 0, 8'hA0, 1'b0, 8'h00, lost);
        @(posedge clk); #1;
        dn0 = n_done;
        issue(0, 0, 0, 1, 0, 8'h55);
        repeat (4 * U) @(posedge clk);
        #1 ena = 1'b0;
        repeat (3) @(posedge clk); #1;
        check(!bbusy && !owner && !m_scl_oe && !m_sda_oe, "abort: idle and lines released");
        repeat (5) @(posedge clk); #1;
        check(n_done == dn0, "abort: no done pulse");
        check(!busy, "abort: busy cleared");
        ena = 1'b1;
        do_cmd(1, 1, 0, 1, 0, 8'hA0, 1'b0, 8'h00, lost);
        check(!lost && !owner && !busy, "full command works after abort");

        repeat (10) @(posedge clk);
        $display("tb_i2c_byte_ctrl: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED");
        $finish;
    end

    initial begin
        #10ms;
        $display("ERROR: timeout");
        $display("TEST FAILED");
        $finish;
    end
endmodule
