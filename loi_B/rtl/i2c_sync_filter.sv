// ============================================================================
// Module      : i2c_sync_filter
// Description : Input conditioning for the I2C bus lines. Each line (SCL, SDA)
//               goes through a 2-flip-flop synchronizer followed by a glitch
//               (spike) filter. The filtered output only changes after the
//               synchronized input has held the new value for FILTER_LEN
//               consecutive PCLK cycles.
//               Guarantee for asynchronous pulses of width W:
//                 W <= (FILTER_LEN-2)*T_clk : always rejected
//                 W >= (FILTER_LEN+1)*T_clk : always passed
//               Latency from an input edge to the output edge is
//               2 (synchronizer) + FILTER_LEN cycles (+0/1 for async sampling).
//               'settled' goes high once the pipeline has been refilled after
//               reset, i.e. the outputs reflect the real bus level; the
//               START/STOP detector must ignore edges before that.
// Clock/reset : single clock domain (clk = PCLK), async active-low reset.
//               Synchronizer/filter flops reset to 1 (idle bus level).
// Parameters  : FILTER_LEN - required number of stable samples (2..16).
//                            Default 7 rejects pulses <= 50 ns at 100 MHz.
// Ports       : clk, rst_n   - clock, async active-low reset
//               scl_i, sda_i - raw (asynchronous) bus inputs
//               scl_o, sda_o - synchronized + filtered outputs
//               settled      - outputs valid (pipeline refilled after reset)
// ============================================================================
`timescale 1ns/1ps
module i2c_sync_filter #(
    parameter int FILTER_LEN = 7
) (
    input  logic clk,
    input  logic rst_n,
    input  logic scl_i,
    input  logic sda_i,
    output logic scl_o,
    output logic sda_o,
    output logic settled
);

    // Counter must hold values 0 .. FILTER_LEN-1
    localparam int CW = (FILTER_LEN > 1) ? $clog2(FILTER_LEN) : 1;
    localparam logic [CW-1:0] CNT_MAX = CW'(FILTER_LEN - 1);
    // Cycles after reset until the filter output reflects the bus: 2 + FILTER_LEN
    localparam int SETTLE   = FILTER_LEN + 2;
    localparam int SW       = $clog2(SETTLE + 1);
    localparam logic [SW-1:0] SETTLE_V = SW'(SETTLE);

    logic [1:0] raw_in;
    logic [1:0] filt_out;

    assign raw_in = {scl_i, sda_i};
    assign scl_o  = filt_out[1];
    assign sda_o  = filt_out[0];

    for (genvar g = 0; g < 2; g++) begin : g_ch
        logic          meta_q;   // synchronizer stage 1
        logic          sync_q;   // synchronizer stage 2
        logic          filt_q;   // filtered output
        logic [CW-1:0] cnt_q;    // consecutive "different" samples - 1

        always_ff @(posedge clk or negedge rst_n) begin
            if (!rst_n) begin
                meta_q <= 1'b1;
                sync_q <= 1'b1;
                filt_q <= 1'b1;
                cnt_q  <= '0;
            end else begin
                meta_q <= raw_in[g];
                sync_q <= meta_q;
                if (sync_q == filt_q) begin
                    cnt_q <= '0;
                end else if (cnt_q == CNT_MAX) begin
                    filt_q <= sync_q;
                    cnt_q  <= '0;
                end else begin
                    cnt_q <= cnt_q + CW'(1);
                end
            end
        end

        assign filt_out[g] = filt_q;
    end

    // Settle counter: 'settled' rises SETTLE cycles after reset release
    logic [SW-1:0] settle_q;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            settle_q <= '0;
        end else if (settle_q != SETTLE_V) begin
            settle_q <= settle_q + SW'(1);
        end
    end
    assign settled = (settle_q == SETTLE_V);

endmodule
