// tb_wave.sv - small bench used only to dump waveforms for the report figures.
// Same DUT (rtl/i2c_master.v) and slave model (tb/i2c_slave_model.v) as the main testbench.
`timescale 1ns/1ps
module tb_wave;
    parameter integer I2C_FREQ = 100_000;
    reg clk = 1'b0, rst_n = 1'b0;
    always #5 clk = ~clk;

    reg        start = 1'b0, rw = 1'b0;
    reg  [6:0] dev_addr = 7'd0;
    reg  [7:0] reg_addr = 8'd0, wdata = 8'd0;
    wire [7:0] rdata;
    wire       busy, done, nack;
    wire scl, sda;
    pullup (scl);
    pullup (sda);

    i2c_master #(.CLK_FREQ(100_000_000), .I2C_FREQ(I2C_FREQ)) dut (
        .clk(clk), .rst_n(rst_n), .start(start), .rw(rw), .dev_addr(dev_addr),
        .reg_addr(reg_addr), .wdata(wdata), .rdata(rdata), .busy(busy), .done(done),
        .nack(nack), .scl(scl), .sda(sda));
    i2c_slave_model #(.ADDR(7'h50)) slave (.scl(scl), .sda(sda));

    task txn(input bit r, input [6:0] d, input [7:0] ra, input [7:0] wd);
        @(posedge clk);
        rw <= r; dev_addr <= d; reg_addr <= ra; wdata <= wd; start <= 1'b1;
        @(posedge clk);
        start <= 1'b0;
        do @(posedge clk); while (!done);
        $display("%0t ns: %s dev=%02h reg=%02h wdata=%02h -> nack=%0b rdata=%02h",
                 $time, r ? "READ " : "WRITE", d, ra, wd, nack, rdata);
        repeat (200) @(posedge clk);                 // 2 us gap between transactions
    endtask

    initial begin
        $dumpfile("wave_fig.vcd");
        $dumpvars(1, tb_wave);
        $dumpvars(0, dut.state, dut.ph, dut.bit_idx, dut.scl_low, dut.sda_low, dut.sda_sample,
                     dut.scl_in, dut.cnt);
        $dumpvars(0, slave.scl_low, slave.sda_low);
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (100) @(posedge clk);
        $display("%0t ns: write start", $time);
        txn(1'b0, 7'h50, 8'h10, 8'h5A);              // write 0x5A to reg 0x10
        $display("%0t ns: read start", $time);
        txn(1'b1, 7'h50, 8'h10, 8'h00);              // read reg 0x10 (repeated START)
        $display("%0t ns: nack start", $time);
        txn(1'b0, 7'h51, 8'h20, 8'h33);              // wrong address -> NACK
        slave.stretch_ns = 20_000;
        $display("%0t ns: stretch start", $time);
        txn(1'b0, 7'h50, 8'h22, 8'hC3);              // write with 20 us clock stretching
        slave.stretch_ns = 0;
        $finish;
    end
endmodule
