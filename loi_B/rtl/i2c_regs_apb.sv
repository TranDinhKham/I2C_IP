// ============================================================================
// Module      : i2c_regs_apb
// Description : AMBA APB3 slave interface (8-bit data, zero wait states) with
//               the register file of the I2C master and the interrupt logic.
//               Register map (offsets, PADDR[4:2] decoded, PADDR[1:0] ignored):
//                 0x00 PRER_LO  RW  prescaler [7:0]   (writable only if EN=0)
//                 0x04 PRER_HI  RW  prescaler [15:8]  (writable only if EN=0)
//                 0x08 CTRL     RW  [7] EN, [6] IEN
//                 0x0C TXR (W) / RXR (R)
//                 0x10 CMD (W): [7] STA [6] STO [5] RD [4] WR [3] ACK [0] IACK
//                      STATUS (R): [7] RxACK [6] BUSY [5] AL [1] TIP [0] IF
//                 0x14..0x1C unmapped: read 0, writes ignored
//               Command acceptance (spec 7.1/7.2): EN=1, TIP=0 and a valid
//               combination: [STA]WR[STO] (STA needed unless owner),
//               RD[STO] (owner), STO alone (owner). Everything else is
//               ignored. IACK always clears IF (a same-cycle set wins).
//               A4: a command with STA accepted while BUSY=1 and owner=0
//               ends at once with AL=1, IF=1; TIP never rises, no 'go'.
// Clock/reset : PCLK, async active-low PRESETn.
// Parameters  : PRER_RST - reset value of the prescaler
// Ports       : APB3 slave signals, irq, and the core-side interface:
//               ctrl_en, prer                     - to bit/byte controllers
//               go, cmd_sta/sto/rd/wr/ack, cmd_txd - accepted command (go = 1 cycle)
//               done, al_evt                      - completion / arbitration lost
//               rxack_in, rxd_in                  - results committed on done
//               busy_in, owner_in                 - bus state from bit_ctrl
// ============================================================================
`timescale 1ns/1ps
module i2c_regs_apb #(
    parameter logic [15:0] PRER_RST = 16'd199
) (
    input  logic        PCLK,
    input  logic        PRESETn,
    input  logic        PSEL,
    input  logic        PENABLE,
    input  logic        PWRITE,
    input  logic [4:0]  PADDR,
    input  logic [7:0]  PWDATA,
    output logic [7:0]  PRDATA,
    output logic        PREADY,
    output logic        PSLVERR,
    output logic        irq,
    // core side
    output logic        ctrl_en,
    output logic [15:0] prer,
    output logic        go,
    output logic        cmd_sta,
    output logic        cmd_sto,
    output logic        cmd_rd,
    output logic        cmd_wr,
    output logic        cmd_ack,
    output logic [7:0]  cmd_txd,
    input  logic        done,
    input  logic        al_evt,
    input  logic        rxack_in,
    input  logic [7:0]  rxd_in,
    input  logic        busy_in,
    input  logic        owner_in
);

    localparam logic [2:0] A_PRER_LO = 3'd0;
    localparam logic [2:0] A_PRER_HI = 3'd1;
    localparam logic [2:0] A_CTRL    = 3'd2;
    localparam logic [2:0] A_DATA    = 3'd3;   // TXR (W) / RXR (R)
    localparam logic [2:0] A_CMD     = 3'd4;   // CMD (W) / STATUS (R)

    logic [2:0] aidx;
    logic       wr_en;
    logic       ctrl_ien;
    logic [7:0] txr, rxr;
    logic       st_rxack, st_al, st_tip, st_if;

    assign aidx    = PADDR[4:2];
    assign wr_en   = PSEL & PENABLE & PWRITE;
    assign PREADY  = 1'b1;
    assign PSLVERR = 1'b0;

    // ------------------------------------------------------------------
    // Command decode
    // ------------------------------------------------------------------
    logic w_sta, w_sto, w_rd, w_wr, w_ack, w_iack;
    logic cmd_wr_acc, cmd_req, cmd_valid_combo, accept, iack, a4_lost, start_go;

    assign w_sta  = PWDATA[7];
    assign w_sto  = PWDATA[6];
    assign w_rd   = PWDATA[5];
    assign w_wr   = PWDATA[4];
    assign w_ack  = PWDATA[3];
    assign w_iack = PWDATA[0];

    assign cmd_wr_acc      = wr_en & (aidx == A_CMD);
    assign cmd_req         = w_sta | w_sto | w_rd | w_wr;
    assign cmd_valid_combo = ( w_wr & ~w_rd & (w_sta | owner_in))              // [STA]WR[STO]
                           | ( w_rd & ~w_wr & ~w_sta & owner_in)               // RD[STO]
                           | ( w_sto & ~w_sta & ~w_rd & ~w_wr & owner_in);     // STO only
    assign accept          = cmd_wr_acc & cmd_req & ctrl_en & ~st_tip & cmd_valid_combo;
    assign iack            = cmd_wr_acc & w_iack;
    assign a4_lost         = accept & w_sta & ~owner_in & busy_in;   // A4 at acceptance
    assign start_go        = accept & ~a4_lost;

    // completion / arbitration-lost events gated by EN (aborted commands)
    logic done_c, al_c;
    assign done_c = done   & ctrl_en;
    assign al_c   = al_evt & ctrl_en;

    // PADDR[1:0] are intentionally not decoded (word-aligned registers)
    logic unused_paddr;
    assign unused_paddr = ^PADDR[1:0];

    // ------------------------------------------------------------------
    // Registers
    // ------------------------------------------------------------------
    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            prer     <= PRER_RST;
            ctrl_en  <= 1'b0;
            ctrl_ien <= 1'b0;
            txr      <= 8'h00;
            rxr      <= 8'h00;
            st_rxack <= 1'b0;
            st_al    <= 1'b0;
            st_tip   <= 1'b0;
            st_if    <= 1'b0;
            go       <= 1'b0;
            cmd_sta  <= 1'b0;
            cmd_sto  <= 1'b0;
            cmd_rd   <= 1'b0;
            cmd_wr   <= 1'b0;
            cmd_ack  <= 1'b0;
            cmd_txd  <= 8'h00;
        end else begin
            // ---- APB writes ----
            if (wr_en && (aidx == A_PRER_LO) && !ctrl_en) prer[7:0]  <= PWDATA;
            if (wr_en && (aidx == A_PRER_HI) && !ctrl_en) prer[15:8] <= PWDATA;
            if (wr_en && (aidx == A_CTRL)) begin
                ctrl_en  <= PWDATA[7];
                ctrl_ien <= PWDATA[6];
            end
            if (wr_en && (aidx == A_DATA)) txr <= PWDATA;

            // ---- command acceptance ----
            go <= start_go;
            if (start_go) begin
                cmd_sta <= w_sta;
                cmd_sto <= w_sto;
                cmd_rd  <= w_rd;
                cmd_wr  <= w_wr;
                cmd_ack <= w_ack;
                cmd_txd <= txr;
            end

            // ---- status flags ----
            // Completion / AL events are committed only while EN = 1: an
            // event that reaches the registers after the EN-clear edge
            // belongs to an aborted command (spec 7.4, 7.6).
            if (start_go)                        st_tip <= 1'b1;
            else if (done || al_evt || !ctrl_en) st_tip <= 1'b0;

            if (al_c || a4_lost) st_al <= 1'b1;           // set wins
            else if (accept)     st_al <= 1'b0;

            if (done_c || al_c || a4_lost) st_if <= 1'b1; // set wins
            else if (iack)                 st_if <= 1'b0;

            if (done_c && cmd_wr) st_rxack <= rxack_in;   // committed on normal completion
            if (done_c && cmd_rd) rxr      <= rxd_in;
        end
    end

    // ------------------------------------------------------------------
    // Read mux (combinational, no read side effects)
    // ------------------------------------------------------------------
    logic [7:0] prer_lo, prer_hi;
    assign prer_lo = prer[7:0];
    assign prer_hi = prer[15:8];

    always_comb begin
        PRDATA = 8'h00;
        if (PSEL && !PWRITE) begin
            case (aidx)
                A_PRER_LO: PRDATA = prer_lo;
                A_PRER_HI: PRDATA = prer_hi;
                A_CTRL:    PRDATA = {ctrl_en, ctrl_ien, 6'b0};
                A_DATA:    PRDATA = rxr;
                A_CMD:     PRDATA = {st_rxack, busy_in, st_al, 3'b0, st_tip, st_if};
                default:   PRDATA = 8'h00;
            endcase
        end
    end

    assign irq = st_if & ctrl_ien;

endmodule
