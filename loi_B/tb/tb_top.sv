// ============================================================================
// Module      : tb_top
// Description : System-level testbench of the I2C master IP.
//               - PCLK 100 MHz, PRESETn, APB3 BFM
//               - DUT: i2c_master_top (RTL) or its post-synthesis netlist
//                 (define GATE_SIM; same module name and ports)
//               - Open-drain bus: tri1 pull-ups (Icarus, Questa, XSim) or an
//                 equivalent wired-AND (Verilator); glitch injectors
//               - EEPROM slave model, auxiliary "other master" drivers,
//                 bus monitor, scoreboard, port checkers, SVA (bind, RTL),
//                 functional coverage (COVERAGE)
//               Plusargs: +TEST=<name> (default t01_reset_check), +SEED=<n>,
//                         +N=<transactions for t15>, +VCD[=file], +VERBOSE,
//                         +TIMEOUT_MS=<ms>
// ============================================================================
`timescale 1ns/1ps
module tb_top;
    import tb_pkg::*;

    localparam real TCLK = 10.0;          // 100 MHz

    // ------------------------------------------------------------------
    // clock, reset
    // ------------------------------------------------------------------
    logic PCLK = 1'b0;
    logic PRESETn;
    always #(TCLK/2) PCLK = ~PCLK;

    // ------------------------------------------------------------------
    // APB
    // ------------------------------------------------------------------
    logic       PSEL, PENABLE, PWRITE, PREADY, PSLVERR, irq;
    logic [4:0] PADDR;
    logic [7:0] PWDATA, PRDATA;

    // ------------------------------------------------------------------
    // I2C bus
    // ------------------------------------------------------------------
    logic dut_scl_oe, dut_sda_oe;
    logic slv_scl_oe, slv_sda_oe;
    logic aux_scl_oe = 1'b0, aux_sda_oe = 1'b0;          // other master
    logic glitch_scl_hi = 1'b0, glitch_sda_hi = 1'b0;    // positive spike injectors

`ifdef VERILATOR
    wire scl_od = ~(dut_scl_oe | slv_scl_oe | aux_scl_oe);
    wire sda_od = ~(dut_sda_oe | slv_sda_oe | aux_sda_oe);
`else
    tri1 scl_od, sda_od;                                  // pull-up resistors
    assign scl_od = dut_scl_oe ? 1'b0 : 1'bz;
    assign scl_od = slv_scl_oe ? 1'b0 : 1'bz;
    assign scl_od = aux_scl_oe ? 1'b0 : 1'bz;
    assign sda_od = dut_sda_oe ? 1'b0 : 1'bz;
    assign sda_od = slv_sda_oe ? 1'b0 : 1'bz;
    assign sda_od = aux_sda_oe ? 1'b0 : 1'bz;
`endif
    wire scl = scl_od | glitch_scl_hi;
    wire sda = sda_od | glitch_sda_hi;

    // ------------------------------------------------------------------
    // DUT
    // ------------------------------------------------------------------
    i2c_master_top dut (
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
        .scl_oe  (dut_scl_oe),
        .sda_oe  (dut_sda_oe)
    );

    // ------------------------------------------------------------------
    // verification components
    // ------------------------------------------------------------------
    apb_bfm u_bfm (
        .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE), .PWRITE(PWRITE),
        .PADDR(PADDR), .PWDATA(PWDATA), .PRDATA(PRDATA), .PREADY(PREADY), .PSLVERR(PSLVERR));

    i2c_slave_model #(.ADDR(7'h50)) u_slv (
        .scl_i(scl), .sda_i(sda), .scl_oe(slv_scl_oe), .sda_oe(slv_sda_oe));

    logic       mon_byte_stb, mon_byte_ack, mon_byte_is_addr, mon_byte_master_tx, mon_byte_dut_clk;
    logic [7:0] mon_byte_val;
    logic       mon_txn_stb, mon_txn_sr, mon_txn_read, mon_txn_stretch, mon_txn_addr_ack;
    int         mon_txn_len, mon_txn_mode;
    logic [6:0] mon_txn_addr;

    i2c_bus_monitor u_mon (
        .scl(scl), .sda(sda), .dut_scl_oe(dut_scl_oe), .dut_sda_oe(dut_sda_oe),
        .byte_stb(mon_byte_stb), .byte_val(mon_byte_val), .byte_ack(mon_byte_ack),
        .byte_is_addr(mon_byte_is_addr), .byte_master_tx(mon_byte_master_tx), .byte_dut_clk(mon_byte_dut_clk),
        .txn_stb(mon_txn_stb), .txn_len(mon_txn_len), .txn_sr(mon_txn_sr), .txn_read(mon_txn_read),
        .txn_stretch(mon_txn_stretch), .txn_mode(mon_txn_mode), .txn_addr(mon_txn_addr),
        .txn_addr_ack(mon_txn_addr_ack));

    i2c_scoreboard u_sb ();

    i2c_port_checkers u_chk (
        .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PWRITE(PWRITE), .PRDATA(PRDATA),
        .PREADY(PREADY), .PSLVERR(PSLVERR), .irq(irq), .scl_oe(dut_scl_oe), .sda_oe(dut_sda_oe));

    // every byte decoded by the monitor goes to the scoreboard
    always @(mon_byte_stb) if ($realtime > 0) u_sb.bus_byte(mon_byte_val);   // skip the x->0 init event

