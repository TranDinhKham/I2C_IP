// ============================================================================
// Module      : i2c_byte_ctrl
// Description : Byte-level controller of the I2C master. Executes one
//               accepted CMD (optional START/Sr, one byte write or read with
//               the 9th ACK bit, optional STOP) as a sequence of bit-level
//               commands for i2c_bit_ctrl.
//               - WR : 8 data bits MSB first (arbitration check on), then the
//                      9th bit is read: rxack = sampled SDA (1 = NACK).
//               - RD : 8 bits read MSB first into rxd, then the 9th bit is
//                      driven with cmd_ack (0 = ACK, 1 = NACK); arbitration
//                      check is on for this bit (only matters for NACK).
//               - 'done' pulses when the whole command completes normally.
//                 On arbitration lost (bit_al) or ena = 0 the FSM returns to
//                 IDLE without 'done'.
// Clock/reset : single clock (clk = PCLK), async active-low reset.
// Ports       : clk, rst_n         - clock, reset
//               ena                - core enable (0 = abort)
//               go                 - one-cycle pulse: start the latched command
//               cmd_sta/sto/rd/wr  - command bits (valid with go)
//               cmd_ack            - ACK bit to send after a read
//               txd                - byte to write (valid with go)
//               done               - one-cycle pulse: command completed normally
//               rxack              - ACK sampled in the 9th bit of the last WR
//               rxd                - byte received by the last RD
//               busy               - FSM not idle
//               bit_*              - command interface to i2c_bit_ctrl
//               state_o            - current FSM state (coverage/debug only)
// ============================================================================
`timescale 1ns/1ps
module i2c_byte_ctrl (
    input  logic              clk,
    input  logic              rst_n,
    input  logic              ena,
    input  logic              go,
    input  logic              cmd_sta,
    input  logic              cmd_sto,
    input  logic              cmd_rd,
    input  logic              cmd_wr,
    input  logic              cmd_ack,
    input  logic [7:0]        txd,
    output logic              done,
    output logic              rxack,
    output logic [7:0]        rxd,
    output logic              busy,
    output logic              bit_valid,
    output i2c_pkg::bit_cmd_e bit_cmd,
    output logic              bit_din,
    output logic              bit_chk,
    input  logic              bit_done,
    input  logic              bit_al,
    input  logic              bit_dout,
    output logic [2:0]        state_o
);

    typedef enum logic [2:0] {
        B_IDLE  = 3'd0,
        B_START = 3'd1,
        B_WRITE = 3'd2,
        B_READ  = 3'd3,
        B_ACK   = 3'd4,
        B_STOP  = 3'd5
    } state_e;

    state_e state_q, state_d;

    logic [2:0] cnt_q, cnt_d;          // remaining data bits - 1
    logic [7:0] sr_q, sr_d;            // shift register
    logic       sto_q, rd_q, wr_q, ack_q;
    logic       sto_d, rd_d, wr_d, ack_d;
    logic       rxack_d, done_d;
    logic       bv_d, bdin_d, bchk_d;
    i2c_pkg::bit_cmd_e bcmd_d;
    logic       txd_msb, sr_b7, sr_b6;
    logic [6:0] sr_low;

    assign txd_msb = txd[7];
    assign sr_b7   = sr_q[7];
    assign sr_b6   = sr_q[6];
    assign sr_low  = sr_q[6:0];

    always_comb begin
        state_d = state_q;
        cnt_d   = cnt_q;
        sr_d    = sr_q;
        sto_d   = sto_q;
        rd_d    = rd_q;
        wr_d    = wr_q;
        ack_d   = ack_q;
        rxack_d = rxack;
        done_d  = 1'b0;
        bv_d    = 1'b0;
        bcmd_d  = bit_cmd;
        bdin_d  = bit_din;
        bchk_d  = bit_chk;

        case (state_q)
            B_IDLE: begin
                if (go) begin
                    sto_d = cmd_sto;
                    rd_d  = cmd_rd;
                    wr_d  = cmd_wr;
                    ack_d = cmd_ack;
                    sr_d  = txd;
                    bv_d  = 1'b1;
                    if (cmd_sta) begin
                        bcmd_d  = i2c_pkg::BC_START;
                        state_d = B_START;
                    end else if (cmd_wr) begin
                        bcmd_d  = i2c_pkg::BC_BIT;
                        bdin_d  = txd_msb;
                        bchk_d  = 1'b1;
                        cnt_d   = 3'd7;
                        state_d = B_WRITE;
                    end else if (cmd_rd) begin
                        bcmd_d  = i2c_pkg::BC_BIT;
                        bdin_d  = 1'b1;
                        bchk_d  = 1'b0;
                        cnt_d   = 3'd7;
                        state_d = B_READ;
                    end else if (cmd_sto) begin
                        bcmd_d  = i2c_pkg::BC_STOP;
                        state_d = B_STOP;
                    end else begin
                        bv_d   = 1'b0;                 // nothing to do
                        done_d = 1'b1;
                    end
                end
            end

            B_START: if (bit_done) begin
                bv_d = 1'b1;
                if (wr_q) begin
                    bcmd_d  = i2c_pkg::BC_BIT;
                    bdin_d  = sr_b7;
                    bchk_d  = 1'b1;
                    cnt_d   = 3'd7;
                    state_d = B_WRITE;
                end else if (rd_q) begin
                    bcmd_d  = i2c_pkg::BC_BIT;
                    bdin_d  = 1'b1;
                    bchk_d  = 1'b0;
                    cnt_d   = 3'd7;
                    state_d = B_READ;
                end else if (sto_q) begin
                    bcmd_d  = i2c_pkg::BC_STOP;
                    state_d = B_STOP;
                end else begin
                    bv_d    = 1'b0;
                    done_d  = 1'b1;
                    state_d = B_IDLE;
                end
            end

            B_WRITE: if (bit_done) begin
                bv_d   = 1'b1;
                bcmd_d = i2c_pkg::BC_BIT;
                if (cnt_q == 3'd0) begin
                    bdin_d  = 1'b1;                    // release SDA for slave ACK
                    bchk_d  = 1'b0;
                    state_d = B_ACK;
                end else begin
                    sr_d   = {sr_low, 1'b0};
                    bdin_d = sr_b6;
                    bchk_d = 1'b1;
                    cnt_d  = cnt_q - 3'd1;
                end
            end

            B_READ: if (bit_done) begin
                bv_d   = 1'b1;
                bcmd_d = i2c_pkg::BC_BIT;
                sr_d   = {sr_low, bit_dout};
                if (cnt_q == 3'd0) begin
                    bdin_d  = ack_q;                   // master ACK/NACK
                    bchk_d  = 1'b1;
                    state_d = B_ACK;
                end else begin
                    bdin_d = 1'b1;
                    bchk_d = 1'b0;
                    cnt_d  = cnt_q - 3'd1;
                end
            end

            B_ACK: if (bit_done) begin
                if (wr_q) rxack_d = bit_dout;
                if (sto_q) begin
                    bv_d    = 1'b1;
                    bcmd_d  = i2c_pkg::BC_STOP;
                    state_d = B_STOP;
                end else begin
                    done_d  = 1'b1;
                    state_d = B_IDLE;
                end
            end

            B_STOP: if (bit_done) begin
                done_d  = 1'b1;
                state_d = B_IDLE;
            end

            default: state_d = B_IDLE;
        endcase

        // arbitration lost or core disabled: abort without 'done'
        if (bit_al || !ena) begin
            state_d = B_IDLE;
            bv_d    = 1'b0;
            done_d  = 1'b0;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_q   <= B_IDLE;
            cnt_q     <= '0;
            sr_q      <= '0;
            sto_q     <= 1'b0;
            rd_q      <= 1'b0;
            wr_q      <= 1'b0;
            ack_q     <= 1'b0;
            rxack     <= 1'b0;
            done      <= 1'b0;
            bit_valid <= 1'b0;
            bit_cmd   <= i2c_pkg::BC_NOP;
            bit_din   <= 1'b1;
            bit_chk   <= 1'b0;
        end else begin
            state_q   <= state_d;
            cnt_q     <= cnt_d;
            sr_q      <= sr_d;
            sto_q     <= sto_d;
            rd_q      <= rd_d;
            wr_q      <= wr_d;
            ack_q     <= ack_d;
            rxack     <= rxack_d;
            done      <= done_d;
            bit_valid <= bv_d;
            bit_cmd   <= bcmd_d;
            bit_din   <= bdin_d;
            bit_chk   <= bchk_d;
        end
    end

    assign rxd     = sr_q;
    assign busy    = (state_q != B_IDLE);
    assign state_o = state_q;

endmodule
