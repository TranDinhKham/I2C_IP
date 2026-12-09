//==============================================================================
// File      : i2c_master_sva.sv
// Mo ta     : Bo kiem tra (checker) dung SystemVerilog Assertions cho i2c_master
//             - Gan vao IP khi dinh nghia macro I2C_ASSERT (xem cuoi i2c_master.v)
//             - Mo phong (Icarus / Vivado xsim): assertion sai -> $error + dem loi
//             - Kiem chung hinh thuc (Yosys, dinh nghia FORMAL): moi assert duoc
//               chung minh voi MOI hanh vi co the cua slave tren SCL/SDA
//
// Ghi chu   : Dung immediate assertion trong khoi always @(posedge clk) va tu
//             luu gia tri chu ky truoc (*_q) thay cho $past(), vi Icarus va
//             Yosys ban ma nguon mo chua ho tro concurrent assertion
//             (assert property). Y nghia tuong duong, vd:
//                 assert property (@(posedge clk) done |-> $past(state) == S_STOP);
//==============================================================================
`timescale 1ns/1ps

`ifdef FORMAL
  `define SVA_CHECK(cond, msg) assert (cond);
`else
  `define SVA_CHECK(cond, msg) assert (cond) else begin $error(msg); err_cnt = err_cnt + 1; end
`endif

module i2c_master_sva (
    input wire       clk,
    input wire       rst_n,
    input wire [3:0] state,
    input wire       scl_oe,
    input wire       sda_oe,
    input wire       busy,
    input wire       done,
    input wire       ack_err,
    input wire       rdata_valid,
    input wire       wdata_taken,
    input wire [6:0] addr_r,
    input wire       rw_r,
    input wire [7:0] reg_r,
    input wire [7:0] byte_cnt
);
    // Phai trung voi ma trang thai trong i2c_master.v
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

    integer err_cnt = 0;            // so lan assertion bi vi pham (mo phong)

    //--------------------------------------------------------------------------
    // Luu gia tri o chu ky truoc (thay cho $past)
    //--------------------------------------------------------------------------
    reg       past_valid;           // 1: da co gia tri chu ky truoc hop le
    reg [3:0] state_q;
    reg       scl_oe_q, sda_oe_q, done_q;
    reg [6:0] addr_q;
    reg       rw_q;
    reg [7:0] reg_q;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            past_valid <= 1'b0;
            state_q    <= S_IDLE;
            scl_oe_q   <= 1'b0;
            sda_oe_q   <= 1'b0;
            done_q     <= 1'b0;
            addr_q     <= 7'd0;
            rw_q       <= 1'b0;
            reg_q      <= 8'd0;
        end else begin
            past_valid <= 1'b1;
            state_q    <= state;
            scl_oe_q   <= scl_oe;
            sda_oe_q   <= sda_oe;
            done_q     <= done;
            addr_q     <= addr_r;
            rw_q       <= rw_r;
            reg_q      <= reg_r;
        end
    end

    //--------------------------------------------------------------------------
    // Cac thuoc tinh (property) can kiem tra
    //--------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst_n) begin
            // A1: trang thai FSM luon hop le
            `SVA_CHECK(state <= S_RESTART,
                       "A1: state khong hop le")

            // A2: busy = 1 khi va chi khi FSM khong o IDLE
            `SVA_CHECK(busy == (state != S_IDLE),
                       "A2: busy khong khop voi state")

            // A3: bus ranh (IDLE) -> master phai tha ca SCL va SDA
            `SVA_CHECK(state != S_IDLE || (!scl_oe && !sda_oe),
                       "A3: master keo SCL/SDA khi dang IDLE")

            // A4: dang giao dich thi luon con it nhat 1 byte can xu ly
            `SVA_CHECK(state == S_IDLE || byte_cnt != 8'd0,
                       "A4: byte_cnt = 0 trong khi dang giao dich")
        end

        if (rst_n && past_valid) begin
            // A5: SDA chi duoc doi khi master dang giu SCL o muc thap,
            //     ngoai tru dieu kien START / STOP (quy tac quan trong nhat cua I2C)
            `SVA_CHECK(sda_oe == sda_oe_q || scl_oe_q ||
                       state_q == S_START || state_q == S_STOP,
                       "A5: SDA doi trong khi SCL = 1 (khong phai START/STOP)")

            // A6: START dung: SDA keo xuong luc SCL dang duoc tha (muc 1)
            `SVA_CHECK(!(state_q == S_START && sda_oe && !sda_oe_q) || !scl_oe,
                       "A6: START tao ra khi SCL dang bi keo xuong")

            // A7: STOP dung: SDA duoc tha luc SCL dang duoc tha (muc 1)
            `SVA_CHECK(!(state_q == S_STOP && !sda_oe && sda_oe_q) || !scl_oe,
                       "A7: STOP tao ra khi SCL dang bi keo xuong")

            // A8: done la xung 1 chu ky va chi xuat hien ngay sau STOP
            `SVA_CHECK(!done || (!done_q && state_q == S_STOP && state == S_IDLE),
                       "A8: done sai thoi diem hoac dai hon 1 chu ky")

            // A9: dang giao dich thi tham so da chot khong duoc thay doi
            //     (start trong luc busy phai bi bo qua)
            `SVA_CHECK(state_q == S_IDLE ||
                       (addr_r == addr_q && rw_r == rw_q && reg_r == reg_q),
                       "A9: tham so giao dich bi doi khi dang busy")

            // A10: slave NACK byte dia chi -> master phai di thang toi STOP
            `SVA_CHECK(!(state_q == S_ADDR_ACK && state != S_ADDR_ACK) ||
                       (ack_err ? (state == S_STOP)
                                : (state == S_WRITE || state == S_READ)),
                       "A10: xu ly ACK/NACK cua byte dia chi sai")

            // A11: slave NACK byte ghi -> master phai dung (STOP)
            `SVA_CHECK(!(state_q == S_WRITE_ACK && state != S_WRITE_ACK && ack_err) ||
                       state == S_STOP,
                       "A11: master khong dung khi slave NACK byte ghi")

            // A12: rdata_valid chi bat ngay khi vua doc xong 8 bit
            `SVA_CHECK(!rdata_valid || (state_q == S_READ && state == S_READ_ACK),
                       "A12: rdata_valid sai thoi diem")

            // A13: khi doc: con byte -> master ACK (keo SDA), byte cuoi -> NACK (tha)
            `SVA_CHECK(!(state_q == S_READ && state == S_READ_ACK) ||
                       (sda_oe == (byte_cnt != 8'd1)),
                       "A13: master gui ACK/NACK sai khi doc")

            // A14: wdata_taken chi bat khi bat dau giao dich hoac bat dau 1 byte ghi
            `SVA_CHECK(!wdata_taken ||
                       (state_q == S_IDLE && state == S_START) ||
                       (state == S_WRITE && state_q != S_WRITE),
                       "A14: wdata_taken sai thoi diem")

            // A15: repeated START chi xay ra sau khi gui xong dia chi thanh ghi
            //      cua giao dich doc
            `SVA_CHECK(!(state == S_RESTART && state_q != S_RESTART) ||
                       (state_q == S_WRITE_ACK && rw_r),
                       "A15: repeated START sai thoi diem")
        end
    end

endmodule
