// X010: pin-level board stimulus, same 10 ms debounce as the X009 bitstream.
`timescale 1ns/1ps
module tb_board_xsim;
reg clk=0,btnC=0,btnU=0;
reg [15:0] sw=0;
reg [2:0] scenario=0;
wire [15:0] led;
tri1 scl,sda;
always #5 clk=~clk;
basys3_top dut(.clk(clk),.btnC(btnC),.btnU(btnU),.sw(sw),.led(led),.i2c_scl(scl),.i2c_sda(sda));
i2c_slave_model #(.SLAVE_ADDR(7'h50),.INIT_DATA(8'h00)) slave(.scl(scl),.sda(sda));
integer checks=0,errors=0,starts=0,stops=0,nbytes_bus=0,bitpos=0;
reg monitor_en=0,bus_active=0;
reg [7:0] shift=0;
reg [7:0] bus_bytes[0:7];reg bus_acks[0:7];
task ck(input logic cond,input string label);
begin checks++;if(cond!==1'b1)begin errors++;$display("ERROR: %s at %0t",label,$time);end else $display("CHECK_PASS: %s",label);end
endtask
always @(negedge sda)if(monitor_en && scl===1'b1)begin starts++;bus_active=1;bitpos=0;shift=0;$display("BUS_START time_us=%0.3f",$realtime/1000.0);end
always @(posedge sda)if(monitor_en && scl===1'b1)begin stops++;bus_active=0;bitpos=0;$display("BUS_STOP time_us=%0.3f",$realtime/1000.0);end
always @(posedge scl)if(monitor_en && bus_active)begin
 if(bitpos<8)begin shift={shift[6:0],sda};bitpos++;end
 else begin bus_bytes[nbytes_bus%8]=shift;bus_acks[nbytes_bus%8]=sda;nbytes_bus++;bitpos=0;
 $display("BUS_BYTE value=%h ack=%b time_us=%0.3f",shift,sda,$realtime/1000.0);end
end
task press_btnC;
begin
 repeat(4)begin btnC=1;#300;btnC=0;#200;end
 btnC=1;#11_000_000; // 11 ms > actual 10 ms debounce
 repeat(3)begin btnC=0;#300;btnC=1;#200;end
 btnC=0;#11_000_000; // let button level return to zero before next press
end
endtask
task observe(input string label);
begin $display("BOARD_OBSERVE %s time_us=%0.3f sw=%h led=%h scl=%b sda=%b",label,$realtime/1000.0,sw,led,scl,sda);end
endtask
initial begin
 $display("BOARD_XSIM DB_CNT=1000000 CLK_NS=10 BUTTON_HOLD_MS=11");
 btnU=1;#10_000;btnU=0;#10_000;
 ck(led===16'h0000,"initial reset clears every LED");monitor_en=1;
 scenario=1;sw=16'h505a;observe("B1_WRITE_BEGIN");press_btnC;#1000;
 ck(led[15:13]===3'b010,"B1 done, idle and no ACK error");
 ck(slave.mem===8'h5a,"B1 target received 5A");
 ck(starts==1 && stops==1,"B1 bounce produces only one bus transaction");
 ck(scl===1 && sda===1,"B1 bus idle");observe("B1_WRITE_END");
 scenario=2;sw=16'hd05a;observe("B2_READ_BEGIN");press_btnC;#1000;
 ck(led===16'h405a,"B2 LED shows read byte 5A, done and no error");
 ck(slave.rd_cnt==1 && slave.master_ack===1,"B2 exactly one bus byte and final master NACK");
 ck(starts==2 && stops==2 && scl===1 && sda===1,"B2 transaction count and bus idle");observe("B2_READ_END");
 scenario=3;sw=16'h5133;observe("B3_NACK_BEGIN");press_btnC;#1000;
 ck(led[15:13]===3'b110,"B3 missing address sets error and done, remains idle");
 ck(slave.mem===8'h5a,"B3 does not alter target 50");
 ck(starts==3 && stops==3 && scl===1 && sda===1,"B3 transaction count and bus idle");observe("B3_NACK_END");
 ck(nbytes_bus==5,"wire monitor decoded exactly five byte/ACK groups");
 ck(bus_bytes[0]===8'ha0 && bus_acks[0]===0 && bus_bytes[1]===8'h5a && bus_acks[1]===0,"wire B1 A0 ACK then 5A ACK");
 ck(bus_bytes[2]===8'ha1 && bus_acks[2]===0 && bus_bytes[3]===8'h5a && bus_acks[3]===1,"wire B2 A1 ACK then 5A final NACK");
 ck(bus_bytes[4]===8'ha2 && bus_acks[4]===1,"wire B3 A2 address NACK");
 scenario=4;btnU=1;#10_000;btnU=0;#10_000;
 ck(led===16'h0000,"B4 reset clears read byte and status LEDs");observe("B4_RESET_END");
`ifdef I2C_ASSERT
 $display("SVA: %0d violations",dut.u_i2c.u_sva.err_cnt);
 ck(dut.u_i2c.u_sva.err_cnt==0,"RTL safety checker has no violations");
`endif
 $display("BOARD_XSIM_RESULT checks=%0d errors=%0d transactions=%0d bytes=%0d",checks,errors,starts,nbytes_bus);
 if(errors)$fatal(1,"BOARD_XSIM_FAILED");
 $display("BOARD_XSIM_PASSED");$finish;
end
initial begin #100_000_000;$fatal(1,"BOARD_XSIM_TIMEOUT");end
endmodule
