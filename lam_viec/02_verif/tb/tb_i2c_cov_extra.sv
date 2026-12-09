//==============================================================================
// File      : tb_i2c_cov_extra.sv
// Mo ta     : Testbench bo sung de lap cac bin functional coverage ma cac TB
//             truoc chua cham toi (Ngay 2 - ke hoach toi uu front-end):
//   P1 (RST_*) : reset bat dong bo o TUNG trang thai FSM khac IDLE (9 trang thai)
//                trong mot giao dich doc thanh ghi (di qua ca 9 trang thai).
//                Sau reset: bus phai ve ranh, giao dich ke tiep phai dung du lieu.
//   P2 (STR_*) : slave giu SCL thap 40 quarter ngay khi SCL vua xuong thap o
//                TUNG trang thai ADDR..RESTART; giao dich van phai dung.
// Kiem tra doc lap: du lieu ky vong tu noi dung khoi tao cua EEPROM mo phong
// (eeprom[i] = i ^ 8'hFF, khong ghi lan nao), mo hinh chuan i2c_ref_model va
// 15 SVA. Chay o QDIV = 2 (SYS = 800 kHz) cho nhanh.
// Ket qua: COV_EXTRA checks=.. errors=..  ->  COV_EXTRA_PASSED
//==============================================================================
`timescale 1ns/1ps
module cov_extra_probe;
    localparam integer SYS = 800_000, QDIV = 2;
    localparam real    CLK_NS = 1250.0;

    reg clk = 0, rst_n = 0, start = 0, rw = 1, use_reg = 1;
    reg [6:0] slave_addr = 7'h54;
    reg [7:0] reg_addr = 8'h20, nbytes = 8'd2, wdata = 8'h00;
    wire busy, done, ack_err, wdata_taken, rdata_valid, scl_oe, sda_oe;
    wire [7:0] rdata;
    reg  hold_scl = 0;                       // slave/thiet bi ngoai giu SCL thap
    tri1 scl, sda;
    assign scl = (scl_oe || hold_scl) ? 1'b0 : 1'bz;
    assign sda = sda_oe ? 1'b0 : 1'bz;
    always #(CLK_NS / 2.0) clk = ~clk;

    i2c_master #(.SYS_CLK_HZ(SYS), .I2C_HZ(100_000)) dut (
        .clk(clk), .rst_n(rst_n), .start(start), .rw(rw), .slave_addr(slave_addr),
        .use_reg(use_reg), .reg_addr(reg_addr), .nbytes(nbytes), .wdata(wdata),
        .wdata_taken(wdata_taken), .rdata(rdata), .rdata_valid(rdata_valid),
        .busy(busy), .done(done), .ack_err(ack_err),
        .scl_i(scl), .scl_oe(scl_oe), .sda_i(sda), .sda_oe(sda_oe));
    i2c_slave_model #(.SLAVE_ADDR(7'h54), .MODE(1)) eeprom (.scl(scl), .sda(sda));

    i2c_ref_model ref_model (
        .clk(clk), .rst_n(rst_n), .start(start), .rw(rw), .slave_addr(slave_addr),
        .use_reg(use_reg), .reg_addr(reg_addr), .nbytes(nbytes), .wdata(wdata),
        .wdata_taken(wdata_taken), .rdata(rdata), .rdata_valid(rdata_valid),
        .busy(busy), .done(done), .ack_err(ack_err), .scl(scl), .sda(sda));
    i2c_func_cov #(.TAG("extra")) fcov(.clk(clk), .rst_n(rst_n), .start(start), .busy(busy),
        .rw(rw), .use_reg(use_reg), .nbytes(nbytes), .wdata(wdata), .wdata_taken(wdata_taken),
        .rdata(rdata), .rdata_valid(rdata_valid), .ack_err(ack_err), .state(dut.state),
        .stretch(dut.stretch), .rw_r(dut.rw_r), .reg_phase(dut.reg_phase), .byte_cnt(dut.byte_cnt));

    integer checks = 0, errors = 0;
    task ck(input logic c, input string what);
        begin checks++; if (c !== 1'b1) begin errors++; $display("[FAIL] t=%0t %s", $time, what); end end
    endtask

    // rdata thu duoc trong giao dich
    reg [7:0] got [0:3];
    integer   n_got = 0;
    always @(posedge clk) if (rdata_valid) begin got[n_got % 4] = rdata; n_got = n_got + 1; end

    task go(input [7:0] r);
        begin
            @(negedge clk); reg_addr = r; n_got = 0; start = 1;
            @(negedge clk); start = 0;
        end
    endtask

    // Doc thanh ghi r (2 byte) va kiem ket qua voi noi dung khoi tao EEPROM
    task read_check(input [7:0] r, input string tag);
        integer t;
        begin
            go(r);
            t = 0;
            while (!done && t < 400 * QDIV + 2000) begin @(negedge clk); t++; end
            ck(done === 1'b1, {tag, ": giao dich ket thuc"});
            ck(ack_err === 1'b0, {tag, ": khong NACK"});
            @(negedge clk);
            ck(n_got == 2 && got[0] === (r ^ 8'hFF) && got[1] === ((r + 8'd1) ^ 8'hFF),
               $sformatf("%s: du lieu %h %h, mong doi %h %h", tag, got[0], got[1], r ^ 8'hFF, (r + 8'd1) ^ 8'hFF));
            repeat (8 * QDIV) @(negedge clk);
        end
    endtask

    // Giai phong bus bang 9 xung SCL (khi slave con giu SDA sau reset master)
    task bus_clear;
        integer i;
        begin
            for (i = 0; i < 18 && sda !== 1'b1; i++) begin
                hold_scl = 1; repeat (4 * QDIV) @(negedge clk);
                hold_scl = 0; repeat (4 * QDIV) @(negedge clk);
            end
            for (i = 0; i < 9; i++) begin
                hold_scl = 1; repeat (4 * QDIV) @(negedge clk);
                hold_scl = 0; repeat (4 * QDIV) @(negedge clk);
            end
        end
    endtask

    integer s;
    initial begin
        repeat (8) @(negedge clk); rst_n = 1; repeat (20) @(negedge clk);
        read_check(8'h20, "khoi dau");

        // ---- P1: reset o tung trang thai 1..9 ----
        for (s = 1; s <= 9; s++) begin
            go(8'h30 + s[7:0]);
            wait (dut.state == s[3:0]);
            repeat (QDIV) @(negedge clk);       // vao han trong trang thai
            rst_n = 0;
            repeat (5) @(negedge clk);
            ck(busy === 1'b0 && scl_oe === 1'b0 && sda_oe === 1'b0,
               $sformatf("P1 s=%0d: reset dua master ve ranh, tha ca 2 duong", s));
            bus_clear;                           // trong luc reset, de slave nha SDA
            rst_n = 1;
            repeat (20) @(negedge clk);
            ck(scl === 1'b1 && sda === 1'b1, $sformatf("P1 s=%0d: bus ranh sau reset", s));
            read_check(8'h40 + s[7:0], $sformatf("P1 s=%0d hoi phuc", s));
        end

        // ---- P2: clock stretching o tung trang thai 2..9 ----
        for (s = 2; s <= 9; s++) begin
            go(8'h60 + s[7:0]);
            wait (dut.state == s[3:0] && scl === 1'b0);
            hold_scl = 1;                        // SCL dang thap -> giu them
            repeat (40 * QDIV) @(negedge clk);
            ck(busy === 1'b1, $sformatf("P2 s=%0d: master cho trong luc SCL bi giu", s));
            hold_scl = 0;
            while (!done) @(negedge clk);
            ck(ack_err === 1'b0, $sformatf("P2 s=%0d: khong NACK", s));
            @(negedge clk);
            ck(n_got == 2 && got[0] === ((8'h60 + s[7:0]) ^ 8'hFF),
               $sformatf("P2 s=%0d: du lieu dung sau stretch", s));
            repeat (8 * QDIV) @(negedge clk);
        end

        ck(dut.u_sva.err_cnt == 0, "15 SVA khong vi pham");
        ref_model.report();
        ck(ref_model.n_err == 0, "mo hinh chuan khong sai khac");
        $display("COV_EXTRA checks=%0d errors=%0d sva=%0d", checks, errors, dut.u_sva.err_cnt);
        if (errors) $fatal(1, "COV_EXTRA_FAILED");
        $display("COV_EXTRA_PASSED");
        $finish;
    end
    initial begin #3_000_000_000; $fatal(1, "COV_EXTRA_TIMEOUT"); end
endmodule
