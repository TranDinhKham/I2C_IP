// ============================================================================
// Module      : i2c_scoreboard
// Description : Checking and reporting for the system-level testbench.
//               - check / cmp8: counted checks, every failure is printed.
//               - Reference model of the EEPROM slave (memory + address
//                 pointer), updated by the driver tasks from what the DUT was
//                 told to do and what the slave acknowledged.
//               - Expected bus byte queue: the driver pushes every byte that
//                 must appear on the bus (address, pointer, data written,
//                 data read); bus_byte() is called for every byte decoded by
//                 the bus monitor and compares in order.
//               - final_report(): adds the error counts of the other checkers
//                 and prints "TEST PASSED" or "TEST FAILED".
// ============================================================================
`timescale 1ns/1ps
module i2c_scoreboard;
    int n_checks = 0;
    int n_errors = 0;
    int max_print = 50;

    // reference model of the slave
    logic [7:0] ref_mem [0:255];
    logic [7:0] ref_ptr = 8'h00;

    // expected bus bytes
    logic [7:0] exp_q [$];
    bit         bus_check_en = 1'b1;
    int         n_bus_bytes  = 0;

    initial for (int i = 0; i < 256; i++) ref_mem[i] = 8'(i ^ 8'hA5);   // same init as the slave

    task automatic error(input string msg);
        n_errors++;
        if (n_errors <= max_print) $display("[%0t] SCOREBOARD ERROR: %s", $time, msg);
    endtask

    task automatic check(input bit cond, input string msg);
        n_checks++;
        if (!cond) error(msg);
    endtask

    task automatic cmp8(input logic [7:0] got, input logic [7:0] exp, input string what);
        n_checks++;
        if (got !== exp) error($sformatf("%s: got 0x%02h, expected 0x%02h", what, got, exp));
    endtask

    // ---- expected bus traffic ----
    task automatic expect_byte(input logic [7:0] b);
        if (bus_check_en) exp_q.push_back(b);
    endtask

    task automatic bus_byte(input logic [7:0] b);
        if (!bus_check_en) return;
        n_bus_bytes++;
        n_checks++;
        if (exp_q.size() == 0) error($sformatf("unexpected byte 0x%02h on the bus", b));
        else begin
            logic [7:0] e;
            e = exp_q.pop_front();
            if (e !== b) error($sformatf("bus byte 0x%02h, expected 0x%02h", b, e));
        end
    endtask

    task automatic flush_expected(input string why);
        if (exp_q.size() != 0) begin
            error($sformatf("%0d expected bus byte(s) never seen (%s)", exp_q.size(), why));
            exp_q.delete();
        end
    endtask

    // ---- final verdict ----
    task automatic final_report(input string test, input int other_errors, input string other_desc);
        flush_expected("end of test");
        $display("==================================================================");
        $display(" TEST %s : %0d scoreboard checks, %0d scoreboard errors, %0d bus bytes compared",
                 test, n_checks, n_errors, n_bus_bytes);
        $display(" other checkers: %s", other_desc);
        if (n_errors == 0 && other_errors == 0) $display(" TEST PASSED");
        else                                    $display(" TEST FAILED");
        $display("==================================================================");
    endtask
endmodule
