// ============================================================================
// i2c_monitor.v - Passive bus monitor: checks I2C timing against UM10204
//
// Checks the minimum values of tLOW, tHIGH, tSU;STA, tHD;STA, tSU;STO, tBUF
// and the maximum SCL frequency. Limits: Standard-mode if I2C_FREQ <= 100 kHz,
// otherwise Fast-mode (UM10204 Rev.7, Table 11).
// ============================================================================
`timescale 1ns/1ps
module i2c_monitor #(
    parameter integer I2C_FREQ = 100_000
)(
    input wire scl,
    input wire sda
);
    localparam FAST = (I2C_FREQ > 100_000);

    // limits in ns: 0 tLOW, 1 tHIGH, 2 tSU;STA, 3 tHD;STA, 4 tSU;STO, 5 tBUF
    real lim [0:5];
    real worst [0:5];                 // smallest value seen
    real f_max_lim;
    real period_min = 1.0e12;
    integer errors = 0, n_start = 0, n_stop = 0;
    integer k;

    initial begin
        if (!FAST) begin
            lim[0] = 4700; lim[1] = 4000; lim[2] = 4700; lim[3] = 4000; lim[4] = 4000; lim[5] = 4700;
            f_max_lim = 100.0e3;
        end else begin
            lim[0] = 1300; lim[1] =  600; lim[2] =  600; lim[3] =  600; lim[4] =  600; lim[5] = 1300;
            f_max_lim = 400.0e3;
        end
        for (k = 0; k < 6; k = k + 1) worst[k] = 1.0e12;
    end

    function [8*8-1:0] pname(input integer idx);
        case (idx)
            0: pname = "tLOW";    1: pname = "tHIGH";   2: pname = "tSU;STA";
            3: pname = "tHD;STA"; 4: pname = "tSU;STO"; default: pname = "tBUF";
        endcase
    endfunction

    task check_min(input integer idx, input real value);
        begin
            if (value < worst[idx]) worst[idx] = value;
            if (value < lim[idx]) begin
                errors = errors + 1;
                $display("[MON] %0t ns: TIMING VIOLATION %0s = %0.1f ns (min %0.1f ns)",
                         $time, pname(idx), value, lim[idx]);
            end
        end
    endtask

    real t_rise = 0, t_fall = 0, t_start = -1, t_stop = -1, t_prev_rise = -1;
    reg  busy = 1'b0, after_start = 1'b0;

    always @(posedge scl) begin
        if (busy) begin
            check_min(0, $realtime - t_fall);                       // tLOW
            if (t_prev_rise >= 0 && ($realtime - t_prev_rise) < period_min)
                period_min = $realtime - t_prev_rise;
            t_prev_rise = $realtime;
        end
        t_rise = $realtime;
    end

    always @(negedge scl) begin
        if (busy) check_min(1, $realtime - t_rise);                 // tHIGH
        if (after_start) begin
            check_min(3, $realtime - t_start);                      // tHD;STA
            after_start = 1'b0;
        end
        t_fall = $realtime;
    end

    always @(negedge sda) if (scl === 1'b1) begin                   // START / Sr
        if (busy)            check_min(2, $realtime - t_rise);      // tSU;STA (Sr)
        else if (t_stop >= 0) check_min(5, $realtime - t_stop);     // tBUF
        t_start = $realtime; after_start = 1'b1; busy = 1'b1;
        n_start = n_start + 1;
    end

    always @(posedge sda) if (scl === 1'b1 && busy) begin           // STOP
        check_min(4, $realtime - t_rise);                           // tSU;STO
        t_stop = $realtime; busy = 1'b0; t_prev_rise = -1;
        n_stop = n_stop + 1;
    end

    task report;
        real f_meas;
        begin
            f_meas = 1.0e9 / period_min;
            $display("  Bus timing (%0s-mode limits, UM10204 Table 11):", FAST ? "Fast" : "Standard");
            $display("    %-8s %10s %10s", "param", "worst", "min");
            for (k = 0; k < 6; k = k + 1)
                $display("    %-8s %8.2f us %8.2f us", pname(k), worst[k] / 1000.0, lim[k] / 1000.0);
            $display("    f_SCL max measured = %0.2f kHz (limit %0.0f kHz)", f_meas / 1000.0, f_max_lim / 1000.0);
            $display("    START seen = %0d, STOP seen = %0d, timing errors = %0d", n_start, n_stop, errors);
            if (f_meas > f_max_lim) begin
                errors = errors + 1;
                $display("[MON] f_SCL too high!");
            end
        end
    endtask
endmodule
