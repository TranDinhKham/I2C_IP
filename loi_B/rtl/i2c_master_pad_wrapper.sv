// ============================================================================
// Module      : i2c_master_pad_wrapper
// Description : Illustrative pad wrapper: turns the open-drain controls of
//               i2c_master_top into bidirectional SCL/SDA pins. This is the
//               only place in the design where tri-state logic appears.
//               External pull-up resistors are required on scl and sda.
// Parameters  : same as i2c_master_top
// Ports       : APB3 slave, irq, scl/sda (inout, open-drain)
// ============================================================================
`timescale 1ns/1ps
module i2c_master_pad_wrapper #(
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
    inout  wire        scl,
    inout  wire        sda
);

    logic scl_oe, sda_oe;

    i2c_master_top #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .PRER_RST    (PRER_RST),
        .FILTER_LEN  (FILTER_LEN)
    ) u_core (
        .PCLK    (PCLK),
        .PRESETn (PRESETn),
        .PSEL    (PSEL),
        .PENABLE (PENABLE),
        .PWRITE  (PWRITE),
        .PADDR   (PADDR),
        .PWDATA  (PWDATA),
        .PRDATA  (PRDATA),
        .PREADY  (PREADY),
        .PSLVERR (PSLVERR),
        .irq     (irq),
        .scl_i   (scl),
        .sda_i   (sda),
        .scl_oe  (scl_oe),
        .sda_oe  (sda_oe)
    );

    // open-drain pads
    assign scl = scl_oe ? 1'b0 : 1'bz;
    assign sda = sda_oe ? 1'b0 : 1'bz;

endmodule
