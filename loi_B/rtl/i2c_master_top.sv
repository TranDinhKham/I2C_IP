// ============================================================================
// Module      : i2c_master_top
// Description : Top level of the APB I2C master core. Connects
//               i2c_regs_apb -> i2c_byte_ctrl -> i2c_bit_ctrl and the input
//               conditioning block i2c_sync_filter. No inout ports: the pads
//               are modelled by scl_oe/sda_oe (1 = pull low) and scl_i/sda_i.
//               Everything runs on PCLK; SCL is never used as a clock.
// Parameters  : CLK_FREQ_HZ - PCLK frequency in Hz (default 100 MHz)
//               PRER_RST    - prescaler reset value, default gives 100 kHz:
//                             ceil(CLK_FREQ_HZ / 500 kHz) - 1  (199 @ 100 MHz)
//               FILTER_LEN  - glitch filter length in PCLK cycles (2..16),
//                             default ceil(50 ns * f_clk) + 2  (7 @ 100 MHz)
// Ports       : APB3 slave (PCLK, PRESETn, PSEL, PENABLE, PWRITE, PADDR[4:0],
//               PWDATA[7:0], PRDATA[7:0], PREADY, PSLVERR), irq,
//               scl_i, sda_i (bus inputs), scl_oe, sda_oe (pull-down enables)
// ============================================================================
`timescale 1ns/1ps
module i2c_master_top #(
    parameter int          CLK_FREQ_HZ = 100_000_000,
    parameter logic [15:0] PRER_RST    = 16'((CLK_FREQ_HZ + 499_999) / 500_000 - 1),
    parameter int          FILTER_LEN  = (CLK_FREQ_HZ + 19_999_999) / 20_000_000 + 2
) (
    input  logic       PCLK,
    input  logic       PRESETn,
    input  logic       PSEL,
    input  logic       PENABLE,
    input  logic       PWRITE,
    input  logic [4:0] PADDR,
    input  logic [7:0] PWDATA,
    output logic [7:0] PRDATA,
    output logic       PREADY,
    output logic       PSLVERR,
    output logic       irq,
    input  logic       scl_i,
    input  logic       sda_i,
    output logic       scl_oe,
    output logic       sda_oe
);

    // ------------------------------------------------------------------
    // Parameter sanity check (elaboration time)
    // ------------------------------------------------------------------
    if (FILTER_LEN < 2 || FILTER_LEN > 16) begin : g_bad_filter_len
        $error("i2c_master_top: FILTER_LEN must be in 2..16");
    end

    // ------------------------------------------------------------------
    // Internal connections
    // ------------------------------------------------------------------
    logic              scl_f, sda_f, settled;
    logic              ctrl_en;
    logic [15:0]       prer;
    logic              go, c_sta, c_sto, c_rd, c_wr, c_ack;
    logic [7:0]        c_txd;
    logic              byte_done, byte_rxack, byte_busy;
    logic [7:0]        byte_rxd;
    logic              bit_valid, bit_din, bit_chk, bit_ready, bit_done, bit_dout, bit_al;
    i2c_pkg::bit_cmd_e bit_cmd;
    logic              bus_busy, bus_owner;
    logic [3:0]        bit_state;
    logic [2:0]        byte_state;

    // Observation points kept for assertions/coverage (bound from the
    // testbench in RTL simulation); not needed by the logic itself.
    logic unused_dbg;
    assign unused_dbg = ^{byte_busy, bit_ready, bit_state, byte_state};

    i2c_sync_filter #(
        .FILTER_LEN (FILTER_LEN)
    ) u_sync_filter (
        .clk     (PCLK),
        .rst_n   (PRESETn),
        .scl_i   (scl_i),
        .sda_i   (sda_i),
        .scl_o   (scl_f),
        .sda_o   (sda_f),
        .settled (settled)
    );

    i2c_regs_apb #(
        .PRER_RST (PRER_RST)
    ) u_regs (
        .PCLK     (PCLK),
        .PRESETn  (PRESETn),
        .PSEL     (PSEL),
        .PENABLE  (PENABLE),
        .PWRITE   (PWRITE),
        .PADDR    (PADDR),
        .PWDATA   (PWDATA),
        .PRDATA   (PRDATA),
        .PREADY   (PREADY),
        .PSLVERR  (PSLVERR),
        .irq      (irq),
        .ctrl_en  (ctrl_en),
        .prer     (prer),
        .go       (go),
        .cmd_sta  (c_sta),
        .cmd_sto  (c_sto),
        .cmd_rd   (c_rd),
        .cmd_wr   (c_wr),
        .cmd_ack  (c_ack),
        .cmd_txd  (c_txd),
        .done     (byte_done),
        .al_evt   (bit_al),
        .rxack_in (byte_rxack),
        .rxd_in   (byte_rxd),
        .busy_in  (bus_busy),
        .owner_in (bus_owner)
    );

    i2c_byte_ctrl u_byte_ctrl (
        .clk       (PCLK),
        .rst_n     (PRESETn),
        .ena       (ctrl_en),
        .go        (go),
        .cmd_sta   (c_sta),
        .cmd_sto   (c_sto),
        .cmd_rd    (c_rd),
        .cmd_wr    (c_wr),
        .cmd_ack   (c_ack),
        .txd       (c_txd),
        .done      (byte_done),
        .rxack     (byte_rxack),
        .rxd       (byte_rxd),
        .busy      (byte_busy),
        .bit_valid (bit_valid),
        .bit_cmd   (bit_cmd),
        .bit_din   (bit_din),
        .bit_chk   (bit_chk),
        .bit_done  (bit_done),
        .bit_al    (bit_al),
        .bit_dout  (bit_dout),
        .state_o   (byte_state)
    );

    i2c_bit_ctrl #(
        .DET_MUTE  (FILTER_LEN + 5)
    ) u_bit_ctrl (
        .clk       (PCLK),
        .rst_n     (PRESETn),
        .ena       (ctrl_en),
        .prescale  (prer),
        .cmd_valid (bit_valid),
        .cmd       (bit_cmd),
        .cmd_din   (bit_din),
        .cmd_chk   (bit_chk),
        .cmd_ready (bit_ready),
        .cmd_done  (bit_done),
        .dout      (bit_dout),
        .al        (bit_al),
        .busy      (bus_busy),
        .owner     (bus_owner),
        .scl_f     (scl_f),
        .sda_f     (sda_f),
        .det_en    (settled),
        .scl_oe    (scl_oe),
        .sda_oe    (sda_oe),
        .state_o   (bit_state)
    );

endmodule
