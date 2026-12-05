// ============================================================================
// Unit test : tb_i2c_bit_ctrl
// DUT       : i2c_sync_filter + i2c_bit_ctrl on an ideal open-drain bus
//             (wired-AND of the master and testbench pull-downs).
// The testbench plays the role of i2c_byte_ctrl: it issues the next
// bit-level command one cycle after the previous one completes (K = 1).
// Expected timing (cycles, u = P+1, L = FILTER_LEN+3):
//   tHD;STA = 3u, tSU;STA = 3u+L, tLOW = 3u+K, tHIGH = 2u+L,
//   tHD;DAT = u+K, tSU;DAT = 2u, tSU;STO = 3u+L, STOP->done = 3u
// Checks    : timing above, write/read data, clock stretching, busy/owner,
//             arbitration lost A1..A6, SDA-first release order on abort,
//             ena=0 (ignored commands, abort, busy cleared), no false START
//             after a reset while SDA is held low.
// Ends with "TEST PASSED" or "TEST FAILED".
// ============================================================================
`timescale 1ns/1ps
module tb_i2c_bit_ctrl;
    import i2c_pkg::*;

    localparam real TCLK       = 10.0;
    localparam int  FILTER_LEN = 7;
    localparam int  P          = 9;               // u = 10 cycles
    localparam int  U          = P + 1;
    localparam int  L          = FILTER_LEN + 3;  // input latency seen by the FSM
    localparam int  K          = 1;               // handoff cycles of this testbench

    logic clk = 1'b0;
    logic rst_n;
    always #(TCLK/2) clk = ~clk;

    // ---------------- bus ----------------
    logic m_scl_oe, m_sda_oe;                     // master (DUT)
    logic t_scl_oe = 1'b0, t_sda_oe = 1'b0;       // testbench (slave / other master)
    wire  scl = ~(m_scl_oe | t_scl_oe);
    wire  sda = ~(m_sda_oe | t_sda_oe);

    // ---------------- DUT ----------------
    logic        ena = 1'b0;
    logic [15:0] prescale = 16'(P);
    logic        cmd_valid = 1'b0;
    bit_cmd_e    cmd = BC_NOP;
    logic        cmd_din = 1'b1, cmd_chk = 1'b0;
    logic        cmd_ready, cmd_done, dout, al, busy, owner;
    logic        scl_f, sda_f, settled;
    logic [3:0]  state;

    i2c_sync_filter #(.FILTER_LEN(FILTER_LEN)) u_flt (
        .clk(clk), .rst_n(rst_n), .scl_i(scl), .sda_i(sda), .scl_o(scl_f), .sda_o(sda_f), .settled(settled));

    i2c_bit_ctrl u_dut (
        .clk(clk), .rst_n(rst_n), .ena(ena), .prescale(prescale),
        .cmd_valid(cmd_valid), .cmd(cmd), .cmd_din(cmd_din), .cmd_chk(cmd_chk),
        .cmd_ready(cmd_ready), .cmd_done(cmd_done), .dout(dout), .al(al),
        .busy(busy), .owner(owner), .scl_f(scl_f), .sda_f(sda_f), .det_en(settled),
        .scl_oe(m_scl_oe), .sda_oe(m_sda_oe), .state_o(state));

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
            $display("[%0t] ERROR: %s = %0d cycles, expected %0d", $time, what, got, exp);
        end else
            $display("[%0t] INFO : %s = %0d cycles (OK)", $time, what, got);
    endtask

    // ---------------- edge timestamps ----------------
    realtime t_scl_fall = 0, t_scl_rise = 0, t_sda_fall = 0, t_sda_rise = 0, t_sda_chg = 0;
    always @(negedge scl) t_scl_fall = $realtime;
    always @(posedge scl) t_scl_rise = $realtime;
    always @(negedge sda) begin t_sda_fall = $realtime; t_sda_chg = $realtime; end
    always @(posedge sda) begin t_sda_rise = $realtime; t_sda_chg = $realtime; end
    function automatic int cyc(input realtime a, input realtime b);
        return $rtoi((b - a) / TCLK + 0.5);
    endfunction

    // al / done pulse counters (to prove "no pulse" cases)
    int n_al = 0, n_done = 0;
    always @(posedge clk) begin
        if (al)       n_al++;
        if (cmd_done) n_done++;
    end

    // ---------------- command driver ----------------
    // Issues a command and waits for cmd_done or al. lost = 1 if al.
    task automatic run_cmd(input bit_cmd_e c, input logic din, input logic chk, output bit lost);
        while (!cmd_ready) begin @(posedge clk); #1; end
        cmd = c; cmd_din = din; cmd_chk = chk; cmd_valid = 1'b1;
        @(posedge clk); #1;
        cmd_valid = 1'b0; cmd = BC_NOP;
        lost = 1'b0;
        forever begin
            if (cmd_done) break;
            if (al) begin lost = 1'b1; break; end
            @(posedge clk); #1;
        end
    endtask

    // Write one bit and check bit-level timing against the previous SCL fall
    task automatic write_bit_timed(input logic b, input bit check_timing);
        bit lost;
        realtime fall0, sda0;
        fall0 = t_scl_fall;
        sda0  = t_sda_chg;
        run_cmd(BC_BIT, b, 1'b1, lost);
        check(!lost, "write bit must not lose arbitration");
        check(dout == b, $sformatf("dout readback of written bit %0b", b));
        if (check_timing) begin
            check_eq(cyc(fall0, t_scl_rise), 3 * U + K, "tLOW");
            check_eq(cyc(t_scl_rise, t_scl_fall), 2 * U + L, "tHIGH");
            if (t_sda_chg != sda0) begin
                check_eq(cyc(fall0, t_sda_chg), U + K, "tHD;DAT");
                check_eq(cyc(t_sda_chg, t_scl_rise), 2 * U, "tSU;DAT");
            end
        end
    endtask

    // Testbench slave answers the next bit with value v (changes SDA 30 ns
    // after SCL falls, releases 30 ns after the following SCL fall).
    task automatic slave_bit(input logic v);
        #30 t_sda_oe = ~v;
        @(negedge scl);
        #30 t_sda_oe = 1'b0;
    endtask

    task automatic read_bit(input logic v, output logic got);
        bit lost;
        fork
            slave_bit(v);
            run_cmd(BC_BIT, 1'b1, 1'b0, lost);
        join
        check(!lost, "read bit must not lose arbitration");
        got = dout;
    endtask

    // Bring the bus back to idle after an arbitration-lost case:
    // release SDA while SCL is high -> STOP condition -> busy = 0
    task automatic tb_release_with_stop();
        t_scl_oe = 1'b0;
        if (!sda) begin
            wait (scl === 1'b1);
            #100 t_sda_oe = 1'b0;
        end
        t_sda_oe = 1'b0;
        repeat (L + 5) @(posedge clk); #1;
        check(!busy, "busy must clear after the cleanup STOP");
    endtask

    task automatic check_al_released(input string what);
        @(posedge clk); #1;
        check(m_scl_oe == 1'b0 && m_sda_oe == 1'b0, {what, ": both lines released after al"});
        check(!owner, {what, ": owner cleared after al"});
        check(cmd_ready, {what, ": FSM back to IDLE after al"});
    endtask

    initial begin
        bit         lost;
        logic [7:0] rbyte;
        logic       b;
        int         al0, done0;
        realtime    t_rel;
        $dumpfile("tb_i2c_bit_ctrl.vcd");
        $dumpvars(0, tb_i2c_bit_ctrl);

        // ================= reset =================
        rst_n = 1'b0;
        #1;
        check(m_scl_oe === 1'b0 && m_sda_oe === 1'b0, "lines released during reset");
        repeat (3) @(posedge clk); #2 rst_n = 1'b1;
        repeat (20) @(posedge clk); #1;
        check(!busy && !owner && cmd_ready && !al && !cmd_done, "idle after reset");

        // ================= ena = 0: command ignored =================
        $display("---- ena=0: command ignored ----");
        cmd = BC_START; cmd_valid = 1'b1; @(posedge clk); #1 cmd_valid = 1'b0; cmd = BC_NOP;
        repeat (10 * U) @(posedge clk); #1;
        check(!m_scl_oe && !m_sda_oe && !owner && scl && sda && n_done == 0 && n_al == 0,
              "no bus activity and no pulses while ena=0");
        ena = 1'b1;
        repeat (5) @(posedge clk); #1;

        // ================= START from idle =================
        $display("---- START from idle ----");
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        check(!lost, "START must not lose arbitration");
        check(owner, "owner = 1 after START");
        check(m_scl_oe && m_sda_oe, "SCL and SDA held low after START");
        check_eq(cyc(t_sda_fall, t_scl_fall), 3 * U, "tHD;STA");
        check(busy, "busy = 1 after START");

        // ================= write 0xA5 =================
        $display("---- write 0xA5 ----");
        for (int i = 7; i >= 0; i--) write_bit_timed(8'hA5 >> i, 1'b1);
        // 9th bit: slave ACK
        read_bit(1'b0, b);
        check(b == 1'b0, "ACK bit must read 0");

        // ================= read 0x3C =================
        $display("---- read 0x3C ----");
        for (int i = 7; i >= 0; i--) begin
            read_bit(8'h3C >> i, b);
            rbyte[i] = b;
        end
        check(rbyte == 8'h3C, $sformatf("read byte 0x%02h, expected 0x3C", rbyte));
        // master NACK (writes 1, no arbitration check)
        run_cmd(BC_BIT, 1'b1, 1'b0, lost);
        check(!lost && m_sda_oe == 1'b0, "master NACK releases SDA");

        // ================= clock stretching =================
        $display("---- clock stretching (slave holds SCL low 25u) ----");
        t_scl_oe = 1'b1;                       // SCL is already low (master), slave joins
        fork
            begin
                #(25 * U * TCLK);
                t_rel = $realtime;
                t_scl_oe = 1'b0;
            end
            begin
                realtime fall0;
                fall0 = t_scl_fall;
                run_cmd(BC_BIT, 1'b0, 1'b1, lost);
                check(!lost && dout == 1'b0, "bit after stretching is correct");
                check(cyc(fall0, t_scl_rise) >= 25 * U, "SCL low is extended by the slave");
                check_eq(cyc(t_rel, t_scl_rise), 0, "SCL rises when the slave releases it");
                check_eq(cyc(t_scl_rise, t_scl_fall), 2 * U + L, "tHIGH after stretching");
            end
        join

        // ================= repeated START =================
        $display("---- repeated START ----");
        begin
            realtime fall0;
            fall0 = t_scl_fall;
            run_cmd(BC_START, 1'b1, 1'b0, lost);
            check(!lost && owner, "repeated START keeps ownership");
            check_eq(cyc(fall0, t_scl_rise), 3 * U + K, "tLOW before repeated START");
            check_eq(cyc(t_scl_rise, t_sda_fall), 3 * U + L, "tSU;STA");
            check_eq(cyc(t_sda_fall, t_scl_fall), 3 * U, "tHD;STA (repeated)");
        end
        write_bit_timed(1'b1, 1'b1);

        // ================= STOP =================
        $display("---- STOP ----");
        begin
            realtime fall0;
            fall0 = t_scl_fall;
            run_cmd(BC_STOP, 1'b1, 1'b0, lost);
            check(!lost, "STOP must not lose arbitration");
            check_eq(cyc(fall0, t_scl_rise), 3 * U + K, "tLOW before STOP");
            check_eq(cyc(t_scl_rise, t_sda_rise), 3 * U + L, "tSU;STO");
            check_eq(cyc(t_sda_rise, $realtime - 1.0), 3 * U, "STOP to done (tBUF)");
            check(!owner, "owner = 0 after STOP");
            check(!busy, "busy = 0 when STOP command completes");
            check(scl && sda && !m_scl_oe && !m_sda_oe, "bus idle after STOP");
        end

        // ================= A4: START while bus busy (other master) =================
        $display("---- A4: START while bus busy ----");
        t_sda_oe = 1'b1;                        // other master: START (SDA low, SCL high)
        repeat (L + 3) @(posedge clk); #1;
        check(busy && !owner, "busy set by foreign START");
        al0 = n_al;
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        check(lost, "A4: START while busy must lose arbitration");
        check(!m_scl_oe && !m_sda_oe, "A4: no bus activity from the master");
        check_al_released("A4");
        repeat (3) @(posedge clk); #1;
        check(n_al == al0 + 1, "A4: exactly one al pulse");
        tb_release_with_stop();

        // ================= A1: SDA mismatch while sending 1 =================
        $display("---- A1: SDA mismatch ----");
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        check(!lost, "START before A1");
        write_bit_timed(1'b0, 1'b0);
        fork
            begin #30 t_sda_oe = 1'b1; end      // other master drives 0 while we send 1
            run_cmd(BC_BIT, 1'b1, 1'b1, lost);
        join
        check(lost, "A1: arbitration lost when sending 1 and SDA reads 0");
        check_al_released("A1");
        tb_release_with_stop();

        // ================= A2: SDA low before repeated START =================
        $display("---- A2: SDA low at START ----");
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        write_bit_timed(1'b1, 1'b0);
        #30 t_sda_oe = 1'b1;                     // someone holds SDA low (SCL is low)
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        check(lost, "A2: repeated START with SDA stuck low loses arbitration");
        check_al_released("A2");
        tb_release_with_stop();

        // ================= A3: SDA does not rise at STOP =================
        $display("---- A3: SDA low at STOP ----");
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        write_bit_timed(1'b1, 1'b0);
        #30 t_sda_oe = 1'b1;
        run_cmd(BC_STOP, 1'b1, 1'b0, lost);
        check(lost, "A3: STOP with SDA stuck low loses arbitration");
        check_al_released("A3");
        tb_release_with_stop();

        // ================= A5: foreign STOP while owner =================
        $display("---- A5: foreign STOP ----");
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        write_bit_timed(1'b0, 1'b0);
        fork
            begin
                #30 t_sda_oe = 1'b1;              // pull SDA low while SCL low
                @(posedge scl);
                #50 t_sda_oe = 1'b0;              // release while SCL high -> STOP
            end
            run_cmd(BC_BIT, 1'b1, 1'b0, lost);    // read bit: no A1 check
        join
        check(lost, "A5: foreign STOP while owner loses arbitration");
        check_al_released("A5");
        repeat (L + 5) @(posedge clk); #1;
        check(!busy, "A5: busy cleared by the foreign STOP");

        // ================= ena = 0 abort in the middle of a bit =================
        $display("---- ena=0 abort ----");
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        @(posedge clk); #1;                       // let the counters see the START done pulse
        al0 = n_al; done0 = n_done;
        fork
            begin
                bit l2;
                run_cmd(BC_BIT, 1'b0, 1'b1, l2);  // will never complete
            end
            begin
                repeat (2 * U) @(posedge clk);
                #1 ena = 1'b0;
            end
        join_any
        disable fork;
        cmd_valid = 1'b0; cmd = BC_NOP;
        @(posedge clk); #1;
        check(!m_sda_oe && m_scl_oe && !owner && cmd_ready, "abort: SDA released first, SCL still low");
        @(posedge clk); #1;
        check(!m_scl_oe && !m_sda_oe, "abort: SCL released one cycle later");
        repeat (L + 5) @(posedge clk); #1;
        check(!busy, "abort: busy cleared (own transfer abandoned)");
        check(n_al == al0 && n_done == done0, "abort: no al / done pulse");
        ena = 1'b1;
        repeat (5) @(posedge clk);
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        check(!lost && owner, "START works again after abort");
        run_cmd(BC_STOP, 1'b1, 1'b0, lost);
        check(!lost && !owner && !busy, "STOP works again after abort");

        // ================= A6: foreign START while owner =================
        $display("---- A6: foreign START while owner ----");
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        write_bit_timed(1'b1, 1'b0);
        fork
            begin
                @(posedge scl);
                #50 t_sda_oe = 1'b1;              // SDA falls while SCL high -> START
            end
            run_cmd(BC_BIT, 1'b1, 1'b0, lost);    // read bit: no A1 check
        join
        check(lost, "A6: foreign START while owner loses arbitration");
        check_al_released("A6 (owner)");
        tb_release_with_stop();

        // ================= A6: foreign START while preparing START =================
        $display("---- A6: foreign START during START preparation ----");
        fork
            begin
                wait (state == 4'd4);              // S_STA_SETUP: SCL and SDA high
                #100 t_sda_oe = 1'b1;              // other master starts first
            end
            run_cmd(BC_START, 1'b1, 1'b0, lost);
        join
        check(lost, "A6: foreign START during tSU;STA loses arbitration");
        check(!m_sda_oe, "A6: master never pulled SDA low");
        check_al_released("A6 (prep)");
        tb_release_with_stop();

        // ================= reset while SDA is held low: no false START =================
        $display("---- reset with SDA held low ----");
        t_sda_oe = 1'b1;
        #3 rst_n = 1'b0;
        repeat (3) @(posedge clk); #3 rst_n = 1'b1;
        repeat (3 * L) @(posedge clk); #1;
        check(!busy, "no false START/busy after reset with SDA held low");
        ena = 1'b1;
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        check(lost, "START with SDA stuck low ends with arbitration lost (A2)");
        t_sda_oe = 1'b0;
        repeat (L + 5) @(posedge clk); #1;
        check(!busy && !owner, "bus idle once SDA is released");
        run_cmd(BC_START, 1'b1, 1'b0, lost);
        check(!lost && owner, "START works after the bus is released");
        run_cmd(BC_STOP, 1'b1, 1'b0, lost);
        check(!lost && !owner && !busy, "STOP works after the bus is released");

        // ================= summary =================
        repeat (10) @(posedge clk);
        $display("tb_i2c_bit_ctrl: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED");
        $finish;
    end

    initial begin
        #5ms;
        $display("ERROR: timeout");
        $display("TEST FAILED");
        $finish;
    end
endmodule
