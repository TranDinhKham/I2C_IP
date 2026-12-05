// ============================================================================
// tb_i2c_master.sv - Self-checking SystemVerilog testbench for i2c_master
//
//   transaction class  -> random register address / data
//   i2c_slave_model    -> behavioural EEPROM-like slave (address 0x50)
//   i2c_monitor        -> checks bus timing against UM10204
//   scoreboard         -> compares every result with a reference memory
//
// Tests:
//   T1 reset values
//   T2 write 20 random bytes          -> slave memory must hold them
//   T3 read back the same 20 bytes    -> rdata must match
//   T4 60 random reads/writes mixed
//   T5 wrong slave address            -> must give NACK, memory unchanged
//   T6 clock stretching (20 us)       -> 10 writes + 10 reads still correct
//
// Plusargs: +SEED=n (random seed), +VCD (dump waveform to wave.vcd)
// ============================================================================
`timescale 1ns/1ps

// ---------------------------------------------------------------------------
// Transaction: one register write or read
// ---------------------------------------------------------------------------
class i2c_txn;
    bit       rw;          // 0 = write, 1 = read
    bit [6:0] dev;         // slave address
    bit [7:0] reg_a;       // register address
    bit [7:0] data;        // data to write / data expected

    function new(bit rw_i, bit [6:0] dev_i);
        rw  = rw_i;
        dev = dev_i;
    endfunction

    function void make_random();
        reg_a = $urandom;
        data  = $urandom;
    endfunction

    function string str();
        return $sformatf("%s dev=0x%02h reg=0x%02h data=0x%02h",
                         rw ? "READ " : "WRITE", dev, reg_a, data);
    endfunction
endclass

// ---------------------------------------------------------------------------
module tb_i2c_master;
    parameter integer I2C_FREQ = 100_000;
    localparam [6:0]  SLAVE_ADDR = 7'h50;

    // clock 100 MHz and reset
    reg clk = 1'b0, rst_n = 1'b0;
    always #5 clk = ~clk;

    // DUT signals
    reg        start = 1'b0, rw = 1'b0;
    reg  [6:0] dev_addr = 7'd0;
    reg  [7:0] reg_addr = 8'd0, wdata = 8'd0;
    wire [7:0] rdata;
    wire       busy, done, nack;

    // I2C bus: wired-AND with pull-up resistors
    wire scl, sda;
    pullup (scl);
    pullup (sda);

    i2c_master #(.CLK_FREQ(100_000_000), .I2C_FREQ(I2C_FREQ)) dut (
        .clk(clk), .rst_n(rst_n),
        .start(start), .rw(rw), .dev_addr(dev_addr), .reg_addr(reg_addr), .wdata(wdata),
        .rdata(rdata), .busy(busy), .done(done), .nack(nack),
        .scl(scl), .sda(sda));

    i2c_slave_model #(.ADDR(SLAVE_ADDR)) slave (.scl(scl), .sda(sda));
    i2c_monitor     #(.I2C_FREQ(I2C_FREQ)) mon (.scl(scl), .sda(sda));

    // -----------------------------------------------------------------------
    // Scoreboard
    // -----------------------------------------------------------------------
    reg [7:0] model [0:255];      // reference copy of the slave memory
    integer   pass_cnt = 0, fail_cnt = 0;
    reg [7:0] used_reg [0:19];    // registers written in T2

    task check(input bit ok, input string what);
        if (ok) pass_cnt++;
        else begin
            fail_cnt++;
            $display("    FAIL: %s", what);
        end
    endtask

    // Run one transaction on the DUT and check the result
    task run_txn(input i2c_txn t);
        bit expect_ack;
        expect_ack = (t.dev == SLAVE_ADDR);
        if (t.rw) t.data = model[t.reg_a];          // what a read must return

        @(posedge clk);
        rw <= t.rw; dev_addr <= t.dev; reg_addr <= t.reg_a; wdata <= t.data;
        start <= 1'b1;
        @(posedge clk);
        start <= 1'b0;
        do @(posedge clk); while (!done);

        if (!expect_ack)
            check(nack == 1'b1 && slave.mem[t.reg_a] == model[t.reg_a],
                  $sformatf("%s : expected NACK, got nack=%0b", t.str(), nack));
        else if (!t.rw) begin
            model[t.reg_a] = t.data;
            check(nack == 1'b0 && slave.mem[t.reg_a] == t.data,
                  $sformatf("%s : nack=%0b slave mem=0x%02h", t.str(), nack, slave.mem[t.reg_a]));
        end else
            check(nack == 1'b0 && rdata == t.data,
                  $sformatf("%s : nack=%0b rdata=0x%02h", t.str(), nack, rdata));
    endtask

    // Print the result of one test
    integer p0, f0;
    task begin_test;
        p0 = pass_cnt; f0 = fail_cnt;
    endtask
    task end_test(input string name);
        integer p, f;
        p = pass_cnt - p0; f = fail_cnt - f0;
        $display("  %-40s %s  (%0d/%0d checks)", name, (f == 0) ? "PASS" : "FAIL", p, p + f);
    endtask

    // -----------------------------------------------------------------------
    // Test sequence
    // -----------------------------------------------------------------------
    i2c_txn t;
    integer i, seed;

    initial begin
        if (!$value$plusargs("SEED=%d", seed)) seed = 1;
        i = seed;
        void'($urandom(i));                 // $urandom(var) changes var, so seed a copy
        if ($test$plusargs("VCD")) begin
            $dumpfile("wave.vcd");
            $dumpvars(0, tb_i2c_master);
        end

        $display("==============================================================");
        $display(" I2C master testbench   I2C_FREQ = %0d Hz   seed = %0d", I2C_FREQ, seed);
`ifdef BUG_LSB_FIRST
        $display(" !!! BUG INJECTED: BUG_LSB_FIRST (bits sent LSB first)");
