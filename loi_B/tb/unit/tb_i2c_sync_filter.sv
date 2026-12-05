// ============================================================================
// Unit test : tb_i2c_sync_filter
// Checks    : reset value (1), pulse rejection for widths < FILTER_LEN cycles,
//             pass-through for widths >= FILTER_LEN cycles (pulses offset
//             from PCLK edges, so a W-cycle pulse gives exactly W samples),
//             input-to-output latency (2 + FILTER_LEN cycles), independence
//             of SCL and SDA, rejection of 50/55 ns spikes with the default
//             parameter, and the 'settled' flag timing after reset.
// Ends with "TEST PASSED" or "TEST FAILED".
// ============================================================================
`timescale 1ns/1ps
module tb_i2c_sync_filter;
    localparam int  FILTER_LEN = 7;
    localparam real TCLK       = 10.0;          // 100 MHz
    localparam real SKEW       = 3.0;           // inputs change 3 ns after a clock edge

    logic clk = 1'b0;
    logic rst_n;                                // driven X -> 0 at t=0 (real negedge)
    logic scl_i = 1'b1, sda_i = 1'b1;
    logic scl_o, sda_o, settled;
    int   errors = 0;
    int   checks = 0;

    always #(TCLK/2) clk = ~clk;

    i2c_sync_filter #(.FILTER_LEN(FILTER_LEN)) dut (
        .clk(clk), .rst_n(rst_n),
        .scl_i(scl_i), .sda_i(sda_i),
        .scl_o(scl_o), .sda_o(sda_o), .settled(settled)
    );

    task automatic check(input bit cond, input string msg);
        checks++;
        if (!cond) begin
            errors++;
            $display("[%0t] ERROR: %s", $time, msg);
        end
    endtask

    // Drive a low pulse of 'width_ns' on the selected line (0 = SDA, 1 = SCL)
    // and record whether the filtered output ever went low.
    task automatic pulse_low(input int line, input real width_ns, output bit seen);
        seen = 1'b0;
        @(posedge clk); #(SKEW);
        if (line == 1) scl_i = 1'b0; else sda_i = 1'b0;
        fork
            begin
                #(width_ns);
                if (line == 1) scl_i = 1'b1; else sda_i = 1'b1;
            end
            begin
                repeat (FILTER_LEN + 2 + $rtoi(width_ns / TCLK) + 4) begin
                    @(posedge clk); #1;
                    if (line == 1 ? (scl_o == 1'b0) : (sda_o == 1'b0)) seen = 1'b1;
                end
            end
        join
        // wait until the filtered output is back to 1
        repeat (FILTER_LEN + 6) @(posedge clk);
    endtask

    initial begin
        bit seen;
        int lat;
        $dumpfile("tb_i2c_sync_filter.vcd");
        $dumpvars(0, tb_i2c_sync_filter);

        // ---------------- reset value ----------------
        rst_n = 1'b0;
        #1;
        check(scl_o === 1'b1 && sda_o === 1'b1, "outputs must be 1 during reset");
        check(settled === 1'b0, "settled must be 0 during reset");
        repeat (3) @(posedge clk);
        #(SKEW) rst_n = 1'b1;
        // settled must rise exactly FILTER_LEN + 2 cycles after reset release
        for (int c = 1; c <= FILTER_LEN + 4; c++) begin
            @(posedge clk); #1;
            if (c < FILTER_LEN + 2) check(!settled, $sformatf("settled must be 0 at cycle %0d", c));
            else                    check(settled,  $sformatf("settled must be 1 at cycle %0d", c));
        end
        check(scl_o === 1'b1 && sda_o === 1'b1, "outputs must be 1 after reset");

        // ---------------- pulse rejection / pass ----------------
        for (int line = 0; line < 2; line++) begin
            for (int w = 1; w <= FILTER_LEN + 2; w++) begin
                pulse_low(line, w * TCLK, seen);
                if (w < FILTER_LEN)
                    check(!seen, $sformatf("line %0d: %0d-cycle pulse must be rejected", line, w));
                else
                    check(seen, $sformatf("line %0d: %0d-cycle pulse must pass", line, w));
            end
        end

        // ---------------- 50 ns spike (tSP, Fast-mode) ----------------
        pulse_low(0, 50.0, seen);
        check(!seen, "50 ns SDA spike must be rejected");
        pulse_low(1, 50.0, seen);
        check(!seen, "50 ns SCL spike must be rejected");
        pulse_low(0, 55.0, seen);
        check(!seen, "55 ns SDA spike must be rejected");
        pulse_low(1, 80.0, seen);
        check(seen, "80 ns ((FILTER_LEN+1) cycles) SCL pulse must pass");
        // a positive spike while the line is low must be rejected as well
        @(posedge clk); #(SKEW) sda_i = 1'b0;
        repeat (FILTER_LEN + 4) @(posedge clk);
        check(sda_o === 1'b0, "SDA must follow a long low level");
        #(SKEW) sda_i = 1'b1; #(50.0) sda_i = 1'b0;
        seen = 1'b0;
        repeat (FILTER_LEN + 6) begin @(posedge clk); #1; if (sda_o) seen = 1'b1; end
        check(!seen, "50 ns positive SDA spike must be rejected");
        #(SKEW) sda_i = 1'b1;
        repeat (FILTER_LEN + 6) @(posedge clk);

        // ---------------- latency ----------------
        @(posedge clk); #(SKEW) scl_i = 1'b0;
        lat = 0;
        while (scl_o !== 1'b0 && lat < 40) begin @(posedge clk); #1; lat++; end
        $display("[%0t] INFO: SCL falling-edge latency = %0d cycles (expected %0d)", $time, lat, FILTER_LEN + 2);
        check(lat == FILTER_LEN + 2, "latency must be 2 + FILTER_LEN cycles");
        check(sda_o === 1'b1, "SDA must not be affected by SCL");
        #(SKEW) scl_i = 1'b1;
        repeat (FILTER_LEN + 6) @(posedge clk);

        // ---------------- async reset in the middle of a change ----------------
        @(posedge clk); #(SKEW) sda_i = 1'b0;
        repeat (FILTER_LEN + 4) @(posedge clk);
        #(SKEW) rst_n = 1'b0;
        #1 check(sda_o === 1'b1, "async reset must force output to 1 immediately");
        sda_i = 1'b1;
        repeat (2) @(posedge clk);
        #(SKEW) rst_n = 1'b1;
        repeat (FILTER_LEN + 6) @(posedge clk);
        check(sda_o === 1'b1 && scl_o === 1'b1, "outputs 1 after second reset");

        // ---------------- reset while the bus line is low ----------------
        // outputs reset to 1, then follow the real (low) level once settled
        @(posedge clk); #(SKEW) sda_i = 1'b0; rst_n = 1'b0;
        repeat (2) @(posedge clk);
        #(SKEW) rst_n = 1'b1;
        wait (settled === 1'b1);
        #1 check(sda_o === 1'b0, "SDA output reflects the low bus level once settled");
        #(SKEW) sda_i = 1'b1;
        repeat (FILTER_LEN + 6) @(posedge clk);

        $display("tb_i2c_sync_filter: %0d checks, %0d errors", checks, errors);
        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED");
        $finish;
    end

    initial begin
        #200us;
        $display("ERROR: timeout");
        $display("TEST FAILED");
        $finish;
    end
endmodule
