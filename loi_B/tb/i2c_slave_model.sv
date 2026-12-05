// ============================================================================
// Module      : i2c_slave_model
// Description : Behavioural I2C slave with EEPROM-like behaviour (testbench
//               only - uses SCL/SDA edges as events, which is fine in a TB).
//               - 256-byte memory, 8-bit address pointer.
//               - Write: S, {addr,0}, ptr, data..., P   (ptr auto-increments)
//               - Read : S, {addr,0}, ptr, Sr, {addr,1}, data... (master NACKs
//                        the last byte), P; or a current-address read
//                        S, {addr,1}, data...   (ptr increments per byte)
//               - Input spike filter like a Fast-mode device: changes on
//                 SCL/SDA shorter than spike_ns are ignored (adds spike_ns of
//                 latency to what the slave sees).
//               Knobs (variables, set hierarchically by the test):
//                 addr7        - 7-bit slave address
//                 enable       - 0: never ACK anything (absent device)
//                 nack_addr    - 1: NACK its own address
//                 nack_after   - N>0: NACK the N-th data byte of a write
//                                (that byte is not stored), 0: never
//                 stretch_ns   - time SCL is held low by the slave
//                 stretch_mode - 0 none, 1 after every 9th bit, 2 after every bit
//                 t_hd_ns      - delay of SDA changes after (filtered) SCL falls
//                 spike_ns     - input spike filter width, default 55 ns (0 = off)
//               Detects START/STOP at any time (repeated START restarts the
//               frame). reset_model() returns to idle and releases the lines.
// Ports       : scl_i, sda_i (bus levels), scl_oe, sda_oe (1 = pull low)
// ============================================================================
`timescale 1ns/1ps
module i2c_slave_model #(
    parameter logic [6:0] ADDR = 7'h50
) (
    input  wire  scl_i,
    input  wire  sda_i,
    output logic scl_oe,
    output logic sda_oe
);
    // ---------------- knobs ----------------
    logic [6:0] addr7        = ADDR;
    bit         enable       = 1'b1;
    bit         nack_addr    = 1'b0;
    int         nack_after   = 0;
    int         stretch_ns   = 0;
    int         stretch_mode = 0;
    int         t_hd_ns      = 300;
    int         spike_ns     = 55;      // rejects spikes of up to 55 ns (Fm tSP: 50 ns)
    bit         verbose      = 1'b0;

    // ---------------- memory and statistics ----------------
    logic [7:0] mem [0:255];
    logic [7:0] ptr = 8'h00;
    int n_start = 0, n_stop = 0, n_addr_ack = 0, n_addr_nack = 0;
    int n_wr_bytes = 0, n_rd_bytes = 0, n_data_nack = 0, n_master_nack = 0, n_stretch = 0;

    typedef enum int {PH_IDLE, PH_ADDR, PH_PTR, PH_WDATA, PH_RDATA, PH_IGNORE} ph_e;
    ph_e        ph = PH_IDLE;
    ph_e        ph_next = PH_IDLE;   // phase after the current 9th bit
    int         bitcnt = 0;          // bit index inside the 9-bit frame
    bit         skip_fall = 1'b0;    // next SCL fall terminates START/Sr
    logic [7:0] sh;                  // receive shift register
    logic [7:0] tx;                  // byte being transmitted
    bit         mack;                // master ACK sampled in the 9th bit
    int         wr_count = 0;        // data bytes in the current write

    initial begin
        scl_oe = 1'b0;
        sda_oe = 1'b0;
        for (int i = 0; i < 256; i++) mem[i] = 8'(i ^ 8'hA5);
    end

    // ---------------- input spike filter ----------------
    // Event driven (no sampling clock, no fork): after a change, the new
    // level is adopted once the input has been stable for spike_ns.
    logic    scl_q = 1'b1, sda_q = 1'b1;
    logic    scl_pend = 1'b1, sda_pend = 1'b1;
    realtime scl_tchg = 0, sda_tchg = 0;
    event    scl_ev, sda_ev;

    always @(scl_i) begin
        scl_tchg = $realtime;
        scl_pend = (scl_i !== 1'b0);
        -> scl_ev;
    end
    always begin
        @(scl_ev);
        if (spike_ns > 0) begin
            #(spike_ns);
            while ($realtime - scl_tchg < spike_ns) #(spike_ns - ($realtime - scl_tchg));
        end
        scl_q = scl_pend;
    end

    always @(sda_i) begin
        sda_tchg = $realtime;
        sda_pend = (sda_i !== 1'b0);
        -> sda_ev;
    end
    always begin
        @(sda_ev);
        if (spike_ns > 0) begin
            #(spike_ns);
            while ($realtime - sda_tchg < spike_ns) #(spike_ns - ($realtime - sda_tchg));
        end
        sda_q = sda_pend;
    end

    // ---------------- helpers ----------------
    // SDA/SCL changes are scheduled with delayed non-blocking assignments
    // (no fork/join_none, which some simulators mishandle in this context).
    // All drives happen t_hd_ns after an SCL fall, i.e. long before the next
    // SCL rise or any START/STOP, so they never need to be cancelled.
    task automatic drive_sda(input logic v);          // v = bus value to present
        sda_oe <= #(t_hd_ns) ~v;
    endtask

    task automatic maybe_stretch(input bit byte_end);
        if (stretch_ns > 0 && (stretch_mode == 2 || (stretch_mode == 1 && byte_end))) begin
            n_stretch++;
            scl_oe <= #1 1'b1;
            scl_oe <= #(stretch_ns + 1) 1'b0;
        end
    endtask

    // Return to idle and release the lines (waits out any scheduled change)
    task automatic reset_model();
        ph = PH_IDLE; ph_next = PH_IDLE;
        bitcnt = 0; skip_fall = 1'b0;
        #(t_hd_ns + stretch_ns + 2);
        sda_oe = 1'b0; scl_oe = 1'b0;
        ph = PH_IDLE;
    endtask

    // ---------------- START / STOP (filtered levels) ----------------
    logic sda_last = 1'b1;
    always @(sda_q) begin
        if (scl_q === 1'b1 && sda_last === 1'b1 && sda_q === 1'b0) begin
            n_start++;
            sda_oe    = 1'b0;
            ph        = PH_ADDR;
            bitcnt    = 0;
            skip_fall = 1'b1;
            wr_count  = 0;
            if (verbose) $display("[%0t] SLAVE: START", $time);
        end else if (scl_q === 1'b1 && sda_last === 1'b0 && sda_q === 1'b1) begin
            n_stop++;
            sda_oe = 1'b0;
            ph     = PH_IDLE;
            if (verbose) $display("[%0t] SLAVE: STOP", $time);
        end
        sda_last = sda_q;
    end

    // ---------------- sampling on SCL rising edge ----------------
    always @(posedge scl_q) begin
        if (ph == PH_ADDR || ph == PH_PTR || ph == PH_WDATA) begin
            if (bitcnt < 8) sh = {sh[6:0], sda_q};
        end else if (ph == PH_RDATA && bitcnt == 8) begin
            mack = (sda_q == 1'b0);
        end
    end

    // ---------------- actions on SCL falling edge ----------------
    always @(negedge scl_q) begin
        if (ph == PH_IDLE || ph == PH_IGNORE) begin
            // not addressed: nothing to do
        end else if (skip_fall) begin
            skip_fall = 1'b0;                              // end of START/Sr
        end else if (bitcnt < 7) begin
            bitcnt++;
            if (ph == PH_RDATA) drive_sda(tx[7 - bitcnt]);
            maybe_stretch(1'b0);
        end else if (bitcnt == 7) begin
            // end of the 8th bit: the 9th (ACK) bit follows
            bitcnt = 8;
            case (ph)
                PH_ADDR: begin
                    if (enable && sh[7:1] == addr7 && !nack_addr) begin
                        n_addr_ack++;
                        drive_sda(1'b0);
                        if (sh[0]) ph_next = PH_RDATA;
                        else       ph_next = PH_PTR;
                        if (verbose) $display("[%0t] SLAVE: addr 0x%02h %s ACK", $time, sh[7:1], sh[0] ? "R" : "W");
                    end else begin
                        if (enable && sh[7:1] == addr7) n_addr_nack++;
                        ph_next = PH_IGNORE;
                    end
                end
                PH_PTR: begin
                    ptr = sh;
                    drive_sda(1'b0);
                    ph_next = PH_WDATA;
                end
                PH_WDATA: begin
                    wr_count++;
                    if (nack_after > 0 && wr_count >= nack_after) begin
                        n_data_nack++;
                        ph_next = PH_IGNORE;               // byte not stored
                    end else begin
                        mem[ptr] = sh;
                        ptr++;
                        n_wr_bytes++;
                        drive_sda(1'b0);
                        ph_next = PH_WDATA;
                    end
                end
                PH_RDATA: begin
                    drive_sda(1'b1);                       // release for master ACK/NACK
                    ph_next = PH_RDATA;
                end
                default: ;
            endcase
            maybe_stretch(1'b0);
        end else begin
            // end of the 9th bit
            bitcnt = 0;
            if (ph == PH_RDATA) begin
                n_rd_bytes++;
                ptr++;
                if (mack) begin
                    tx = mem[ptr];
                    drive_sda(tx[7]);
                end else begin
                    n_master_nack++;
                    drive_sda(1'b1);
                    ph_next = PH_IGNORE;
                end
            end else if (ph_next == PH_RDATA) begin
                tx = mem[ptr];                             // first byte of a read
                drive_sda(tx[7]);
            end else begin
                drive_sda(1'b1);                           // end of our ACK
            end
            ph = ph_next;
            if (ph != PH_IGNORE) maybe_stretch(1'b1);
        end
    end
endmodule