`endif
`ifdef BUG_NO_STRETCH
        $display(" !!! BUG INJECTED: BUG_NO_STRETCH (clock stretching ignored)");
`endif
        $display("==============================================================");

        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);
        for (i = 0; i < 256; i++) model[i] = slave.mem[i];

        // T1 ------------------------------------------------------------
        begin_test();
        check(scl === 1'b1 && sda === 1'b1 && busy == 1'b0 && done == 1'b0 && nack == 1'b0,
              "bus not idle / outputs not zero after reset");
        end_test("T1 reset values");

        // T2 ------------------------------------------------------------
        begin_test();
        for (i = 0; i < 20; i++) begin
            t = new(1'b0, SLAVE_ADDR);
            t.make_random();
            used_reg[i] = t.reg_a;
            run_txn(t);
        end
        end_test("T2 write 20 random bytes");

        // T3 ------------------------------------------------------------
        begin_test();
        for (i = 0; i < 20; i++) begin
            t = new(1'b1, SLAVE_ADDR);
            t.reg_a = used_reg[i];
            run_txn(t);
        end
        end_test("T3 read back the 20 bytes");

        // T4 ------------------------------------------------------------
        begin_test();
        for (i = 0; i < 60; i++) begin
            t = new($urandom_range(0, 1), SLAVE_ADDR);
            t.make_random();
            run_txn(t);
        end
        end_test("T4 60 random reads/writes");

        // T5 ------------------------------------------------------------
        begin_test();
        for (i = 0; i < 4; i++) begin
            t = new(i[0], SLAVE_ADDR ^ (7'h01 << i));   // address differs in one bit
            t.make_random();
            run_txn(t);
        end
        end_test("T5 wrong address -> NACK");

        // T6 ------------------------------------------------------------
        begin_test();
        slave.stretch_ns = 20_000;                     // slave holds SCL low 20 us
        for (i = 0; i < 20; i++) begin
            t = new(i >= 10, SLAVE_ADDR);
            t.make_random();
            if (i >= 10) t.reg_a = used_reg[i - 10];
            run_txn(t);
        end
        slave.stretch_ns = 0;
        end_test("T6 clock stretching (20 us)");

        // Summary ------------------------------------------------------
        $display("--------------------------------------------------------------");
        mon.report();
        $display("--------------------------------------------------------------");
        $display(" Scoreboard: %0d passed, %0d failed", pass_cnt, fail_cnt);
        if (fail_cnt == 0 && mon.errors == 0)
            $display(" RESULT: TEST PASSED");
        else
            $display(" RESULT: TEST FAILED");
        $display("==============================================================");
        $finish;
    end

    // Watchdog: a hung testbench is also a failure
    initial begin
        #200_000_000;
        $display(" RESULT: TEST FAILED (timeout - DUT never finished)");
        $finish;
    end
endmodule
