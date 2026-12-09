// X007 replay: external bus-clear driver below belongs only to this testbench.

`timescale 1ns/1ps
module reset_probe;
reg clk=0,rst_n=0,start=0,rw=1,use_reg=0;
reg [6:0] slave_addr=7'h51;
reg [7:0] reg_addr=0,nbytes=1,wdata=0;
wire busy,done,ack_err,wdata_taken,rdata_valid,scl_oe,sda_oe;
wire [7:0] rdata;
tri1 scl,sda;
reg clear_scl=0;
assign scl=(scl_oe||clear_scl)?1'b0:1'bz;
assign sda=sda_oe?1'b0:1'bz;
always #5 clk=~clk;
i2c_master dut(.clk(clk),.rst_n(rst_n),.start(start),.rw(rw),.slave_addr(slave_addr),.use_reg(use_reg),.reg_addr(reg_addr),.nbytes(nbytes),.wdata(wdata),.wdata_taken(wdata_taken),.rdata(rdata),.rdata_valid(rdata_valid),.busy(busy),.done(done),.ack_err(ack_err),.scl_i(scl),.scl_oe(scl_oe),.sda_i(sda),.sda_oe(sda_oe));
i2c_slave_model #(.SLAVE_ADDR(7'h50),.INIT_DATA(8'h00)) zero_slave(.scl(scl),.sda(sda));
i2c_slave_model #(.SLAVE_ADDR(7'h51),.INIT_DATA(8'hff)) ones_slave(.scl(scl),.sda(sda));
i2c_func_cov #(.TAG("reset")) fcov(.clk(dut.clk),.rst_n(dut.rst_n),.start(dut.start),.busy(dut.busy),.rw(dut.rw),.use_reg(dut.use_reg),.nbytes(dut.nbytes),.wdata(dut.wdata),.wdata_taken(dut.wdata_taken),.rdata(dut.rdata),.rdata_valid(dut.rdata_valid),.ack_err(dut.ack_err),.state(dut.state),.stretch(dut.stretch),.rw_r(dut.rw_r),.reg_phase(dut.reg_phase),.byte_cnt(dut.byte_cnt)); // functional coverage (02_verif/tb/i2c_func_cov.sv)
integer errors=0,checks=0;
task ck(input logic condition,input string label);
begin checks++;if(condition!==1)begin errors++;$display("[FAIL] %s",label);end else $display("[PASS] %s",label);end endtask
task begin_read(input [6:0] addr);
begin @(negedge clk);slave_addr=addr;start=1;@(negedge clk);start=0;end endtask
task abort_read(input [6:0] addr,input bit stuck_expected);
begin
 begin_read(addr);
 wait(dut.state==6 && dut.bit_cnt==4 && dut.phase==1 && scl===1);
 @(negedge clk);rst_n=0;
 repeat(5)@(negedge clk);
 ck(busy===0 && scl_oe===0 && sda_oe===0,"reset makes master idle and releases both drivers");
 ck(scl===1,"SCL rises after reset");
 if(stuck_expected)ck(sda===0 && zero_slave.sda_oe===1,"SDA remains low because independent slave is still sending zero");
 else ck(sda===1,"SDA is high when slave was sending one");
 rst_n=1;repeat(1000)@(negedge clk);
 if(stuck_expected)ck(sda===0,"master reset alone does not clear slave-held SDA");
 $display("RESET_OBSERVATION addr=%h stuck_expected=%b scl=%b sda=%b master_state=%0d slave_state=%0d",addr,stuck_expected,scl,sda,dut.state,zero_slave.state);
end endtask
initial begin
 $dumpfile("reset_probe.vcd");$dumpvars(0,scl,sda,rst_n,start,busy,done,slave_addr,scl_oe,sda_oe,dut.state,zero_slave.state,zero_slave.sda_oe,clear_scl);
 repeat(10)@(negedge clk);rst_n=1;repeat(1000)@(negedge clk);
 abort_read(7'h51,0);abort_read(7'h50,1);
 for(integer i=0;i<9;i++)begin clear_scl=1;#5000;clear_scl=0;#5000;end
 ck(sda===1 && scl===1,"external nine-clock bus clear releases SDA in this slave model");
 begin_read(7'h50);wait(done);@(negedge clk);
 ck(ack_err===0 && rdata===0,"normal read succeeds after external bus clear");
 ck(dut.u_sva.err_cnt==0,"existing 15 assertions report no violations in reset experiment");
 $display("RESET_PROBE_SUMMARY checks=%0d errors=%0d sva=%0d",checks,errors,dut.u_sva.err_cnt);
 if(errors)$fatal(1,"RESET_PROBE_FAILED");$display("RESET_PROBE_PASSED");$finish;
end
initial begin #2000000;$fatal(1,"RESET_PROBE_TIMEOUT");end
endmodule
