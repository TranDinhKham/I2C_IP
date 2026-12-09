//==============================================================================
// File      : basys3_top_reg.v
// Mo ta     : Top demo THU HAI tren Basys 3: che do thanh ghi + nhieu byte.
//             Dung voi EEPROM 24C02/24C04, cam bien... (thiet bi co dia chi
//             thanh ghi). Top mot byte cu (basys3_top.v) giu nguyen lam moc
//             hoi quy va la top cua bitstream X009.
//
//   SW[15]    : 0 = ghi, 1 = doc (dung cho BTNC)
//   SW[14:8]  : dia chi slave 7-bit
//   SW[7:0]   : byte can ghi / dia chi thanh ghi khi nhan BTNL
//   SW[2:0]   : chon byte hien thi trong bo dem 8 byte doc ve
//   BTNL      : chot dia chi thanh ghi = SW[7:0]
//   BTNC      : SW15 = 0: ghi 1 byte SW[7:0] vao thanh ghi da chot
//               SW15 = 1: doc 8 byte lien tiep tu thanh ghi da chot
//                         (S | addr+W | reg | Sr | addr+R | 8 byte | NACK | P)
//   BTNR      : ghi 8 byte mau SW[7:0], SW[7:0]+1, ..., SW[7:0]+7 bat dau tu
//               thanh ghi da chot (dung co che wdata_taken cua loi)
//   BTNU      : reset
//   LED[7:0]  : byte thu SW[2:0] cua bo dem 8 byte doc ve
//   LED[12]   : bo dem hop le (lan doc gan nhat nhan du 8 byte, khong NACK)
//   LED[13]   : busy
//   LED[14]   : giao dich gan nhat da xong
//   LED[15]   : slave khong tra ACK (loi)
//   JA1 (J1)  : SCL      JA2 (L2) : SDA   (can dien tro keo len 4.7k len 3.3V)
//
// Luu y: EEPROM that can ~5 ms de ghi xong (write cycle) va khong tra ACK
// trong thoi gian do. Nhan nut bang tay luon cham hon 5 ms nen khong anh huong.
//==============================================================================
`timescale 1ns/1ps
module basys3_top_reg #(
    parameter DB_CNT = 1_000_000            // chong doi 10 ms (mo phong dat nho lai)
)(
    input  wire        clk,                 // 100 MHz
    input  wire        btnC,
    input  wire        btnU,
    input  wire        btnL,
    input  wire        btnR,
    input  wire [15:0] sw,
    output wire [15:0] led,
    inout  wire        i2c_scl,
    inout  wire        i2c_sda
);

    //--------------------------------------------------------------------------
    // Reset: dong bo nut BTNU (nhan = reset)
    //--------------------------------------------------------------------------
    reg [1:0] rst_sync = 2'b00;
    always @(posedge clk or posedge btnU) begin
        if (btnU) rst_sync <= 2'b00;
        else      rst_sync <= {rst_sync[0], 1'b1};
    end
    wire rst_n = rst_sync[1];

    //--------------------------------------------------------------------------
    // Ba nut lenh, moi nut qua bo chong doi rieng
    //--------------------------------------------------------------------------
    wire pulse_c, pulse_l, pulse_r;
    debounce #(.CNT_MAX(DB_CNT)) u_db_c (.clk(clk), .rst_n(rst_n), .btn_in(btnC), .btn_level(), .btn_pulse(pulse_c));
    debounce #(.CNT_MAX(DB_CNT)) u_db_l (.clk(clk), .rst_n(rst_n), .btn_in(btnL), .btn_level(), .btn_pulse(pulse_l));
    debounce #(.CNT_MAX(DB_CNT)) u_db_r (.clk(clk), .rst_n(rst_n), .btn_in(btnR), .btn_level(), .btn_pulse(pulse_r));

    //--------------------------------------------------------------------------
    // Dieu khien giao dich
    //--------------------------------------------------------------------------
    wire [7:0] rdata;
    wire       busy, done, ack_err, wdata_taken, rdata_valid;
    wire       scl_oe, sda_oe;

    reg  [7:0] reg_r;       // dia chi thanh ghi da chot bang BTNL
    reg  [2:0] wr_idx;      // so byte loi da lay trong giao dich ghi hien tai
    reg  [3:0] rd_cnt;      // so byte da doc trong giao dich hien tai
    reg        op_read;     // giao dich dang chay la lenh doc 8 byte
    reg        buf_valid;
    reg  [7:0] rbuf [0:7];  // bo dem 8 byte doc ve
    reg        done_flag;

    // BTNR uu tien hon BTNC neu hai nut cung tao xung trong mot chu ky
    wire       start   = pulse_c | pulse_r;
    wire       do_read = !pulse_r && sw[15];
    wire [7:0] nbytes  = (pulse_r || do_read) ? 8'd8 : 8'd1;
    // Byte ghi thu k = SW[7:0] + k. Loi lay byte 0 ngay khi start, sau moi
    // xung wdata_taken thi wr_idx tang de dua byte ke tiep (ghi 1 byte: chi
    // byte 0 duoc dung).
    wire [7:0] wdata   = sw[7:0] + {5'd0, wr_idx};

    i2c_master #(
        .SYS_CLK_HZ (100_000_000),
        .I2C_HZ     (100_000)
    ) u_i2c (
        .clk        (clk),
        .rst_n      (rst_n),
        .start      (start),
        .rw         (do_read),
        .slave_addr (sw[14:8]),
        .use_reg    (1'b1),             // luon gui dia chi thanh ghi
        .reg_addr   (reg_r),
        .nbytes     (nbytes),
        .wdata      (wdata),
        .wdata_taken(wdata_taken),
        .rdata      (rdata),
        .rdata_valid(rdata_valid),
        .busy       (busy),
        .done       (done),
        .ack_err    (ack_err),
        .scl_i      (i2c_scl),
        .scl_oe     (scl_oe),
        .sda_i      (i2c_sda),
        .sda_oe     (sda_oe)
    );

    // Open-drain: chi keo xuong 0 hoac tha noi (Hi-Z)
    assign i2c_scl = scl_oe ? 1'b0 : 1'bz;
    assign i2c_sda = sda_oe ? 1'b0 : 1'bz;

    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_r     <= 8'h00;
            wr_idx    <= 3'd0;
            rd_cnt    <= 4'd0;
            op_read   <= 1'b0;
            buf_valid <= 1'b0;
            done_flag <= 1'b0;
            for (i = 0; i < 8; i = i + 1) rbuf[i] <= 8'h00;
        end else begin
            // Chot dia chi thanh ghi (chi khi loi ranh)
            if (pulse_l && !busy)
                reg_r <= sw[7:0];

            // Loi chi nhan start khi ranh -> chot loai giao dich dung luc do
            if (start && !busy) begin
                op_read   <= do_read;
                done_flag <= 1'b0;
                if (do_read) buf_valid <= 1'b0;
            end

            if (!busy)            wr_idx <= 3'd0;
            else if (wdata_taken) wr_idx <= wr_idx + 3'd1;

            if (!busy) rd_cnt <= 4'd0;
            else if (rdata_valid) begin
                rbuf[rd_cnt[2:0]] <= rdata;
                rd_cnt            <= rd_cnt + 4'd1;
            end

            if (done) begin
                done_flag <= 1'b1;
                if (op_read) buf_valid <= !ack_err && (rd_cnt == 4'd8);
            end
        end
    end

    assign led[7:0]  = rbuf[sw[2:0]];
    assign led[11:8] = 4'b0;
    assign led[12]   = buf_valid;
    assign led[13]   = busy;
    assign led[14]   = done_flag;
    assign led[15]   = ack_err;

endmodule
