//==============================================================================
// File      : tb_basys3_top.sv
// Mo ta     : Mo phong muc board (board-level simulation) cho Basys 3.
//   Testbench dong vai nguoi dung: gat cong tac SW, nhan nut BTNC/BTNU (co
//   mo phong rung phim), quan sat LED. Tren chan JA1/JA2 gan 1 slave I2C
//   dia chi 0x50 va dien tro keo len.
//   Luu y: day la MO PHONG, khong phai do tren board that.
//==============================================================================
`timescale 1ns/1ps
module tb_basys3_top;

    logic        clk  = 1'b0;
    logic        btnC = 1'b0;
    logic        btnU = 1'b0;
    logic [15:0] sw   = 16'h0000;
    wire  [15:0] led;
    wire         scl, sda;

    pullup (scl);           // dien tro keo len 4.7k tren board
    pullup (sda);

    always #5 clk = ~clk;   // 100 MHz

    // DB_CNT nho lai (2 us) de mo phong nhanh, tren board that la 10 ms
    basys3_top #(.DB_CNT(200)) dut (
        .clk     (clk),
        .btnC    (btnC),
        .btnU    (btnU),
        .sw      (sw),
        .led     (led),
        .i2c_scl (scl),
        .i2c_sda (sda)
    );

    i2c_slave_model #(.SLAVE_ADDR(7'h50), .INIT_DATA(8'h00)) u_slave (
        .scl (scl),
        .sda (sda)
    );

    integer err_cnt = 0, test_cnt = 0;

    task automatic check(input bit cond, input string msg);
        test_cnt++;
        if (!cond) begin
            err_cnt++;
            $display("[%0t ns] ERROR: %s", $time, msg);
        end
    endtask

    // Nhan nut co rung phim: dao trang thai vai lan truoc khi on dinh
    task automatic press_btnC;
        repeat (4) begin
            btnC = 1'b1; #300;
            btnC = 1'b0; #200;
        end
        btnC = 1'b1; #20_000;          // giu nut 20 us
        repeat (3) begin
            btnC = 1'b0; #300;
            btnC = 1'b1; #200;
        end
        btnC = 1'b0; #20_000;
    endtask

    // Cho LED[14] (done) sang
    task automatic wait_done;
        fork : wd
            begin wait (led[14] == 1'b1); disable wd; end
            begin #1_000_000; $fatal(1, "ERROR: TIMEOUT - cho LED done qua lau"); end
        join
    endtask

    // File VCD: mac dinh ghi o thu muc dang chay; doi bang +VCD=<duong_dan>
    string vcd_file;
    initial begin
        if (!$value$plusargs("VCD=%s", vcd_file)) vcd_file = "tb_basys3_top.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, btnC, btnU, sw, led, scl, sda, dut.start_pulse, dut.u_i2c.state);
    end

    initial begin
        // Nhan reset
        btnU = 1'b1; #1000; btnU = 1'b0; #1000;
        check(led == 16'h0000, "LED khong ve 0 sau reset");

        // ---- B1: ghi 0x5A vao slave 0x50 ----
        $display("B1: SW = ghi 0x5A -> slave 0x50, nhan BTNC");
        sw = {1'b0, 7'h50, 8'h5A};
        press_btnC;
        wait_done;
        check(led[15] == 1'b0,          "B1: LED15 (NACK) sang");
        check(u_slave.mem == 8'h5A,     $sformatf("B1: slave nhan %h, mong doi 5A", u_slave.mem));
        check(u_slave.start_cnt == 1,   $sformatf("B1: rung phim tao %0d giao dich", u_slave.start_cnt));

        // ---- B2: doc lai ----
        $display("B2: SW15 = 1 (doc), nhan BTNC -> LED[7:0] phai = 0x5A");
        sw[15] = 1'b1;
        press_btnC;
        wait_done;
        check(led[7:0] == 8'h5A, $sformatf("B2: LED[7:0] = %h, mong doi 5A", led[7:0]));
        check(led[15] == 1'b0,   "B2: LED15 (NACK) sang");

        // ---- B3: sai dia chi ----
        $display("B3: dia chi 0x51 (khong co slave) -> LED15 phai sang");
        sw = {1'b0, 7'h51, 8'h33};
        press_btnC;
        wait_done;
        check(led[15] == 1'b1,      "B3: LED15 khong sang khi sai dia chi");
        check(u_slave.mem == 8'h5A, "B3: slave bi ghi nham");

        // ---- B4: nhan reset -> LED tat ----
        $display("B4: nhan BTNU");
        btnU = 1'b1; #1000; btnU = 1'b0; #1000;
        check(led[15:13] == 3'b000, "B4: LED trang thai khong tat sau reset");

`ifdef I2C_ASSERT
        $display("SVA: %0d lan vi pham assertion", dut.u_i2c.u_sva.err_cnt);
        check(dut.u_i2c.u_sva.err_cnt == 0, "co assertion SVA bi vi pham");
`endif

        $display("--------------------------------------------------");
        if (err_cnt == 0) $display("BOARD TEST PASSED (%0d kiem tra)", test_cnt);
        else              $display("BOARD TEST FAILED: %0d / %0d loi", err_cnt, test_cnt);
        $display("--------------------------------------------------");
        if (err_cnt != 0) $fatal(1, "BOARD TEST FAILED: %0d kiem tra bi loi", err_cnt);
        $finish;
    end

    // Bao ve toan bo kich ban, ke ca khi treo truoc wait_done.
    initial begin
        #10_000_000;
        $fatal(1, "ERROR: TIMEOUT - mo phong board bi treo");
    end

endmodule
