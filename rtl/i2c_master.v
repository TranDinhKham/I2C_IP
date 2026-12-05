// ============================================================================
// i2c_master.v - Simple I2C master: write or read ONE register of a slave
//
//   WRITE : S | dev_addr+W | A | reg_addr | A | wdata | A | P
//   READ  : S | dev_addr+W | A | reg_addr | A | Sr | dev_addr+R | A | rdata | NACK | P
//           (S = START, Sr = repeated START, P = STOP, A = ACK from the slave)
//
// Every data bit is split into 4 quarters (phases), QUARTER clocks each:
//
//          ph0     ph1     ph2     ph3
//   SCL  ______/‾‾‾‾‾‾‾‾‾‾‾‾‾‾\_______      ph0: SDA gets the new bit (SCL low)
//   SDA  X=====================            ph1: release SCL, wait until it is high
//                     ^ sample SDA          ph2: SCL high
//                                           ph3: pull SCL low again
//
// Improvements over a basic "textbook" I2C master:
//   1. Register read with repeated START (not only write)
//   2. Clock stretching: in ph1 the counter waits until SCL is really high
//   3. 2-flip-flop synchronizer on the SCL/SDA inputs
//   4. Bus speed set by parameters (CLK_FREQ, I2C_FREQ)
//
// Bug injection for the testbench demo (compile with -D...):
//   BUG_LSB_FIRST  : send bits LSB first          -> caught by the write test
//   BUG_NO_STRETCH : ignore clock stretching      -> caught by the stretch test
// ============================================================================
module i2c_master #(
    parameter integer CLK_FREQ = 100_000_000,   // system clock (Hz)
    parameter integer I2C_FREQ = 100_000        // target SCL frequency (Hz)
)(
    input  wire       clk,
    input  wire       rst_n,      // asynchronous reset, active low
    // ---------------- user interface ----------------
    input  wire       start,      // 1-clock pulse: start a transaction (ignored while busy)
    input  wire       rw,         // 0 = write, 1 = read
    input  wire [6:0] dev_addr,   // 7-bit slave address
    input  wire [7:0] reg_addr,   // register address inside the slave
    input  wire [7:0] wdata,      // byte to write
    output reg  [7:0] rdata,      // byte read (valid when done = 1 and rw = 1)
    output wire       busy,       // 1 while a transaction is running
    output reg        done,       // 1-clock pulse at the end of a transaction
    output reg        nack,       // 1 = the slave did not answer (valid with done)
    // ---------------- I2C bus (open-drain, external pull-ups) ----------------
    inout  wire       scl,
    inout  wire       sda
);

    // Clocks per quarter bit. Rounded up so SCL is never faster than I2C_FREQ.
    // 100 MHz / (4 * 100 kHz) = 250 clocks. Must be >= 4.
    localparam integer QUARTER = (CLK_FREQ + 4*I2C_FREQ - 1) / (4*I2C_FREQ);

    // ------------------------------------------------------------------------
    // FSM states: one state per field of the transaction
    // ------------------------------------------------------------------------
    localparam [3:0] S_IDLE   = 4'd0,
                     S_START  = 4'd1,   // START condition
                     S_ADDR_W = 4'd2,   // send dev_addr + W, read ACK
                     S_REG    = 4'd3,   // send reg_addr,     read ACK
                     S_WDATA  = 4'd4,   // send wdata,        read ACK   (write only)
                     S_RSTART = 4'd5,   // repeated START                (read only)
                     S_ADDR_R = 4'd6,   // send dev_addr + R, read ACK   (read only)
                     S_RDATA  = 4'd7,   // receive 8 bits, send NACK     (read only)
                     S_STOP   = 4'd8;   // STOP condition

    // ------------------------------------------------------------------------
    // 1) Open-drain outputs: we only pull a line LOW or RELEASE it, never drive 1
    // ------------------------------------------------------------------------
    reg scl_low, sda_low;                    // 1 = pull low, 0 = release
    assign scl = scl_low ? 1'b0 : 1'bz;
    assign sda = sda_low ? 1'b0 : 1'bz;

    // ------------------------------------------------------------------------
    // 2) Input synchronizer (2 flip-flops) against metastability
    // ------------------------------------------------------------------------
    reg [1:0] scl_sync, sda_sync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scl_sync <= 2'b11;
            sda_sync <= 2'b11;
        end else begin
            scl_sync <= {scl_sync[0], scl};
            sda_sync <= {sda_sync[0], sda};
        end
    end
    wire scl_in = scl_sync[1];
    wire sda_in = sda_sync[1];

    // ------------------------------------------------------------------------
    // 3) Registers
    // ------------------------------------------------------------------------
    reg [3:0]  state;
    reg [2:0]  ph;           // phase inside the current bit / START / STOP
    reg [3:0]  bit_idx;      // 0..7 = data bits (MSB first), 8 = ACK bit
    reg [15:0] cnt;          // clock counter inside one phase
    reg [7:0]  tx_byte;      // byte being sent
    reg [7:0]  rx_byte;      // byte being received
    reg        sda_sample;   // SDA sampled in the middle of SCL high
    reg        rw_r;         // copies of the inputs, taken at start
    reg [6:0]  dev_r;
    reg [7:0]  reg_r, wdata_r;

    assign busy = (state != S_IDLE);

    // START/Sr has 6 phases, a data bit and STOP have 4
    wire [2:0] last_ph = (state == S_START || state == S_RSTART) ? 3'd5 : 3'd3;

    // ------------------------------------------------------------------------
    // 4) Phase timer with clock stretching
    //    In ph1 SCL is released. A slave may keep it low (clock stretching),
    //    so the counter does not run until SCL is really seen high.
    // ------------------------------------------------------------------------
