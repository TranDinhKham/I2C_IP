//==============================================================================
// File      : i2c_slave_model.sv
// Mo ta     : Mo hinh hanh vi (behavioral) cua 1 slave I2C dung trong testbench.
//             KHONG tong hop duoc - chi dung cho mo phong.
//   MODE = 0 : slave don gian, 1 thanh ghi 8-bit (mem). Ghi bao nhieu byte thi
//              mem giu byte cuoi; doc bao nhieu byte cung tra ve mem.
//   MODE = 1 : giong EEPROM 24C02 (256 byte, eeprom[]):
//              - byte dau tien sau ADDR+W la con tro dia chi (ptr)
//              - cac byte tiep theo ghi vao eeprom[ptr], ptr tu tang
//              - doc: tra ve eeprom[ptr], ptr tu tang (doc tuan tu)
//   STRETCH_NS > 0  : giu SCL o muc thap sau moi ACK (clock stretching)
//   NACK_ON_BYTE > 0: tra NACK o byte ghi thu NACK_ON_BYTE (de test loi)
//   Dem so lan START/STOP, so byte ghi/doc de testbench kiem tra
//==============================================================================
`timescale 1ns/1ps
module i2c_slave_model #(
    parameter [6:0] SLAVE_ADDR   = 7'h50,
    parameter       MODE         = 0,
    parameter [7:0] INIT_DATA    = 8'h00,
    parameter       STRETCH_NS   = 0,
    parameter       NACK_ON_BYTE = 0,
    parameter       NACK_READ_ADDR = 0 // reject ADDR+R only, for repeated-START test
)(
    inout wire scl,
    inout wire sda
);

    reg sda_oe = 1'b0;            // 1: slave keo SDA xuong 0
    reg scl_oe = 1'b0;            // 1: slave keo SCL xuong 0 (stretching)
    assign sda = sda_oe ? 1'b0 : 1'bz;
    assign scl = scl_oe ? 1'b0 : 1'bz;

    localparam S_IDLE    = 3'd0,
               S_ADDR    = 3'd1,
               S_ADDR_ACK= 3'd2,
               S_WR      = 3'd3,
               S_WR_ACK  = 3'd4,
               S_RD      = 3'd5,
               S_RD_ACK  = 3'd6;

    reg [2:0] state  = S_IDLE;
    reg [7:0] shift  = 8'h00;
    reg [3:0] bitcnt = 4'd0;
    reg       rw     = 1'b0;
    reg       master_ack = 1'b1;

    reg [7:0] mem = INIT_DATA;     // MODE 0: thanh ghi du lieu
    reg [7:0] eeprom [0:255];      // MODE 1: bo nho 256 byte
    reg [7:0] ptr = 8'h00;         // MODE 1: con tro dia chi

    // Thong ke cho testbench
    integer start_cnt = 0;
    integer stop_cnt  = 0;
    integer wr_cnt    = 0;         // so byte da nhan (ke ca byte con tro)
    integer rd_cnt    = 0;         // so byte da gui
    integer byte_idx  = 0;         // so byte da nhan trong giao dich hien tai

    initial begin
        for (int i = 0; i < 256; i++) eeprom[i] = i[7:0] ^ 8'hFF;
    end

    // Lay byte ke tiep de gui cho master
    function automatic [7:0] next_rd_byte;
        begin
            if (MODE == 1) begin
                next_rd_byte = eeprom[ptr];
                ptr = ptr + 8'd1;
            end else
                next_rd_byte = mem;
        end
    endfunction

    //--------------------------------------------------------------------------
    // Phat hien START (ca repeated START): SDA 1->0 khi SCL = 1
    //--------------------------------------------------------------------------
    always @(negedge sda) begin
        if (scl === 1'b1 && $time > 0) begin
            start_cnt = start_cnt + 1;
            state     = S_ADDR;
            bitcnt    = 0;
            byte_idx  = 0;
            sda_oe    = 1'b0;
        end
    end

    //--------------------------------------------------------------------------
    // Phat hien STOP: SDA 0->1 khi SCL = 1
    //--------------------------------------------------------------------------
    always @(posedge sda) begin
        if (scl === 1'b1 && $time > 0) begin
            stop_cnt = stop_cnt + 1;
            state    = S_IDLE;
            sda_oe   = 1'b0;
        end
    end

    //--------------------------------------------------------------------------
    // Canh len SCL: lay mau SDA
    //--------------------------------------------------------------------------
    always @(posedge scl) begin
        case (state)
            S_ADDR, S_WR: begin
                shift  = {shift[6:0], sda};
                bitcnt = bitcnt + 1;
            end
            S_RD_ACK: master_ack = sda;
            default: ;
        endcase
    end

    //--------------------------------------------------------------------------
    // Canh xuong SCL: slave thay doi SDA (ACK hoac bit du lieu)
    //--------------------------------------------------------------------------
    always @(negedge scl) begin
        case (state)
            S_ADDR: if (bitcnt == 8) begin
                if (shift[7:1] == SLAVE_ADDR && !(NACK_READ_ADDR && shift[0])) begin
                    rw     = shift[0];
                    sda_oe = 1'b1;                 // ACK
                    state  = S_ADDR_ACK;
                end else begin
                    state  = S_IDLE;               // khong phai minh -> im lang
                end
            end

            S_ADDR_ACK: begin
                do_stretch;
                if (rw) begin                      // master muon doc
                    shift  = next_rd_byte();
                    sda_oe = ~shift[7];
                    bitcnt = 1;
                    state  = S_RD;
                end else begin
                    sda_oe = 1'b0;
                    bitcnt = 0;
                    state  = S_WR;
                end
            end

            S_WR: if (bitcnt == 8) begin
                byte_idx = byte_idx + 1;
                wr_cnt   = wr_cnt + 1;
                if (NACK_ON_BYTE != 0 && byte_idx == NACK_ON_BYTE) begin
                    sda_oe = 1'b0;                 // NACK, khong luu byte nay
                    state  = S_IDLE;
                end else begin
                    if (MODE == 1) begin
                        if (byte_idx == 1) ptr = shift;          // byte con tro
                        else begin eeprom[ptr] = shift; ptr = ptr + 8'd1; end
                    end else
                        mem = shift;
                    sda_oe = 1'b1;                 // ACK
                    state  = S_WR_ACK;
                end
            end

            S_WR_ACK: begin
                do_stretch;
                sda_oe = 1'b0;
                bitcnt = 0;
                state  = S_WR;                     // san sang nhan byte tiep
            end

            S_RD: begin
                if (bitcnt == 8) begin
                    sda_oe = 1'b0;                 // tha SDA cho master ACK/NACK
                    rd_cnt = rd_cnt + 1;
                    state  = S_RD_ACK;
                end else begin
                    sda_oe = ~shift[7 - bitcnt];
                    bitcnt = bitcnt + 1;
                end
            end

            S_RD_ACK: begin
                if (master_ack == 1'b0) begin      // master ACK -> gui tiep
                    shift  = next_rd_byte();
                    sda_oe = ~shift[7];
                    bitcnt = 1;
                    state  = S_RD;
                end else begin
                    state  = S_IDLE;               // NACK -> doi STOP
                end
            end

            default: ;
        endcase
    end

    //--------------------------------------------------------------------------
    // Giu SCL o muc thap trong STRETCH_NS (chay song song, khong chan process)
    //--------------------------------------------------------------------------
    task do_stretch;
        begin
            if (STRETCH_NS > 0) begin
                fork
                    begin
                        scl_oe = 1'b1;
                        #(STRETCH_NS);
                        scl_oe = 1'b0;
                    end
                join_none
            end
        end
    endtask

endmodule
