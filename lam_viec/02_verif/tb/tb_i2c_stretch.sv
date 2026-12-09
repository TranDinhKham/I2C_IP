// X007: bus-triggered finite stalls at address, ACK, register, read and STOP.
// No DUT state/phase is used to trigger or judge waiting/recovery.
`timescale 1ns/1ps
module stretch_case #(parameter SYS=100000000, parameter real CLK_NS=10.0,
                      parameter EDGE=4)(output reg finished=0, output reg passed=0);
localparam QDIV=SYS/400000;
localparam integer HOLD_CYCLES=2000000.0/CLK_NS; // 2 ms > entire unstalled 2-byte read
reg clk=0,rst_n=0,start=0,hold_scl=0;
wire scl_oe,sda_oe,busy,done,ack_err,rdata_valid;
wire [7:0] rdata;
tri1 scl,sda;
assign scl=(scl_oe || hold_scl)?1'b0:1'bz;
assign sda=sda_oe?1'b0:1'bz;
always #(CLK_NS/2.0) clk=~clk;
i2c_master #(.SYS_CLK_HZ(SYS)) dut(.clk(clk),.rst_n(rst_n),.start(start),
 .rw(1'b1),.slave_addr(7'h50),.use_reg(1'b1),.reg_addr(8'h12),.nbytes(8'd2),
 .wdata(8'h00),.scl_i(scl),.scl_oe(scl_oe),.sda_i(sda),.sda_oe(sda_oe),
 .busy(busy),.done(done),.ack_err(ack_err),.rdata(rdata),.rdata_valid(rdata_valid),.wdata_taken());
i2c_slave_model #(.SLAVE_ADDR(7'h50),.MODE(1)) slave(.scl(scl),.sda(sda));
i2c_func_cov #(.TAG("stretch")) fcov(.clk(dut.clk),.rst_n(dut.rst_n),.start(dut.start),.busy(dut.busy),.rw(dut.rw),.use_reg(dut.use_reg),.nbytes(dut.nbytes),.wdata(dut.wdata),.wdata_taken(dut.wdata_taken),.rdata(dut.rdata),.rdata_valid(dut.rdata_valid),.ack_err(dut.ack_err),.state(dut.state),.stretch(dut.stretch),.rw_r(dut.rw_r),.reg_phase(dut.reg_phase),.byte_cnt(dut.byte_cnt)); // functional coverage (02_verif/tb/i2c_func_cov.sv)
integer checks=0,errors=0,starts=0,stops=0,rises=0,done_count=0,valid_count=0;
reg [7:0] captured[0:3];
always @(negedge sda) if(rst_n && scl===1) starts++;
always @(posedge sda) if(rst_n && scl===1) stops++;
always @(posedge scl) if(rst_n) rises++;
always @(posedge clk) if(rst_n) begin
 if(done===1) done_count++;
 if(rdata_valid===1) begin captured[valid_count%4]=rdata; valid_count++; end
end
task ck(input logic condition,input string label);
begin checks++;if(condition!==1'b1)begin errors++;$display("ERROR QDIV=%0d edge=%0d %s",QDIV,EDGE,label);end end
endtask
integer saved_rises,saved_done,cycles;
initial begin
 repeat(8) @(negedge clk);rst_n=1;repeat(10) @(negedge clk);
 start=1;@(negedge clk);start=0;
 // EDGE counts actual SCL falling edges from the valid START.
 repeat(EDGE) @(negedge scl);
 @(negedge clk);hold_scl=1;
 repeat(10*QDIV+10) @(negedge clk);
 saved_rises=rises;saved_done=done_count;
 repeat(HOLD_CYCLES) @(negedge clk);
 ck(starts>=1,"valid START occurred before stall");
 ck(scl===0 && scl_oe===0,"target holds SCL while master releases it");
 ck(rises==saved_rises && done_count==saved_done && done_count==0 && busy===1,
    "no bus clock or early completion during long hold");
 hold_scl=0;cycles=0;
 while(done_count==0 && cycles<600*QDIV+1000)begin @(negedge clk);cycles++;end
 repeat(8*QDIV+10) @(negedge clk);
 ck(done_count==1 && ack_err===0,"one successful completion after release");
 ck(valid_count==2 && slave.rd_cnt==2,"exactly two host and bus read bytes");
 ck(captured[0]===8'hed && captured[1]===8'hec,"independent expected EEPROM payload");
 ck(slave.master_ack===1,"target observed final master NACK");
 ck(starts==2 && stops==1,"one START, one repeated START, one STOP");
 ck(busy===0 && scl===1 && sda===1,"bus and master idle after release");
 ck(dut.u_sva.err_cnt==0,"15 safety assertions have no violation");
 $display("STRETCH_RESULT QDIV=%0d edge=%0d checks=%0d errors=%0d transactions=1 hold_ns=2000000 sva=%0d",QDIV,EDGE,checks,errors,dut.u_sva.err_cnt);
 passed=(errors==0);finished=1;
end
endmodule

module stretch_probe;
wire [23:0] finished,passed;
for(genvar q=0;q<3;q++)begin:configs
 for(genvar p=0;p<8;p++)begin:positions
  // Address bit / address ACK / register bit / register ACK before Sr /
  // read address / read data / intermediate master ACK / final NACK -> STOP.
  localparam EDGE=(p==0)?4:(p==1)?10:(p==2)?14:(p==3)?19:
                  (p==4)?24:(p==5)?32:(p==6)?38:47;
  localparam SYS=(q==0)?400000:(q==1)?800000:100000000;
  localparam real PERIOD=(q==0)?2500.0:(q==1)?1250.0:10.0;
  stretch_case #(.SYS(SYS),.CLK_NS(PERIOD),.EDGE(EDGE)) c(finished[q*8+p],passed[q*8+p]);
 end
end
initial begin
 $dumpfile("stretch_probe.vcd");
 $dumpvars(0,configs[0].positions[0].c.scl,configs[0].positions[0].c.sda,
  configs[0].positions[0].c.hold_scl,configs[0].positions[0].c.busy,configs[0].positions[0].c.done);
 wait(&finished);
 if(passed!==24'hffffff)$fatal(1,"STRETCH_PROBE_FAILED");
 $display("STRETCH_PROBE_PASSED cases=24 checks=240 transactions=24");$finish;
end
initial begin #10000000;$fatal(1,"STRETCH_PROBE_TIMEOUT");end
endmodule