`ifdef BUG_NO_STRETCH
    wire wait_scl = 1'b0;                                       // BUG: never look at SCL
`else
    wire wait_scl = (state != S_IDLE) && (ph == 3'd1) && !scl_in;
`endif
    localparam integer CNT_LAST = QUARTER - 1;
    wire ph_end = (cnt == CNT_LAST[15:0]) && !wait_scl;         // last clock of a phase

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)                                      cnt <= 16'd0;
        else if (state == S_IDLE || wait_scl || ph_end)  cnt <= 16'd0;
        else                                             cnt <= cnt + 16'd1;
    end

    // Bit to send: I2C sends the MSB first
`ifdef BUG_LSB_FIRST
    wire tx_bit = tx_byte[bit_idx[2:0]];                        // BUG: LSB first
`else
    wire tx_bit = tx_byte[3'd7 - bit_idx[2:0]];
`endif

    // ------------------------------------------------------------------------
    // 5) What SCL/SDA should be in each state and phase (1 = pull low)
    // ------------------------------------------------------------------------
    reg scl_low_d, sda_low_d;
    always @(*) begin
        scl_low_d = 1'b0;
        sda_low_d = 1'b0;
        case (state)
            S_IDLE: ;                                       // bus released
            S_START, S_RSTART:
                case (ph)
                    3'd0:       begin scl_low_d = (state == S_RSTART); sda_low_d = 1'b0; end // release SDA
                    3'd1, 3'd2: begin scl_low_d = 1'b0; sda_low_d = 1'b0; end // both high (setup)
                    3'd3, 3'd4: begin scl_low_d = 1'b0; sda_low_d = 1'b1; end // SDA falls, SCL high = START
                    default:    begin scl_low_d = 1'b1; sda_low_d = 1'b1; end // ph5: SCL low
                endcase
            S_STOP:
                case (ph)
                    3'd0:       begin scl_low_d = 1'b1; sda_low_d = 1'b1; end // SDA low while SCL low
                    3'd1, 3'd2: begin scl_low_d = 1'b0; sda_low_d = 1'b1; end // SCL high (setup)
                    default:    begin scl_low_d = 1'b0; sda_low_d = 1'b0; end // SDA rises, SCL high = STOP
                endcase
            default: begin                                  // the 5 byte states
                scl_low_d = (ph == 3'd0) || (ph == 3'd3);   // SCL low in ph0 and ph3
                if (state == S_RDATA || bit_idx == 4'd8)
                    sda_low_d = 1'b0;   // release: slave sends data/ACK, or master sends NACK
                else
                    sda_low_d = ~tx_bit;
            end
        endcase
    end

    // Registered outputs: no glitches on the bus
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scl_low <= 1'b0;
            sda_low <= 1'b0;
        end else begin
            scl_low <= scl_low_d;
            sda_low <= sda_low_d;
        end
    end

    // ------------------------------------------------------------------------
    // 6) Main FSM: moves to the next phase / bit / state at the end of a phase
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= S_IDLE;
            ph         <= 3'd0;
            bit_idx    <= 4'd0;
            tx_byte    <= 8'd0;
            rx_byte    <= 8'd0;
            sda_sample <= 1'b1;
            rw_r       <= 1'b0;
            dev_r      <= 7'd0;
            reg_r      <= 8'd0;
            wdata_r    <= 8'd0;
            rdata      <= 8'd0;
            done       <= 1'b0;
            nack       <= 1'b0;
        end else begin
            done <= 1'b0;

            if (state == S_IDLE) begin
                if (start) begin                    // take a copy of the request
                    rw_r    <= rw;
                    dev_r   <= dev_addr;
                    reg_r   <= reg_addr;
                    wdata_r <= wdata;
                    nack    <= 1'b0;
                    ph      <= 3'd0;
                    state   <= S_START;
                end
            end else if (ph_end) begin
                if (ph == 3'd1)
                    sda_sample <= sda_in;           // middle of SCL high

                if (ph != last_ph) begin
                    ph <= ph + 3'd1;                // next phase
                end else begin
                    ph <= 3'd0;
                    case (state)
                        S_START:  begin state <= S_ADDR_W; tx_byte <= {dev_r, 1'b0}; bit_idx <= 4'd0; end
                        S_RSTART: begin state <= S_ADDR_R; tx_byte <= {dev_r, 1'b1}; bit_idx <= 4'd0; end
                        S_STOP:   begin state <= S_IDLE;   done <= 1'b1; end

                        default: begin              // end of one bit in a byte state
                            if (bit_idx != 4'd8) begin
                                bit_idx <= bit_idx + 4'd1;
                                if (state == S_RDATA)
                                    rx_byte <= {rx_byte[6:0], sda_sample};
                            end else begin          // end of the ACK bit
                                bit_idx <= 4'd0;
                                if (state == S_RDATA) begin
                                    rdata <= rx_byte;
                                    state <= S_STOP;
                                end else if (sda_sample) begin
                                    nack  <= 1'b1;  // SDA high in the ACK bit = NACK
                                    state <= S_STOP;
                                end else begin
                                    case (state)
                                        S_ADDR_W: begin state <= S_REG; tx_byte <= reg_r; end
                                        S_REG:    if (rw_r) state <= S_RSTART;
                                                  else begin state <= S_WDATA; tx_byte <= wdata_r; end
                                        S_WDATA:  state <= S_STOP;
                                        S_ADDR_R: state <= S_RDATA;
                                        default:  state <= S_STOP;
                                    endcase
                                end
                            end
                        end
                    endcase
                end
            end
        end
    end

endmodule
