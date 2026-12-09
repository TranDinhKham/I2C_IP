
`timescale 1ns/1ps
module param_case #(parameter SYS=100000000,parameter real CLK_NS=10.0)(output reg finished=0,output reg passed=0);
localparam QDIV=SYS/(4*100000);
reg clk=0,rst_n=0,start=0,rw=0;
reg [6:0] slave_addr=7'h50;
reg [7:0] wdata=0;
wire [7:0] rdata;
wire busy,done,ack_err,scl_oe,sda_oe,rdata_valid;
tri1 scl,sda;
assign scl=scl_oe?1'b0:1'bz;
assign sda=sda_oe?1'b0:1'bz;
always #(CLK_NS/2.0)clk=~clk;
i2c_master #(.SYS_CLK_HZ(SYS),.I2C_HZ(100000))dut(.clk(clk),.rst_n(rst_n),.start(start),.rw(rw),.slave_addr(slave_addr),.use_reg(1'b0),.reg_addr(8'h0),.nbytes(8'd1),.wdata(wdata),.rdata(rdata),.rdata_valid(rdata_valid),.wdata_taken(),.busy(busy),.done(done),.ack_err(ack_err),.scl_i(scl),.sda_i(sda),.scl_oe(scl_oe),.sda_oe(sda_oe));
i2c_slave_model #(.SLAVE_ADDR(7'h50),.STRETCH_NS(20000))slave(.scl(scl),.sda(sda));
i2c_func_cov #(.TAG("param")) fcov(.clk(dut.clk),.rst_n(dut.rst_n),.start(dut.start),.busy(dut.busy),.rw(dut.rw),.use_reg(dut.use_reg),.nbytes(dut.nbytes),.wdata(dut.wdata),.wdata_taken(dut.wdata_taken),.rdata(dut.rdata),.rdata_valid(dut.rdata_valid),.ack_err(dut.ack_err),.state(dut.state),.stretch(dut.stretch),.rw_r(dut.rw_r),.reg_phase(dut.reg_phase),.byte_cnt(dut.byte_cnt)); // functional coverage (02_verif/tb/i2c_func_cov.sv)
integer errors=0,checks=0,valid_count=0,transactions=0;
reg[7:0] captured;
always @(posedge clk)if(rdata_valid)begin valid_count++;captured=rdata;end
task ck(input logic condition,input string what);
begin checks++;if(condition!==1)begin errors++;$display("[FAIL] QDIV=%0d %s t=%0t",QDIV,what,$time);end end endtask
task transfer(input bit read_cmd,input [6:0] addr,input [7:0] value);
integer timeout_cycles,reads_before;
begin
 reads_before=valid_count;transactions++;
 @(negedge clk);rw=read_cmd;slave_addr=addr;wdata=value;start=1;
 @(negedge clk);start=0;
 timeout_cycles=0;
 while(done!==1 && timeout_cycles<QDIV*300+1000)begin @(negedge clk);timeout_cycles++;end
 ck(done===1,"bounded transaction completed");ck(ack_err===(addr!=7'h50),"address ACK/NACK is correct");
 if(addr==7'h50)begin
  if(read_cmd)begin
   ck(valid_count==reads_before+1,"one read-valid pulse");ck(captured===value,$sformatf("payload matches scoreboard got=%h expected=%h",captured,value));ck(slave.master_ack===1,"final master NACK observed by target");
  end else ck(slave.mem===value,"write data arrived at target");
 end else ck(valid_count==reads_before,"NACK returns no payload");
 repeat(6*QDIV+10)@(negedge clk);
 ck(busy===0 && scl===1 && sda===1,"bus and master return idle");
end endtask
initial begin
 repeat(8)@(negedge clk);rst_n=1;repeat(6*QDIV+10)@(negedge clk);
 transfer(0,7'h50,8'h00);transfer(1,7'h50,8'h00);
 transfer(0,7'h50,8'hff);transfer(1,7'h50,8'hff);
 transfer(0,7'h50,8'h55);transfer(1,7'h50,8'h55);
 transfer(0,7'h50,8'haa);transfer(1,7'h50,8'haa);
 transfer(1,7'h23,8'h00);
 ck(dut.u_sva.err_cnt==0,"no assertion violations");
 $display("PARAM_PROBE_RESULT QDIV=%0d SYS=%0d checks=%0d errors=%0d transactions=%0d sva=%0d",QDIV,SYS,checks,errors,transactions,dut.u_sva.err_cnt);
 passed=(errors==0);finished=1;
end
endmodule
module param_probe;
wire[2:0]finished,passed;
param_case #(.SYS(400000),.CLK_NS(2500.0))q1(finished[0],passed[0]);
param_case #(.SYS(800000),.CLK_NS(1250.0))q2(finished[1],passed[1]);
param_case #(.SYS(100000000),.CLK_NS(10.0))q250(finished[2],passed[2]);
initial begin wait(&finished);if(passed!==3'b111)$fatal(1,"PARAM_FUNCTIONAL_PROBE_FAILED");$display("PARAM_FUNCTIONAL_PROBE_PASSED");$finish;end
initial begin #10000000;$fatal(1,"PARAM_PROBE_TIMEOUT");end
endmodule
