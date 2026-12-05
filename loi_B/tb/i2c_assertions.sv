// ============================================================================
// File        : i2c_assertions.sv
// Description : Assertions of the verification plan (03_verification_plan.md,
//               section 5).
//   1) i2c_assertions     - SVA module bound into i2c_master_top (RTL only:
//                           uses internal signals). Needs a simulator with
//                           concurrent-assertion support (Verilator 5,
//                           Questa, XSim). Excluded for Icarus (__ICARUS__)
//                           and for netlist simulation (GATE_SIM).
//   2) i2c_port_checkers  - procedural checkers on DUT ports only; run on every
//                           simulator and on the netlist.
// Every failure goes through tb_pkg::ast_failed() and makes the test FAIL.
// ============================================================================
`timescale 1ns/1ps

`ifndef __ICARUS__
`ifndef GATE_SIM
module i2c_assertions (
    input logic       PCLK,
    input logic       PRESETn,
    input logic       PSEL,
    input logic       PWRITE,
    input logic [7:0] PRDATA,
    input logic       PREADY,
    input logic       PSLVERR,
    input logic       irq,
    input logic       scl_oe,
    input logic       sda_oe,
    input logic [3:0] bit_state,
    input logic       ctrl_en,
    input logic       ctrl_ien,
    input logic       tip,
    input logic       if_flag,
    input logic       al_flag,
    input logic       go,
    input logic       c_sta,
    input logic       c_sto,
    input logic       c_rd,
    input logic       c_wr,
    input logic       byte_busy,
    input logic       bit_al,
    input logic       bus_busy,
    input logic       bus_owner
);
    import tb_pkg::*;

    localparam logic [3:0] S_STA_SETUP    = 4'd4;
    localparam logic [3:0] S_STA_HOLD_STA = 4'd5;
    localparam logic [3:0] S_STO_SETUP    = 4'd9;
    localparam logic [3:0] S_STO_BUF      = 4'd10;

    // previous FSM state (same value as $past(bit_state) at the sampling edge)
    logic [3:0] bit_state_q;
    always_ff @(posedge PCLK) bit_state_q <= bit_state;

    logic start_gen, stop_gen;
    assign start_gen = (bit_state_q == S_STA_SETUP) && (bit_state == S_STA_HOLD_STA);
    assign stop_gen  = (bit_state_q == S_STO_SETUP) && (bit_state == S_STO_BUF);

    default clocking cb @(posedge PCLK); endclocking
    default disable iff (!PRESETn);

    // AS01: SDA changes only while the DUT holds SCL low, except START/STOP
    //       generation, arbitration lost and EN abort (spec 8.2 P2)
    AS01_sda_only_when_scl_low: assert property (
        ($changed(sda_oe) && !$past(scl_oe)) |-> (start_gen || stop_gen || bit_al || !ctrl_en || !$past(ctrl_en)))
        else ast_failed("AS01", "sda_oe changed while SCL was released (not START/STOP/AL/abort)");

    // AS02: no X/Z on outputs after reset
    AS02_no_x_outputs: assert property (!$isunknown({scl_oe, sda_oe, irq, PREADY, PSLVERR}))
        else ast_failed("AS02", "X/Z on scl_oe/sda_oe/irq/PREADY/PSLVERR");
    AS02_no_x_prdata: assert property ((PSEL && !PWRITE) |-> !$isunknown(PRDATA))
        else ast_failed("AS02", "X/Z on PRDATA during a read");

    // AS03: no accepted command with START and STOP but no byte
    AS03_no_void_cmd: assert property (go |-> !(c_sta && c_sto && !c_rd && !c_wr))
        else ast_failed("AS03", "accepted command STA+STO without RD/WR");

    // AS04: a STO command that ends without AL leaves the bus free
    AS04_busy_after_sto: assert property (($fell(tip) && c_sto && !al_flag && ctrl_en) |-> !bus_busy)
        else ast_failed("AS04", "BUSY still 1 when a STO command completed");

    // AS05: TIP = 1 during the whole byte transfer
    AS05_tip_during_byte: assert property (byte_busy |-> tip)
        else ast_failed("AS05", "byte controller busy while TIP = 0");

    // AS06: scl_oe and sda_oe never change on the same edge (spec 8.2 P1)
    AS06_no_simultaneous_change: assert property (!($changed(scl_oe) && $changed(sda_oe)))
        else ast_failed("AS06", "scl_oe and sda_oe changed on the same edge");

    // AS07: on arbitration lost SDA is released at once, SCL one cycle later at most
    AS07_al_release_sda: assert property (bit_al |-> !sda_oe)
        else ast_failed("AS07", "SDA still pulled low when al is raised");
    AS07_al_release_scl: assert property (bit_al |=> !scl_oe)
        else ast_failed("AS07", "SCL still pulled low one cycle after al");

    // AS08: irq = IF & IEN
    AS08_irq: assert property (irq == (if_flag && ctrl_ien))
        else ast_failed("AS08", "irq != IF & IEN");

    // AS10: EN cleared -> both lines released and owner cleared within 2 cycles
    AS10_en_abort: assert property ($fell(ctrl_en) |-> ##2 (!scl_oe && !sda_oe && !bus_owner))
        else ast_failed("AS10", "lines/owner not released 2 cycles after EN=0");

    // AS12: a command starts only when EN = 1 and TIP was 0
    AS12_accept_rules: assert property (go |-> ($past(ctrl_en) && !$past(tip)))
        else ast_failed("AS12", "command accepted while EN=0 or TIP=1");
endmodule

bind i2c_master_top i2c_assertions u_assert (
    .PCLK      (PCLK),
    .PRESETn   (PRESETn),
    .PSEL      (PSEL),
    .PWRITE    (PWRITE),
    .PRDATA    (PRDATA),
    .PREADY    (PREADY),
    .PSLVERR   (PSLVERR),
    .irq       (irq),
    .scl_oe    (scl_oe),
    .sda_oe    (sda_oe),
    .bit_state (bit_state),
    .ctrl_en   (ctrl_en),
    .ctrl_ien  (u_regs.ctrl_ien),
    .tip       (u_regs.st_tip),
    .if_flag   (u_regs.st_if),
    .al_flag   (u_regs.st_al),
    .go        (go),
    .c_sta     (c_sta),
    .c_sto     (c_sto),
    .c_rd      (c_rd),
    .c_wr      (c_wr),
    .byte_busy (byte_busy),
    .bit_al    (bit_al),
    .bus_busy  (bus_busy),
    .bus_owner (bus_owner)
);
`endif
`endif

// ----------------------------------------------------------------------------
// Port-level checkers (all simulators, RTL and netlist)
//   AS02 no X/Z on outputs, AS06 P1, AS09 PREADY/PSLVERR, AS11 tLOW >= 3u
//   exempt   : set by the test around intentional AL / EN abort / reset
//   u_cycles : PRER + 1 currently programmed (set by the driver)
// ----------------------------------------------------------------------------
module i2c_port_checkers (
    input logic       PCLK,
    input logic       PRESETn,
    input logic       PSEL,
    input logic       PWRITE,
    input logic [7:0] PRDATA,
    input logic       PREADY,
    input logic       PSLVERR,
    input logic       irq,
    input logic       scl_oe,
    input logic       sda_oe
);
    import tb_pkg::*;

    bit enable   = 1'b1;
    bit exempt   = 1'b0;
    int u_cycles = 200;
    int n_low_checked = 0;

    logic scl_oe_q = 1'b0, sda_oe_q = 1'b0;
    int   low_cnt  = 0;
    int   since_rst = 0;

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            since_rst = 0;
            low_cnt   = 0;
            scl_oe_q  = 1'b0;
            sda_oe_q  = 1'b0;
        end else begin
            if (since_rst < 1000) since_rst++;
            if (enable && since_rst > 1) begin
                // AS02
                if ($isunknown({scl_oe, sda_oe, irq, PREADY, PSLVERR}))
                    ast_failed("AS02", "X/Z on a DUT output");
                if (PSEL && !PWRITE && $isunknown(PRDATA))
                    ast_failed("AS02", "X/Z on PRDATA during a read");
                // AS09
                if (PREADY !== 1'b1 || PSLVERR !== 1'b0)
                    ast_failed("AS09", "PREADY != 1 or PSLVERR != 0");
                // AS06 (P1)
                if (scl_oe !== scl_oe_q && sda_oe !== sda_oe_q)
                    ast_failed("AS06", "scl_oe and sda_oe changed on the same edge");
                // AS11: every SCL low phase generated by the DUT lasts >= 3u
                if (scl_oe_q && !scl_oe) begin
                    n_low_checked++;
                    if (!exempt && low_cnt < 3 * u_cycles)
                        ast_failed("AS11", $sformatf("DUT SCL low phase %0d cycles < 3u = %0d", low_cnt, 3 * u_cycles));
                end
            end
            low_cnt  = scl_oe ? low_cnt + 1 : 0;
            scl_oe_q = scl_oe;
            sda_oe_q = sda_oe;
        end
    end
endmodule
