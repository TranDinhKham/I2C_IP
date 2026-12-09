//==============================================================================
// File      : tb_basys3_top_reg.sv
// Mo ta     : Mo phong muc board cho top che do thanh ghi (basys3_top_reg).
//   Testbench dong vai nguoi dung: gat SW, nhan BTNL/BTNC/BTNR/BTNU (co mo
//   phong rung phim), doc LED. Tren JA1/JA2 gan EEPROM 24C02 gia lap (0x54)
//   va dien tro keo len. Kiem tra them so START/STOP tren day bus.
//   Luu y: day la MO PHONG, khong phai do tren board that.
//
//   R1: chot thanh ghi 0x10 (BTNL), BTNR ghi 8 byte mau A0..A7 -> 0x10..0x17
//   R2: BTNC doc 8 byte (dung 1 repeated START), SW[2:0] chon tung byte tren LED
//   R3: BTNC ghi 1 byte 3C vao 0x10, cac o khac giu nguyen
//   R4: slave vang mat (0x51) -> LED15 sang, bo dem bi danh dau khong hop le
//   R5: sau loi, doc lai van dung (byte 0 = 3C)
//   R6: BTNU reset -> LED ve 0
//==============================================================================
`timescale 1ns/1ps
module tb_basys3_top_reg;

    logic        clk  = 1'b0;
    logic        btnC = 1'b0, btnU = 1'b0, btnL = 1'b0, btnR = 1'b0;
    logic [15:0] sw   = 16'h0000;
    wire  [15:0] led;
    wire         scl, sda;

    pullup (scl);           // dien tro keo len 4.7k tren board
    pullup (sda);

    always #5 clk = ~clk;   // 100 MHz

    // DB_CNT nho lai (2 us) de mo phong nhanh, tren board that la 10 ms
    basys3_top_reg #(.DB_CNT(200)) dut (
        .clk     (clk),
        .btnC    (btnC),
        .btnU    (btnU),
        .btnL    (btnL),
        .btnR    (btnR),
        .sw      (sw),
        .led     (led),
        .i2c_scl (scl),
        .i2c_sda (sda)
    );

    i2c_slave_model #(.SLAVE_ADDR(7'h54), .MODE(1)) eeprom (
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

    // Nhan mot nut co rung phim: 0 = BTNC, 1 = BTNL, 2 = BTNR
    task automatic set_btn(input int which, input bit v);
        case (which)
            0: btnC = v;
            1: btnL = v;
            default: btnR = v;
        endcase
    endtask

    task automatic press(input int which);
        repeat (4) begin
            set_btn(which, 1'b1); #300;
            set_btn(which, 1'b0); #200;
        end
        set_btn(which, 1'b1); #20_000;      // giu nut 20 us
        repeat (3) begin
            set_btn(which, 1'b0); #300;
            set_btn(which, 1'b1); #200;
        end
        set_btn(which, 1'b0); #20_000;
    endtask

    // Cho LED[14] (done) sang
    task automatic wait_done;
        fork : wd
            begin wait (led[14] == 1'b1); disable wd; end
            begin #3_000_000; $fatal(1, "ERROR: TIMEOUT - cho LED done qua lau"); end
        join
    endtask

    // Dem START (ke ca repeated START) va STOP tren day bus
    integer starts = 0, stops = 0;
    always @(negedge sda) if (scl === 1'b1 && $time > 0) starts++;
    always @(posedge sda) if (scl === 1'b1 && $time > 0) stops++;

    string vcd_file;
    initial begin
        if (!$value$plusargs("VCD=%s", vcd_file)) vcd_file = "tb_basys3_top_reg.vcd";
        $dumpfile(vcd_file);
        $dumpvars(0, btnC, btnU, btnL, btnR, sw, led, scl, sda, dut.u_i2c.state);
    end

    integer s0, p0, k;
    logic [7:0] a, e;               // dia chi o nho / gia tri mong doi
    logic [7:0] snapshot [0:255];

    initial begin
        btnU = 1'b1; #1000; btnU = 1'b0; #1000;
        check(led == 16'h0000, "LED khong ve 0 sau reset");
        for (k = 0; k < 256; k++) snapshot[k] = eeprom.eeprom[k];

        // ---- R1: chot thanh ghi 0x10, ghi 8 byte mau A0..A7 ----
        $display("R1: BTNL chot thanh ghi 0x10; BTNR ghi 8 byte A0..A7");
        sw = {1'b0, 7'h54, 8'h10};
        press(1);
        sw = {1'b0, 7'h54, 8'hA0};
        s0 = starts; p0 = stops;
        press(2);
        wait_done;
        check(led[15] == 1'b0, "R1: LED15 (NACK) sang");
        check(starts - s0 == 1 && stops - p0 == 1,
              $sformatf("R1: %0d START / %0d STOP, mong doi 1/1", starts - s0, stops - p0));
        for (k = 0; k < 8; k++) begin
            a = 8'h10 + k[7:0];
            e = 8'hA0 + k[7:0];
            check(eeprom.eeprom[a] == e, $sformatf("R1: o 0x%h = %h, mong doi %h", a, eeprom.eeprom[a], e));
        end
        check(eeprom.eeprom[8'h0F] == snapshot[8'h0F] && eeprom.eeprom[8'h18] == snapshot[8'h18],
              "R1: ghi tran ra ngoai 0x10..0x17");

        // ---- R2: doc 8 byte, chon tung byte bang SW[2:0] ----
        $display("R2: SW15 = 1, BTNC doc 8 byte; SW[2:0] chon byte hien thi");
        sw = {1'b1, 7'h54, 8'h00};
        s0 = starts; p0 = stops;
        press(0);
        wait_done;
        check(led[15] == 1'b0, "R2: LED15 (NACK) sang");
        check(led[12] == 1'b1, "R2: LED12 (bo dem hop le) khong sang");
        check(starts - s0 == 2 && stops - p0 == 1,
              $sformatf("R2: %0d START / %0d STOP, mong doi 2/1 (co 1 repeated START)", starts - s0, stops - p0));
        check(eeprom.master_ack === 1'b1, "R2: master khong NACK byte cuoi");
        for (k = 0; k < 8; k++) begin
            sw[2:0] = k[2:0]; #100;
            e = 8'hA0 + k[7:0];
            check(led[7:0] == e, $sformatf("R2: byte %0d tren LED = %h, mong doi %h", k, led[7:0], e));
        end

        // ---- R3: ghi 1 byte vao thanh ghi da chot ----
        $display("R3: SW15 = 0, BTNC ghi 1 byte 3C vao thanh ghi 0x10");
        sw = {1'b0, 7'h54, 8'h3C};
        press(0);
        wait_done;
        check(led[15] == 1'b0, "R3: LED15 (NACK) sang");
        check(eeprom.eeprom[8'h10] == 8'h3C, $sformatf("R3: o 0x10 = %h, mong doi 3C", eeprom.eeprom[8'h10]));
        check(eeprom.eeprom[8'h11] == 8'hA1, "R3: o 0x11 bi ghi nham");
        check(led[12] == 1'b1, "R3: lenh ghi lam mat bo dem doc");

        // ---- R4: slave vang mat ----
        $display("R4: dia chi 0x51 (khong co slave) -> LED15 sang");
        sw = {1'b1, 7'h51, 8'h00};
        press(0);
        wait_done;
        check(led[15] == 1'b1, "R4: LED15 khong sang khi sai dia chi");
        check(led[12] == 1'b0, "R4: bo dem van bao hop le sau loi");
        check(scl === 1'b1 && sda === 1'b1, "R4: bus khong ranh sau loi");

        // ---- R5: giao dich hop le sau loi ----
        $display("R5: doc lai 8 byte tu 0x10 sau loi");
        sw = {1'b1, 7'h54, 8'h00};
        press(0);
        wait_done;
        check(led[15] == 1'b0 && led[12] == 1'b1, "R5: doc sau loi khong thanh cong");
        check(led[7:0] == 8'h3C, $sformatf("R5: byte 0 = %h, mong doi 3C", led[7:0]));
        sw[2:0] = 3'd7; #100;
        check(led[7:0] == 8'hA7, $sformatf("R5: byte 7 = %h, mong doi A7", led[7:0]));

        // ---- R6: reset ----
        $display("R6: nhan BTNU");
        btnU = 1'b1; #1000; btnU = 1'b0; #1000;
        check(led == 16'h0000, "R6: LED khong ve 0 sau reset");

`ifdef I2C_ASSERT
        $display("SVA: %0d lan vi pham assertion", dut.u_i2c.u_sva.err_cnt);
        check(dut.u_i2c.u_sva.err_cnt == 0, "co assertion SVA bi vi pham");
`endif

        $display("--------------------------------------------------");
        if (err_cnt == 0) $display("BOARD REG TEST PASSED (%0d kiem tra)", test_cnt);
        else              $display("BOARD REG TEST FAILED: %0d / %0d loi", err_cnt, test_cnt);
        $display("--------------------------------------------------");
        if (err_cnt != 0) $fatal(1, "BOARD REG TEST FAILED: %0d kiem tra bi loi", err_cnt);
        $finish;
    end

    // Bao ve toan bo kich ban, ke ca khi treo truoc wait_done.
    initial begin
        #30_000_000;
        $fatal(1, "ERROR: TIMEOUT - mo phong board bi treo");
    end

endmodule
