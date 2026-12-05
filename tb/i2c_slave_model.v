// ============================================================================
// i2c_slave_model.v - Behavioural I2C slave for simulation (NOT synthesizable)
//
// Works like a small EEPROM / sensor with 256 registers:
//   write : S | ADDR+W | A | reg | A | data | A | ... | P     (mem[reg] = data)
//   read  : S | ADDR+W | A | reg | A | Sr | ADDR+R | A | mem[reg] | NACK | P
// Answers (ACK) only its own address. Optional clock stretching: after every
// ACK bit it keeps SCL low for stretch_ns nanoseconds.
// ============================================================================
`timescale 1ns/1ps
module i2c_slave_model #(
    parameter [6:0] ADDR    = 7'h50,
    parameter       HOLD_NS = 300       // SDA changes this long after SCL falls
)(
    inout wire scl,
    inout wire sda
);
    // open-drain outputs
    reg scl_low = 1'b0;
    reg sda_low = 1'b0;
    assign scl = scl_low ? 1'b0 : 1'bz;
    assign sda = sda_low ? 1'b0 : 1'bz;

    reg [7:0] mem [0:255];
    integer   stretch_ns = 0;            // set by the testbench (0 = no stretching)

    localparam IDLE = 0, GET_ADDR = 1, GET_REG = 2, GET_DATA = 3, SEND_DATA = 4, IGNORE = 5;
    integer   st     = IDLE;
    integer   bitcnt = 0;                // bit currently on the bus: 0..7 data, 8 = ACK
    reg [7:0] shreg;                     // received bits
    reg [7:0] ptr    = 8'd0;             // register pointer
    reg [7:0] tx     = 8'd0;             // byte being sent
    reg       is_read = 1'b0;
    reg       master_nack = 1'b0;

    integer i;
    initial for (i = 0; i < 256; i = i + 1) mem[i] = i ^ 8'hA5;

    // START or repeated START: SDA falls while SCL is high
    always @(negedge sda) if (scl === 1'b1) begin
        st = GET_ADDR; bitcnt = -1; sda_low = 1'b0;   // -1: the SCL fall right after START is not a bit
    end

    // STOP: SDA rises while SCL is high
    always @(posedge sda) if (scl === 1'b1) begin
        st = IDLE; sda_low = 1'b0;
    end

    // Sample on the rising edge of SCL
    always @(posedge scl) begin
        if (st != IDLE && st != IGNORE) begin
            if (bitcnt < 8)            shreg = {shreg[6:0], (sda === 1'b0) ? 1'b0 : 1'b1};
            else if (st == SEND_DATA)  master_nack = (sda !== 1'b0);   // master ACK/NACK
        end
    end

    // Drive on the falling edge of SCL (after a small hold time)
    always @(negedge scl) begin
        if (st != IDLE && st != IGNORE) begin
            #(HOLD_NS);
            if (bitcnt < 7) begin                    // next data bit
                bitcnt = bitcnt + 1;
                if (st == SEND_DATA) sda_low = ~tx[7 - bitcnt];
            end else if (bitcnt == 7) begin          // 8 bits done -> ACK bit
                bitcnt = 8;
                case (st)
                    GET_ADDR:  if (shreg[7:1] == ADDR) begin
                                   is_read = shreg[0];
                                   sda_low = 1'b1;               // ACK
                               end else begin
                                   st = IGNORE;                  // not my address: NACK
                               end
                    GET_REG:   begin ptr = shreg; sda_low = 1'b1; end
                    GET_DATA:  begin mem[ptr] = shreg; ptr = ptr + 8'd1; sda_low = 1'b1; end
                    SEND_DATA: sda_low = 1'b0;                   // let the master answer
                endcase
            end else begin                           // ACK bit done
                bitcnt  = 0;
                sda_low = 1'b0;
                case (st)
                    GET_ADDR:  st = is_read ? SEND_DATA : GET_REG;
                    GET_REG:   st = GET_DATA;
                    SEND_DATA: if (master_nack) st = IGNORE;     // master ended the read
                endcase
                if (stretch_ns > 0) begin                // clock stretching
                    scl_low = 1'b1;
                    #(stretch_ns);
                end
                if (st == SEND_DATA) begin               // put the first bit of the next byte
                    tx      = mem[ptr];
                    ptr     = ptr + 8'd1;
                    sda_low = ~tx[7];
                end
                if (stretch_ns > 0) begin                // data setup time, then release SCL
                    #(HOLD_NS);
                    scl_low = 1'b0;
                end
            end
        end
    end
endmodule
