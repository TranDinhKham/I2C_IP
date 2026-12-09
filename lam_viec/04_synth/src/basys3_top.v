//==============================================================================
// File      : basys3_top.v
// Mo ta     : Top-level demo loi IP I2C Master tren board Digilent Basys 3
//             (Artix-7 XC7A35T-1CPG236C, clock 100 MHz)
//
//   SW[7:0]   : du lieu can ghi
//   SW[14:8]  : dia chi slave 7-bit
//   SW[15]    : 0 = ghi, 1 = doc
//   BTNC      : bat dau giao dich
//   BTNU      : reset
//   LED[7:0]  : du lieu doc ve
//   LED[13]   : busy
//   LED[14]   : giao dich gan nhat da xong
//   LED[15]   : slave khong tra ACK (loi)
//   JA1 (J1)  : SCL      JA2 (L2) : SDA   (can dien tro keo len 4.7k len 3.3V)
//==============================================================================
`timescale 1ns/1ps
module basys3_top #(
    parameter DB_CNT = 1_000_000            // chong doi 10 ms (mo phong dat nho lai)
)(
    input  wire        clk,                 // 100 MHz
    input  wire        btnC,
    input  wire        btnU,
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
    // Nut START
    //--------------------------------------------------------------------------
    wire start_pulse;
    debounce #(.CNT_MAX(DB_CNT)) u_db_start (
        .clk       (clk),
        .rst_n     (rst_n),
        .btn_in    (btnC),
        .btn_level (),
        .btn_pulse (start_pulse)
    );

    //--------------------------------------------------------------------------
    // Loi IP I2C Master
    //--------------------------------------------------------------------------
    wire [7:0] rdata;
    wire       busy, done, ack_err;
    wire       scl_oe, sda_oe;

    i2c_master #(
        .SYS_CLK_HZ (100_000_000),
        .I2C_HZ     (100_000)
    ) u_i2c (
        .clk        (clk),
        .rst_n      (rst_n),
        .start      (start_pulse),
        .rw         (sw[15]),
        .slave_addr (sw[14:8]),
        .use_reg    (1'b0),             // demo: giao dich 1 byte, khong co thanh ghi
        .reg_addr   (8'h00),
        .nbytes     (8'd1),
        .wdata      (sw[7:0]),
        .wdata_taken(),
        .rdata      (rdata),
        .rdata_valid(),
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

    //--------------------------------------------------------------------------
    // LED trang thai: "done" chi la xung 1 chu ky nen phai chot lai
    //--------------------------------------------------------------------------
    reg done_flag;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)           done_flag <= 1'b0;
        else if (start_pulse) done_flag <= 1'b0;
        else if (done)        done_flag <= 1'b1;
    end

    assign led[7:0]   = rdata;
    assign led[12:8]  = 5'b0;
    assign led[13]    = busy;
    assign led[14]    = done_flag;
    assign led[15]    = ack_err;

endmodule
