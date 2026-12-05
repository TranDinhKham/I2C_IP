`timescale 1ns/1ps
module tb_foreign;
  logic PCLK=0, PRESETn;
  always #5 PCLK = ~PCLK;
  logic PSEL=0, PENABLE=0, PWRITE=0; logic [4:0] PADDR=0; logic [7:0] PWDATA=0; wire [7:0] PRDATA; wire PREADY, PSLVERR, irq;
  wire scl_oe, sda_oe;
  logic s_sda_low=0, x_scl_low=0, x_sda_low=0;
  wire scl = ~(scl_oe | x_scl_low);
  wire sda = ~(sda_oe | s_sda_low | x_sda_low);
  i2c_master_top dut(.PCLK, .PRESETn, .PSEL, .PENABLE, .PWRITE, .PADDR, .PWDATA, .PRDATA, .PREADY, .PSLVERR, .irq,
                     .scl_i(scl), .sda_i(sda), .scl_oe, .sda_oe);

  task automatic apb_wr(input [4:0] a, input [7:0] d);
    @(posedge PCLK); #1 PSEL=1; PENABLE=0; PWRITE=1; PADDR=a; PWDATA=d;
    @(posedge PCLK); #1 PENABLE=1;
    @(posedge PCLK); #1 PSEL=0; PENABLE=0; PWRITE=0;
  endtask
  task automatic apb_rd(input [4:0] a, output [7:0] d);
    @(posedge PCLK); #1 PSEL=1; PENABLE=0; PWRITE=0; PADDR=a;
    @(posedge PCLK); #1 PENABLE=1;
    @(posedge PCLK); d = PRDATA; #1 PSEL=0; PENABLE=0;
  endtask
  task automatic wait_tip();
    logic [7:0] s; do apb_rd(5'h10, s); while (s[1]);
  endtask

  // ---------------- simple write-only slave (ACKs everything) ----------------
  int bitn = -1; bit slave_en = 1;
  always @(negedge sda) if (scl===1'b1) bitn = 0;          // START / Sr
  always @(posedge sda) if (scl===1'b1) bitn = -1;         // STOP
  always @(negedge scl) if (slave_en && bitn >= 0) begin
    if (bitn == 8) begin #50 s_sda_low = 1; end
    else if (bitn == 9) begin #50 s_sda_low = 0; bitn = 0; end
  end
  always @(posedge scl) if (bitn >= 0 && bitn < 9) bitn++;
  // fix: count bits: after 8 rising edges, falling edge -> ACK ; 9th rising, falling -> release
  // ---------------- bus monitor ----------------
  realtime t_sf=0, t_sr=0, t_start=0, t_stop=-1, t_sdaoe=0;
  realtime min_low=1e9, min_high=1e9, min_hdsta=1e9, min_susta=1e9, min_susto=1e9, min_buf=1e9, min_hddat=1e9, max_hddat=0, min_sudat=1e9;
  bit busy_bus=0, in_meas=0;
  always @(negedge scl) begin t_sf=$realtime; if (in_meas && busy_bus && t_sr>0) min_high = (t_sf-t_sr<min_high)?t_sf-t_sr:min_high;
    if (in_meas && t_start>0 && t_start>t_sr) begin min_hdsta = (t_sf-t_start<min_hdsta)?t_sf-t_start:min_hdsta; end end
  always @(posedge scl) begin t_sr=$realtime; if (in_meas && busy_bus && t_sf>0) min_low = (t_sr-t_sf<min_low)?t_sr-t_sf:min_low;
    if (in_meas && t_sdaoe>t_sf) min_sudat = (t_sr-t_sdaoe<min_sudat)?t_sr-t_sdaoe:min_sudat; end
  always @(negedge sda) if (scl===1) begin t_start=$realtime; busy_bus=1;
    if (in_meas && t_sr>t_sf && t_sr > t_stop) min_susta=(t_start-t_sr<min_susta)?t_start-t_sr:min_susta; // Sr: scl rose after last fall
    if (in_meas && t_stop>0) min_buf=(t_start-t_stop<min_buf)?t_start-t_stop:min_buf; end
  always @(posedge sda) if (scl===1 && $realtime>0) begin t_stop=$realtime; busy_bus=0;
    if (in_meas) min_susto=(t_stop-t_sr<min_susto)?t_stop-t_sr:min_susto; end
  always @(sda_oe) if (scl_oe && $realtime>0) begin t_sdaoe=$realtime; if (in_meas) begin
      min_hddat=(t_sdaoe-t_sf<min_hddat)?t_sdaoe-t_sf:min_hddat; end end

  logic [7:0] st;
  task automatic run_txn(input [15:0] prer);
    apb_wr(5'h08, 8'h00); apb_wr(5'h00, prer[7:0]); apb_wr(5'h04, prer[15:8]); apb_wr(5'h08, 8'h80);
    min_low=1e9; min_high=1e9; min_hdsta=1e9; min_susta=1e9; min_susto=1e9; min_buf=1e9; min_hddat=1e9; min_sudat=1e9; in_meas=1; t_stop=-1;
    apb_wr(5'h0C, 8'hA0); apb_wr(5'h10, 8'h90); wait_tip();     // S addr+W
    apb_wr(5'h0C, 8'h5A); apb_wr(5'h10, 8'h10); wait_tip();     // data
    apb_wr(5'h0C, 8'hA1); apb_wr(5'h10, 8'h90); wait_tip();     // Sr addr
    apb_wr(5'h0C, 8'h00); apb_wr(5'h10, 8'h50); wait_tip();     // data + P (slave ACKs)
    apb_wr(5'h0C, 8'hA0); apb_wr(5'h10, 8'hD0); wait_tip();     // S addr + P  (tBUF from own STOP)
    in_meas=0; apb_rd(5'h10, st);
    $display("PRER=%0d STATUS=%h  tLOW=%0t tHIGH=%0t tHD;STA=%0t tSU;STA=%0t tSU;STO=%0t tBUF=%0t tHD;DAT(min)=%0t tSU;DAT=%0t (ns)",
      prer, st, min_low, min_high, min_hdsta, min_susta, min_susto, min_buf, min_hddat, min_sudat);
  endtask

  // foreign master: START then free-running 100 kHz clock, SDA released (sends 1s)
  bit fclk_run=0;
  initial forever begin @(posedge fclk_run); while (fclk_run) begin #5us x_scl_low=1; #5us x_scl_low=0; end end
  always @(posedge sda_oe) $display("%0t ns: core sda_oe 0->1 (state=%0d) bus scl=%b scl_f=%b  owner=%b busy=%b", $realtime/1000, dut.bit_state, scl, dut.scl_f, dut.bus_owner, dut.bus_busy);
  always @(posedge dut.bit_al) $display("%0t ns: core al pulse (state before=%0d)", $realtime/1000, dut.bit_state);
  initial begin
    logic [7:0] s;
    slave_en = 0;
    PRESETn = 1'bx; #1 PRESETn = 0; #50 @(posedge PCLK); #1 PRESETn = 1;
    repeat (20) @(posedge PCLK);
    apb_wr(5'h08, 8'h80);                     // EN=1, PRER=199
    #2us x_sda_low = 1; #3us; fclk_run = 1;   // foreign START, then clock
    #12us x_sda_low = 0;                      // (released during low phase: sends 1s)
    apb_rd(5'h10, s); $display("%0t ns: busy after foreign START = %b", $realtime/1000, s[6]);
    apb_wr(5'h08, 8'h00); apb_wr(5'h08, 8'h80);
    apb_rd(5'h10, s); $display("%0t ns: busy after EN toggle = %b", $realtime/1000, s[6]);
    apb_wr(5'h0C, 8'hA0); apb_wr(5'h10, 8'h90);
    apb_rd(5'h10, s); $display("%0t ns: STA|WR written, STATUS=%b (TIP=%b AL=%b)", $realtime/1000, s, s[1], s[5]);
    #30us; apb_rd(5'h10, s); $display("%0t ns: STATUS=%b owner=%b", $realtime/1000, s, dut.bus_owner);
    $finish;
  end
endmodule
