// ============================================================================
// Module      : i2c_bus_monitor
// Description : Passive I2C bus monitor (testbench only).
//               - Decodes START / repeated START / address / data / ACK / STOP
//                 and logs one line per byte (verbose) and per transaction.
//               - Measures the UM10204 timing parameters on the bus and checks
//                 them against the limits of the current mode (Sm / Fm):
//                   f_SCL (period between bits of the same byte, not stretched,
//                   not across a command boundary), tLOW (every low phase),
//                   tHIGH, tSU;STA (Sr), tHD;STA, tSU;STO, tBUF, tSU;DAT,
//                   tHD;DAT / tVD;DAT of DUT-transmitted bits (max checked only
//                   when the preceding low phase is not a command wait).
//                 Optionally checks the exact DUT period 5u + L + c cycles.
//               - Framing checks: START/STOP only at byte boundaries, at least
//                 one byte between S/Sr and the next P/Sr (no void message).
//               - Keeps min/max per parameter and mode; report() prints them.
//               - Strobes (toggle outputs) for every byte and transaction so
//                 coverage / scoreboard can sample without hierarchical refs.
// Ports       : scl, sda         - bus levels
//               dut_scl_oe/sda_oe - DUT pull-down enables (attribution)
//               byte_* / txn_*    - decoded information + toggle strobes
// ============================================================================
`timescale 1ns/1ps
module i2c_bus_monitor (
    input  wire        scl,
    input  wire        sda,
    input  wire        dut_scl_oe,
    input  wire        dut_sda_oe,
    output logic       byte_stb,        // toggles once per completed byte
    output logic [7:0] byte_val,
    output logic       byte_ack,        // 9th bit level: 0 = ACK
    output logic       byte_is_addr,
    output logic       byte_master_tx,  // 1 = byte sent by the master
    output logic       byte_dut_clk,    // 1 = DUT generated the clock
    output logic       txn_stb,         // toggles once per transaction (at STOP)
    output int         txn_len,         // bytes after the last address byte
    output logic       txn_sr,
    output logic       txn_read,        // direction of the last address byte
    output logic       txn_stretch,
    output int         txn_mode,        // 0 = Sm, 1 = Fm
    output logic [6:0] txn_addr,
    output logic       txn_addr_ack
);
    // ---------------- configuration (set by driver / tests) ----------------
    bit      enable          = 1'b1;   // decoding and all checks
    bit      timing_en       = 1'b1;   // UM10204 timing checks
    bit      proto_en        = 1'b1;   // framing checks
    bit      verbose         = 1'b0;   // per-byte log
    bit      log_txn         = 1'b1;   // per-transaction log
    int      mode            = 0;      // 0 = Sm (100 kHz), 1 = Fm (400 kHz)
    int      u_cycles        = 200;    // PRER + 1 (for the exact period check)
    real     tclk_ns         = 10.0;
    int      lc_cycles       = 12;     // L + c of the DUT (spec 8.1)
    bit      exact_period_en = 1'b1;
    realtime t_last_cmd      = 0;      // time of the last CMD write (driver)

    // ---------------- results ----------------
    int n_timing_err = 0, n_proto_err = 0;
    int n_start = 0, n_sr = 0, n_stop = 0, n_bytes = 0, n_scl_rise = 0, n_txn = 0;

    // ---------------- UM10204 Rev.7 Table 11 limits (ns) ----------------
    // index: 0 period min (1/fmax), 1 tLOW, 2 tHIGH, 3 tSU;STA, 4 tHD;STA,
    //        5 tSU;STO, 6 tBUF, 7 tHD;DAT max (tVD;DAT), 8 tSU;DAT
    localparam int NP = 9;
    real lim_sm [NP] = '{10000.0, 4700.0, 4000.0, 4700.0, 4000.0, 4000.0, 4700.0, 3450.0, 250.0};
    real lim_fm [NP] = '{ 2500.0, 1300.0,  600.0,  600.0,  600.0,  600.0, 1300.0,  900.0, 100.0};
    string pname [NP] = '{"T_SCL (f_SCL)", "tLOW", "tHIGH", "tSU;STA", "tHD;STA", "tSU;STO", "tBUF",
                          "tHD;DAT(DUT)", "tSU;DAT"};
    real st_min [2*NP];
    real st_max [2*NP];
    int  st_n   [2*NP];
    int  per_cyc_min [2], per_cyc_max [2];

    initial begin
        for (int i = 0; i < 2*NP; i++) begin st_min[i] = 1.0e12; st_max[i] = 0.0; st_n[i] = 0; end
        per_cyc_min = '{1000000, 1000000};
        per_cyc_max = '{0, 0};
        byte_stb = 0; txn_stb = 0;
        byte_val = 0; byte_ack = 0; byte_is_addr = 0; byte_master_tx = 0; byte_dut_clk = 0;
        txn_len = 0; txn_sr = 0; txn_read = 0; txn_stretch = 0; txn_mode = 0; txn_addr = 0; txn_addr_ack = 0;
    end

    function automatic real lim(input int p);
        return (mode == 0) ? lim_sm[p] : lim_fm[p];
    endfunction

    // record a measured value; is_max = 1 means the limit is a maximum
    task automatic meas(input int p, input real v, input bit is_max, input bit do_check);
        int k;
        if (!timing_en) return;            // paused window (intentional AL / abort / reset)
        k = mode * NP + p;
        st_n[k]++;
        if (v < st_min[k]) st_min[k] = v;
        if (v > st_max[k]) st_max[k] = v;
        if (do_check && timing_en) begin
            if ((!is_max && v < lim(p)) || (is_max && v > lim(p))) begin
                n_timing_err++;
                $display("[%0t] MONITOR TIMING ERROR: %s = %0.1f ns violates %s %0.1f ns (%s)", $time,
                         pname[p], v, is_max ? "max" : "min", lim(p), mode ? "Fm" : "Sm");
            end
        end
    endtask

    task automatic proto_error(input string msg);
        if (proto_en) begin
            n_proto_err++;
            $display("[%0t] MONITOR PROTOCOL ERROR: %s", $time, msg);
        end
    endtask

    // ---------------- decoder state ----------------
    realtime t_rise = -1, t_fall = -1, t_prev_rise = -1, t_sda_chg = -1;
    realtime t_start = -1, t_stop = -1, t_dut_scl_rel = -1, t_dut_sda_chg = -1;
    bit      in_txn = 0, after_start = 0, addr_phase = 0, cur_read = 0;
    bit      dut_clk_low = 0;        // DUT pulled SCL low at the last fall
    bit      low_stretched = 0;
    int      bitcnt = 0;             // bits completed in the current frame
    int      seg_bytes = 0;          // bytes since the last S/Sr
    int      bytes_after_addr = 0;
    logic [7:0] sh = 0;
    logic    ack_bit = 1;
    logic [6:0] last_addr = 0;
    bit      last_addr_ack = 0;
    bit      t_stretch = 0, t_sr = 0;
    string   bytes_str = "";
    logic    scl_l = 1'b1, sda_l = 1'b1;

    always @(negedge dut_scl_oe) t_dut_scl_rel = $realtime;
    always @(dut_sda_oe)         t_dut_sda_chg = $realtime;

    // master transmits the current bit?  (address bits, write data, master ACK)
    function automatic bit master_tx_bit();
        if (addr_phase) return (bitcnt < 8);
        if (!cur_read)  return (bitcnt < 8);
        return (bitcnt == 8);
    endfunction

    // bring the decoder back to idle (after an intentionally broken frame)
    task automatic resync();
        in_txn = 0; after_start = 0; addr_phase = 0; bitcnt = 0; seg_bytes = 0;
        t_rise = -1; t_fall = -1; t_prev_rise = -1; t_start = -1;
    endtask

    always @(scl or sda) begin
        if (enable) begin
            // ---------------- SCL rising edge ----------------
            if (scl === 1'b1 && scl_l === 1'b0) begin
                n_scl_rise++;
                if (t_fall >= 0) begin
                    low_stretched = (t_dut_scl_rel >= t_fall) && ($realtime - t_dut_scl_rel > 1.0);
                    if (low_stretched && in_txn) t_stretch = 1;
                    meas(1, $realtime - t_fall, 1'b0, 1'b1);                       // tLOW
                    if (t_sda_chg > t_fall) meas(8, $realtime - t_sda_chg, 1'b0, 1'b1); // tSU;DAT
                    // DUT-transmitted bit: data hold / valid time
                    if (in_txn && dut_clk_low && master_tx_bit() && t_dut_sda_chg > t_fall)
                        meas(7, t_dut_sda_chg - t_fall, 1'b1, (t_last_cmd < t_fall));
                    // SCL period between bits of the same byte
                    if (in_txn && bitcnt >= 1 && t_prev_rise >= 0 && !low_stretched && t_last_cmd < t_fall) begin
                        real per;
                        int  pc;
                        per = $realtime - t_prev_rise;
                        meas(0, per, 1'b0, 1'b1);
                        if (dut_clk_low) begin
                            pc = $rtoi(per / tclk_ns + 0.5);
                            if (pc < per_cyc_min[mode]) per_cyc_min[mode] = pc;
                            if (pc > per_cyc_max[mode]) per_cyc_max[mode] = pc;
                            if (exact_period_en && timing_en &&
                                (pc < 5 * u_cycles + lc_cycles - 1 || pc > 5 * u_cycles + lc_cycles + 1)) begin
                                n_timing_err++;
                                $display("[%0t] MONITOR TIMING ERROR: SCL period %0d cycles, expected 5u+L+c = %0d (+-1)",
                                         $time, pc, 5 * u_cycles + lc_cycles);
                            end
                        end
                    end
                end
                // sample the bit
                if (in_txn && !after_start) begin
                    if (bitcnt < 8) sh = {sh[6:0], sda};
                    else            ack_bit = sda;
                end
                t_prev_rise = $realtime;
                t_rise      = $realtime;
            end

            // ---------------- SCL falling edge ----------------
            if (scl === 1'b0 && scl_l === 1'b1) begin
                if (t_rise >= 0) meas(2, $realtime - t_rise, 1'b0, 1'b1);         // tHIGH
                dut_clk_low = (dut_scl_oe === 1'b1);
                if (in_txn) begin
                    if (after_start) begin
                        meas(4, $realtime - t_start, 1'b0, 1'b1);                 // tHD;STA
                        after_start = 0;
                        bitcnt = 0;
                    end else begin
                        bitcnt++;
                        if (bitcnt == 9) begin
                            // ---- byte complete ----
                            n_bytes++;
                            seg_bytes++;
                            byte_val       = sh;
                            byte_ack       = ack_bit;
                            byte_is_addr   = addr_phase;
                            byte_master_tx = addr_phase || !cur_read;
                            byte_dut_clk   = dut_clk_low;
                            if (addr_phase) begin
                                last_addr     = sh[7:1];
                                last_addr_ack = !ack_bit;
                                cur_read      = sh[0];
                                bytes_after_addr = 0;
                                addr_phase    = 0;
                                if (verbose) $display("[%0t] MON: ADDR 0x%02h %s %s", $time, sh[7:1],
                                                      sh[0] ? "R" : "W", ack_bit ? "NACK" : "ACK");
                                bytes_str = {bytes_str, $sformatf(" [%02h%s%s]", sh[7:1], sh[0] ? "R" : "W", ack_bit ? "-" : "+")};
                            end else begin
                                bytes_after_addr++;
                                if (verbose) $display("[%0t] MON: DATA 0x%02h %s %s", $time, sh,
                                                      cur_read ? "(slave)" : "(master)", ack_bit ? "NACK" : "ACK");
                                bytes_str = {bytes_str, $sformatf(" %02h%s", sh, ack_bit ? "-" : "+")};
                            end
                            byte_stb = ~byte_stb;
                            bitcnt = 0;
                        end
                    end
                end
                t_fall = $realtime;
            end

            // ---------------- SDA edges ----------------
            if (sda !== sda_l && (sda === 1'b0 || sda === 1'b1) && (sda_l === 1'b0 || sda_l === 1'b1)) begin
                if (scl === 1'b1 && scl_l === 1'b1) begin
                    if (sda === 1'b0) begin
                        // ---- START or repeated START ----
                        if (in_txn) begin
                            n_sr++;
                            t_sr = 1;
                            if (t_rise >= 0) meas(3, $realtime - t_rise, 1'b0, 1'b1);   // tSU;STA
                            if (bitcnt != 0 || after_start) proto_error("repeated START inside a byte");
                            if (seg_bytes == 0)            proto_error("START followed by repeated START without a byte");
                            if (verbose) $display("[%0t] MON: Sr", $time);
                            bytes_str = {bytes_str, " Sr"};
                        end else begin
                            n_start++;
                            if (t_stop >= 0) meas(6, $realtime - t_stop, 1'b0, 1'b1);   // tBUF
                            in_txn = 1; t_sr = 0; t_stretch = 0; bytes_str = "S";
                            bytes_after_addr = 0;
                            if (verbose) $display("[%0t] MON: S", $time);
                        end
                        t_start = $realtime; after_start = 1; addr_phase = 1; bitcnt = 0; seg_bytes = 0;
                    end else begin
                        // ---- STOP ----
                        n_stop++;
                        if (t_rise >= 0) meas(5, $realtime - t_rise, 1'b0, 1'b1);        // tSU;STO
                        if (in_txn) begin
                            if (bitcnt != 0 || after_start) proto_error("STOP inside a byte");
                            if (seg_bytes == 0)            proto_error("void message (START followed by STOP)");
                            n_txn++;
                            txn_len      = bytes_after_addr;
                            txn_sr       = t_sr;
                            txn_read     = cur_read;
                            txn_stretch  = t_stretch;
                            txn_mode     = mode;
                            txn_addr     = last_addr;
                            txn_addr_ack = last_addr_ack;
                            txn_stb      = ~txn_stb;
                            if (log_txn) $display("[%0t] MON TXN(%s): %s P  (len=%0d Sr=%0d stretch=%0d)", $time,
                                                  mode ? "Fm" : "Sm", bytes_str, txn_len, txn_sr, txn_stretch);
                        end
                        in_txn = 0; after_start = 0; addr_phase = 0; bitcnt = 0;
                        t_stop = $realtime;
                        t_rise = -1;                    // tHIGH of the STOP clock is not a bit
                        if (verbose) $display("[%0t] MON: P", $time);
                    end
                end else begin
                    t_sda_chg = $realtime;              // data change while SCL low
                end
            end
        end
        scl_l = scl;
        sda_l = sda;
    end

    // ---------------- summary table ----------------
    task automatic report();
        $display("---------------- I2C bus monitor timing summary ----------------");
        for (int m = 0; m < 2; m++) begin
            if (st_n[m*NP + 1] == 0) continue;
            $display("  Mode %s (limits UM10204 Rev.7 Table 11)", m ? "Fm 400 kHz" : "Sm 100 kHz");
            $display("    %-14s %6s %12s %12s %12s", "parameter", "n", "min (ns)", "max (ns)", "limit (ns)");
            for (int p = 0; p < NP; p++) begin
                int k;
                k = m*NP + p;
                if (st_n[k] == 0) continue;
                $display("    %-14s %6d %12.1f %12.1f %8s %0.0f", pname[p], st_n[k], st_min[k], st_max[k],
                         (p == 7) ? "max" : "min", (m == 0) ? lim_sm[p] : lim_fm[p]);
            end
            if (st_n[m*NP] > 0)
                $display("    f_SCL measured = %0.3f .. %0.3f kHz (limit %0.0f kHz); DUT period = %0d .. %0d PCLK cycles",
                         1.0e6 / st_max[m*NP], 1.0e6 / st_min[m*NP], (m == 0) ? 100.0 : 400.0,
                         per_cyc_min[m], per_cyc_max[m]);
        end
        $display("  START=%0d Sr=%0d STOP=%0d bytes=%0d txn=%0d  timing_err=%0d protocol_err=%0d",
                 n_start, n_sr, n_stop, n_bytes, n_txn, n_timing_err, n_proto_err);
        $display("-----------------------------------------------------------------");
    endtask
endmodule
