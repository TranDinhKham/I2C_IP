//==============================================================================
// File      : i2c_master.v
// Mo ta     : Loi IP I2C Master (single master), dia chi 7-bit
//             - Tao dieu kien START / STOP / repeated START
//             - Ghi/doc nhieu byte (1..255 byte moi giao dich)
//             - Che do truy cap thanh ghi (use_reg = 1):
//                 Ghi: S | ADDR+W | A | REG | A | D0 | A | ... | Dn | A | P
//                 Doc: S | ADDR+W | A | REG | A | Sr | ADDR+R | A | D0 | A | ... | Dn | NA | P
//             - Che do truc tiep (use_reg = 0):
//                 Ghi: S | ADDR+W | A | D0 | A | ... | P
//                 Doc: S | ADDR+R | A | D0 | A | ... | Dn | NA | P
//             - Bao loi khi slave khong tra ACK (ack_err = 1) va dung giao dich
//             - Ho tro clock stretching (slave giu SCL o muc thap)
//   (S = START, Sr = repeated START, P = STOP, A = ACK, NA = NACK)
//
// Ghi chu   : Chan SCL/SDA duoc tach thanh _i (doc ve) va _oe (keo xuong 0).
//             Cong 3 trang thai (open-drain) dat o module top:
//                 assign sda = sda_oe ? 1'b0 : 1'bz;
//
// Cach dua du lieu ghi nhieu byte:
//   - Truoc khi start: dat byte dau tien len wdata (IP chot ngay luc start).
//   - IP co 1 thanh ghi dem (wbuf_r). Moi khi IP chot wdata vao wbuf_r,
//     wdata_taken = 1 trong 1 chu ky clk -> dat byte ke tiep len wdata.
//     Thoi gian de chuan bi byte moi ~ 1 byte I2C (90 us @100kHz).
// Cach nhan du lieu doc nhieu byte:
//   - Moi byte doc xong: rdata cap nhat va rdata_valid = 1 trong 1 chu ky clk.
//==============================================================================
`timescale 1ns/1ps
module i2c_master #(
    parameter integer SYS_CLK_HZ = 100_000_000, // positive signed 32-bit Hz
    parameter integer I2C_HZ     = 100_000      // nominal SCL, Standard-mode
)(
    input  wire       clk,
    input  wire       rst_n,          // reset tich cuc muc thap

    // ---- giao tiep phia he thong ----
    input  wire       start,          // xung bat dau giao dich (chi nhan khi !busy)
    input  wire       rw,             // 0: ghi, 1: doc
    input  wire [6:0] slave_addr,     // dia chi slave 7-bit
    input  wire       use_reg,        // 1: gui dia chi thanh ghi truoc du lieu
    input  wire [7:0] reg_addr,       // dia chi thanh ghi (khi use_reg = 1)
    input  wire [7:0] nbytes,         // so byte du lieu (0 duoc hieu la 1)
    input  wire [7:0] wdata,          // byte can ghi
    output reg        wdata_taken,    // xung: IP da lay wdata, dua byte tiep theo
    output reg  [7:0] rdata,          // byte doc ve
    output reg        rdata_valid,    // xung: rdata vua co byte moi
    output wire       busy,           // 1: dang thuc hien giao dich
    output reg        done,           // xung 1 chu ky clk khi giao dich ket thuc
    output reg        ack_err,        // 1: slave tra NACK (giu den lan start tiep)

    // ---- chan I2C ----
    input  wire       scl_i,
    output wire       scl_oe,         // 1: keo SCL xuong 0, 0: tha (pull-up keo len 1)
    input  wire       sda_i,
    output wire       sda_oe          // 1: keo SDA xuong 0, 0: tha
);

    //--------------------------------------------------------------------------
    // Moi chu ky SCL duoc chia thanh 4 phan tu (quarter): Q0..Q3
    //   Q0, Q3 : SCL = 0  (SDA chi duoc doi o cuoi Q3 - giua muc thap)
    //   Q1, Q2 : SCL = 1  (lay mau SDA o cuoi Q1 - giua muc cao)
    //--------------------------------------------------------------------------
    // Avoid the product 4*I2C_HZ, which can overflow. For positive
    // integers floor(floor(SYS/I2C)/4) == floor(SYS/(4*I2C)). Guard zero first.
    localparam integer QDIV = (I2C_HZ > 0) ? (SYS_CLK_HZ / I2C_HZ) / 4 : 0;
    generate
        if (SYS_CLK_HZ <= 0 || I2C_HZ <= 0 || QDIV < 1) begin : g_invalid_parameters
            initial $fatal(1, "I2C_CONFIG_REJECTED: positive SYS_CLK_HZ/I2C_HZ and QDIV >= 1 required");
        end
    endgenerate
    // Do rong bo dem chia tan tu tinh theo QDIV (250 -> 8 bit) de tiet kiem FF
    localparam integer DIV_W = (QDIV > 1) ? $clog2(QDIV) : 1;
    // Gia tri cuoi cua bo dem, cung do rong voi div_cnt (tranh so sanh 32 bit)
    localparam integer         QDIV_M1   = QDIV - 1;
    localparam [DIV_W-1:0]     QDIV_LAST = QDIV_M1[DIV_W-1:0];

    // Cac trang thai cua FSM
    localparam [3:0] S_IDLE      = 4'd0,
                     S_START     = 4'd1,
                     S_ADDR      = 4'd2,
                     S_ADDR_ACK  = 4'd3,
                     S_WRITE     = 4'd4,
                     S_WRITE_ACK = 4'd5,
                     S_READ      = 4'd6,
                     S_READ_ACK  = 4'd7,
                     S_STOP      = 4'd8,
                     S_RESTART   = 4'd9;

    reg [3:0]  state;
    reg [1:0]  phase;          // quarter hien tai trong 1 bit
    reg [2:0]  bit_cnt;        // dem bit 7 -> 0
    reg [7:0]  shreg;          // thanh ghi dich
    reg [7:0]  byte_cnt;       // so byte du lieu con lai (ke ca byte dang xu ly)
    reg [6:0]  addr_r;         // luu lai cac tham so khi bat dau
    reg        rw_r;
    reg [7:0]  reg_r;
    reg        reg_phase;      // 1: byte dang gui la dia chi thanh ghi
    reg [7:0]  wbuf_r;         // thanh ghi dem du lieu ghi
    reg        scl_oe_r, sda_oe_r;
    reg [DIV_W-1:0] div_cnt;

    assign scl_oe = scl_oe_r;
    assign sda_oe = sda_oe_r;
    assign busy   = (state != S_IDLE);

    wire last_byte = (byte_cnt == 8'd1);

    //--------------------------------------------------------------------------
    // Dong bo tin hieu vao (2 flip-flop) de tranh metastability
    //--------------------------------------------------------------------------
    reg [1:0] scl_sync, sda_sync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scl_sync <= 2'b11;
            sda_sync <= 2'b11;
        end else begin
            scl_sync <= {scl_sync[0], scl_i};
            sda_sync <= {sda_sync[0], sda_i};
        end
    end
    wire scl_in = scl_sync[1];
    wire sda_in = sda_sync[1];

    //--------------------------------------------------------------------------
    // Bo chia tan so tao xung qtick (moi 1/4 chu ky SCL)
    // Clock stretching: master da tha SCL nhung SCL van = 0 -> slave dang giu,
    // dung bo dem lai cho den khi SCL len 1.
    //--------------------------------------------------------------------------
    wire stretch = (!scl_oe_r) && (!scl_in);
    // Gate the FSM tick as well as the counter: QDIV=1 has div_cnt==0 always.
    // Once synchronized SCL is high, resume the pending quarter/sample.
    wire qtick   = (div_cnt == QDIV_LAST) && !stretch;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            div_cnt <= {DIV_W{1'b0}};
        else if (state == S_IDLE || qtick)
            div_cnt <= {DIV_W{1'b0}};
        else if (!stretch)
            div_cnt <= div_cnt + 1'b1;
    end

    //--------------------------------------------------------------------------
    // FSM chinh. Moi hanh dong xay ra tai cuoi mot quarter (khi qtick = 1)
    //--------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= S_IDLE;
            phase       <= 2'd0;
            bit_cnt     <= 3'd7;
            shreg       <= 8'h00;
            byte_cnt    <= 8'd1;
            addr_r      <= 7'd0;
            rw_r        <= 1'b0;
            reg_r       <= 8'h00;
            reg_phase   <= 1'b0;
            wbuf_r      <= 8'h00;
            rdata       <= 8'h00;
            rdata_valid <= 1'b0;
            wdata_taken <= 1'b0;
            scl_oe_r    <= 1'b0;
            sda_oe_r    <= 1'b0;
            done        <= 1'b0;
            ack_err     <= 1'b0;
        end else begin
            done        <= 1'b0;
            rdata_valid <= 1'b0;
            wdata_taken <= 1'b0;

            if (state == S_IDLE) begin
                scl_oe_r <= 1'b0;              // bus ranh: tha ca 2 duong
                sda_oe_r <= 1'b0;
                phase    <= 2'd0;
                if (start) begin
                    addr_r    <= slave_addr;
                    rw_r      <= rw;
                    reg_r     <= reg_addr;
                    reg_phase <= use_reg;
                    byte_cnt  <= (nbytes == 8'd0) ? 8'd1 : nbytes;
                    // co thanh ghi -> byte dia chi dau tien luon la ghi (W)
                    shreg     <= {slave_addr, (use_reg ? 1'b0 : rw)};
                    if (!rw) begin                 // giao dich ghi: chot byte dau
                        wbuf_r      <= wdata;
                        wdata_taken <= 1'b1;
                    end
                    ack_err   <= 1'b0;
                    state     <= S_START;
                end
            end else if (qtick) begin
                phase <= phase + 2'd1;

                case (state)
                //------------------------------------------------------------
                // START: SDA 1->0 trong khi SCL = 1
                S_START: begin
                    case (phase)
                        2'd0: sda_oe_r <= 1'b1;            // SDA xuong -> START
                        2'd2: scl_oe_r <= 1'b1;            // SCL xuong
                        2'd3: begin                        // dat bit dau tien (MSB)
                            sda_oe_r <= ~shreg[7];
                            bit_cnt  <= 3'd7;
                            state    <= S_ADDR;
                        end
                        default: ;
                    endcase
                end

                //------------------------------------------------------------
                // Repeated START: dang o SCL = 0, SDA = 1 -> tha SCL len 1
                // roi chuyen sang S_START de tao canh xuong SDA
                S_RESTART: begin
                    case (phase)
                        2'd0: scl_oe_r <= 1'b0;            // SCL len
                        2'd3: state    <= S_START;
                        default: ;
                    endcase
                end

                //------------------------------------------------------------
                // Gui 8 bit (dia chi + R/W, dia chi thanh ghi, du lieu), MSB truoc
                S_ADDR, S_WRITE: begin
                    case (phase)
                        2'd0: scl_oe_r <= 1'b0;            // SCL len
                        2'd2: scl_oe_r <= 1'b1;            // SCL xuong
                        2'd3: begin
                            if (bit_cnt == 3'd0) begin
                                sda_oe_r <= 1'b0;          // tha SDA cho slave ACK
                                state    <= (state == S_ADDR) ? S_ADDR_ACK : S_WRITE_ACK;
                            end else begin
                                shreg    <= {shreg[6:0], 1'b0};
                                sda_oe_r <= ~shreg[6];     // bit ke tiep
                                bit_cnt  <= bit_cnt - 3'd1;
                            end
                        end
                        default: ;
                    endcase
                end

                //------------------------------------------------------------
                // Nhan ACK sau byte dia chi
                S_ADDR_ACK: begin
                    case (phase)
                        2'd0: scl_oe_r <= 1'b0;
                        2'd1: ack_err  <= sda_in;          // 0 = ACK, 1 = NACK
                        2'd2: scl_oe_r <= 1'b1;
                        2'd3: begin
                            bit_cnt <= 3'd7;
                            if (ack_err) begin             // khong co slave tra loi
                                sda_oe_r <= 1'b1;          // chuan bi STOP
                                state    <= S_STOP;
                            end else if (reg_phase) begin  // gui dia chi thanh ghi
                                shreg    <= reg_r;
                                sda_oe_r <= ~reg_r[7];
                                state    <= S_WRITE;
                            end else if (rw_r == 1'b0) begin   // byte du lieu dau
                                shreg    <= wbuf_r;
                                sda_oe_r <= ~wbuf_r[7];
                                if (!last_byte) begin          // con byte -> lay tiep
                                    wbuf_r      <= wdata;
                                    wdata_taken <= 1'b1;
                                end
                                state    <= S_WRITE;
                            end else begin
                                sda_oe_r <= 1'b0;          // tha SDA de slave gui data
                                state    <= S_READ;
                            end
                        end
                    endcase
                end

                //------------------------------------------------------------
                // Nhan ACK sau byte ghi (dia chi thanh ghi hoac du lieu)
                S_WRITE_ACK: begin
                    case (phase)
                        2'd0: scl_oe_r <= 1'b0;
                        2'd1: ack_err  <= sda_in;
                        2'd2: scl_oe_r <= 1'b1;
                        2'd3: begin
                            bit_cnt <= 3'd7;
                            if (ack_err) begin             // slave tu choi -> dung
                                sda_oe_r <= 1'b1;
                                state    <= S_STOP;
                            end else if (reg_phase) begin
                                reg_phase <= 1'b0;
                                if (rw_r) begin            // doc thanh ghi -> Sr
                                    shreg    <= {addr_r, 1'b1};
                                    sda_oe_r <= 1'b0;      // SDA = 1 truoc khi SCL len
                                    state    <= S_RESTART;
                                end else begin             // ghi thanh ghi -> byte du lieu dau
                                    shreg    <= wbuf_r;
                                    sda_oe_r <= ~wbuf_r[7];
                                    if (!last_byte) begin
                                        wbuf_r      <= wdata;
                                        wdata_taken <= 1'b1;
                                    end
                                    state    <= S_WRITE;
                                end
                            end else if (last_byte) begin
                                sda_oe_r <= 1'b1;
                                state    <= S_STOP;
                            end else begin                 // byte du lieu ke tiep
                                byte_cnt <= byte_cnt - 8'd1;
                                shreg    <= wbuf_r;
                                sda_oe_r <= ~wbuf_r[7];
                                if (byte_cnt > 8'd2) begin // sau byte nay van con byte
                                    wbuf_r      <= wdata;
                                    wdata_taken <= 1'b1;
                                end
                                state    <= S_WRITE;
                            end
                        end
                    endcase
                end

                //------------------------------------------------------------
                // Doc 8 bit tu slave
                S_READ: begin
                    case (phase)
                        2'd0: scl_oe_r <= 1'b0;
                        2'd1: shreg    <= {shreg[6:0], sda_in};   // lay mau
                        2'd2: scl_oe_r <= 1'b1;
                        2'd3: begin
                            if (bit_cnt == 3'd0) begin
                                rdata       <= shreg;
                                rdata_valid <= 1'b1;
                                // con byte -> ACK (keo SDA), byte cuoi -> NACK (tha)
                                sda_oe_r    <= ~last_byte;
                                state       <= S_READ_ACK;
                            end else begin
                                bit_cnt  <= bit_cnt - 3'd1;
                            end
                        end
                    endcase
                end

                //------------------------------------------------------------
                // Master gui ACK (con doc tiep) hoac NACK (byte cuoi)
                S_READ_ACK: begin
                    case (phase)
                        2'd0: scl_oe_r <= 1'b0;
                        2'd2: scl_oe_r <= 1'b1;
                        2'd3: begin
                            bit_cnt <= 3'd7;
                            if (last_byte) begin
                                sda_oe_r <= 1'b1;
                                state    <= S_STOP;
                            end else begin
                                byte_cnt <= byte_cnt - 8'd1;
                                sda_oe_r <= 1'b0;          // tha SDA cho slave
                                state    <= S_READ;
                            end
                        end
                        default: ;
                    endcase
                end

                //------------------------------------------------------------
                // STOP: SDA 0->1 trong khi SCL = 1
                S_STOP: begin
                    case (phase)
                        2'd0: scl_oe_r <= 1'b0;            // SCL len
                        2'd2: sda_oe_r <= 1'b0;            // SDA len -> STOP
                        2'd3: begin
                            done  <= 1'b1;
                            state <= S_IDLE;
                        end
                        default: ;
                    endcase
                end

                default: state <= S_IDLE;
                endcase
            end
        end
    end

    //--------------------------------------------------------------------------
    // Gan bo kiem tra SVA (chi khi mo phong/kiem chung, khong anh huong tong hop)
    //--------------------------------------------------------------------------
`ifdef I2C_ASSERT
    i2c_master_sva u_sva (
        .clk         (clk),
        .rst_n       (rst_n),
        .state       (state),
        .scl_oe      (scl_oe_r),
        .sda_oe      (sda_oe_r),
        .busy        (busy),
        .done        (done),
        .ack_err     (ack_err),
        .rdata_valid (rdata_valid),
        .wdata_taken (wdata_taken),
        .addr_r      (addr_r),
        .rw_r        (rw_r),
        .reg_r       (reg_r),
        .byte_cnt    (byte_cnt)
    );
`endif

endmodule