`ifdef COVERAGE
  `ifdef GATE_SIM
    // no internal signals in the netlist: FSM / command coverage not collected
    i2c_coverage u_cov (
        .clk(PCLK), .rst_n(PRESETn), .bit_state(4'd0), .byte_state(3'd0), .go(1'b0),
        .c_sta(1'b0), .c_sto(1'b0), .c_rd(1'b0), .c_wr(1'b0), .c_ack(1'b0), .al_flag(1'b0),
  `else
    i2c_coverage u_cov (
        .clk(PCLK), .rst_n(PRESETn), .bit_state(dut.bit_state), .byte_state(dut.byte_state), .go(dut.go),
        .c_sta(dut.c_sta), .c_sto(dut.c_sto), .c_rd(dut.c_rd), .c_wr(dut.c_wr), .c_ack(dut.c_ack),
        .al_flag(dut.u_regs.st_al),
  `endif
        .byte_stb(mon_byte_stb), .byte_ack(mon_byte_ack), .byte_is_addr(mon_byte_is_addr),
        .byte_master_tx(mon_byte_master_tx), .byte_dut_clk(mon_byte_dut_clk),
        .txn_stb(mon_txn_stb), .txn_len(mon_txn_len), .txn_sr(mon_txn_sr), .txn_read(mon_txn_read),
        .txn_stretch(mon_txn_stretch), .txn_mode(mon_txn_mode));
`endif

    // ------------------------------------------------------------------
    // deterministic random generator (identical on every simulator)
    // ------------------------------------------------------------------
    int unsigned rng_state = 32'h1234_5678;
    bit          rng_trace = 1'b0;          // +RNGTRACE: print every draw
    int          rng_count = 0;
    function automatic int unsigned rnd32();
        rng_state ^= rng_state << 13;
        rng_state ^= rng_state >> 17;
        rng_state ^= rng_state << 5;
        rng_count++;
        if (rng_trace) $display("RNG[%0d] = %08h", rng_count, rng_state);
        return rng_state;
    endfunction
    function automatic int rnd_range(input int lo, input int hi);   // inclusive
        int unsigned span, r;
        span = hi - lo + 1;
        r    = rnd32();
        return lo + int'(r % span);                                   // unsigned modulo
    endfunction

    // ------------------------------------------------------------------
    // driver tasks and tests
    // ------------------------------------------------------------------
    string       test_name;
    int unsigned seed;
    int          timeout_ms;
    string       vcd_file;
    `include "i2c_driver_tasks.sv"
    `include "tests/t01_reset_check.sv"
    `include "tests/t02_reg_rw.sv"
    `include "tests/t03_write_1byte.sv"
    `include "tests/t04_write_multi.sv"
    `include "tests/t05_read_1byte.sv"
    `include "tests/t06_read_multi.sv"
    `include "tests/t07_repeated_start.sv"
    `include "tests/t08_addr_nack.sv"
    `include "tests/t09_data_nack.sv"
    `include "tests/t10_clock_stretch.sv"
    `include "tests/t11_speed_100k_400k.sv"
    `include "tests/t12_arbitration_lost.sv"
    `include "tests/t13_reset_mid_transfer.sv"
    `include "tests/t14_interrupt.sv"
    `include "tests/t15_random_regression.sv"
    `include "tests/t16_en_abort.sv"
    `include "tests/t17_illegal_cmd.sv"
    `include "tests/t18_glitch_filter.sv"
    `include "tests/t19_bus_busy_external.sv"

    // ------------------------------------------------------------------
    // main
    // ------------------------------------------------------------------

    initial begin
        if (!$value$plusargs("TEST=%s", test_name)) test_name = "t01_reset_check";
        if (!$value$plusargs("SEED=%d", seed))      seed = 1;
        if (!$value$plusargs("TIMEOUT_MS=%d", timeout_ms)) timeout_ms = 2000;
        rng_state = (seed == 0) ? 32'h1234_5678 : (seed * 32'h9E37_79B9) ^ 32'h1234_5678;
        if (rng_state == 0) rng_state = 1;
        if ($test$plusargs("VCD")) begin
            if (!$value$plusargs("VCD=%s", vcd_file)) vcd_file = {test_name, ".vcd"};
            $dumpfile(vcd_file);
            $dumpvars(1, tb_top);          // APB, bus lines, irq, oe of every driver
`ifdef GATE_SIM
            $dumpvars(1, dut);             // netlist: ports only
`else
            $dumpvars(2, dut);             // RTL: top + every sub-module (FSM states, flags)
`endif
        end
        if ($test$plusargs("RNGTRACE")) rng_trace = 1'b1;
        if ($test$plusargs("VERBOSE")) begin
            u_mon.verbose = 1'b1;
            u_bfm.verbose = 1'b1;
        end
`ifdef GATE_SIM
        $display("SIMULATION: post-synthesis netlist (GATE_SIM)");
`else
        $display("SIMULATION: RTL");
`endif
        $display("TEST = %s   SEED = %0d", test_name, seed);

        do_reset(20);

        case (test_name)
            "t01_reset_check":       t01_reset_check();
            "t02_reg_rw":            t02_reg_rw();
            "t03_write_1byte":       t03_write_1byte();
            "t04_write_multi":       t04_write_multi();
            "t05_read_1byte":        t05_read_1byte();
            "t06_read_multi":        t06_read_multi();
            "t07_repeated_start":    t07_repeated_start();
            "t08_addr_nack":         t08_addr_nack();
            "t09_data_nack":         t09_data_nack();
            "t10_clock_stretch":     t10_clock_stretch();
            "t11_speed_100k_400k":   t11_speed_100k_400k();
            "t12_arbitration_lost":  t12_arbitration_lost();
            "t13_reset_mid_transfer": t13_reset_mid_transfer();
            "t14_interrupt":         t14_interrupt();
            "t15_random_regression": t15_random_regression();
            "t16_en_abort":          t16_en_abort();
            "t17_illegal_cmd":       t17_illegal_cmd();
            "t18_glitch_filter":     t18_glitch_filter();
            "t19_bus_busy_external": t19_bus_busy_external();
            default: u_sb.error($sformatf("unknown test '%s'", test_name));
        endcase

        finish_test();
    end

    initial begin
        int ms;
        if (!$value$plusargs("TIMEOUT_MS=%d", ms)) ms = 2000;
        repeat (ms) #1ms;
        u_sb.error($sformatf("simulation timeout after %0d ms", ms));
        finish_test();
    end
endmodule
