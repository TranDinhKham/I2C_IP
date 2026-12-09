// Isolated wire stimulus for the production M1 monitor. No DUT is modified.
// Each malformed waveform must trip its named group, not merely end nonzero.
`timescale 1ns/1ps
module tb_i2c_timing_control;
    reg rst_n=0, scl=1, sda=1;
    string target;
    integer selected_errors;
    i2c_bus_timing_monitor mon(.rst_n(rst_n),.scl(scl),.sda(sda));
    task send_bit(input bit value,input bit master_data,input bit master_ack,input integer index);
        integer low_ns,high_ns,valid_ns;
        low_ns=5000; high_ns=5000; valid_ns=2500;
        if(target=="PERIOD") begin low_ns=4500; high_ns=4500; end
        if(target=="SETUP") begin low_ns=2700; high_ns=7300; end
        if(target=="VD_DAT" && master_data) begin low_ns=6000; valid_ns=4000; end
        if(target=="VD_ACK" && master_ack) begin low_ns=6000; valid_ns=4000; end
        scl=0; #(valid_ns); sda=value; #(low_ns-valid_ns); scl=1;
        if(target=="HOLD" && index==2) begin
            #1000; sda=~value; #100; sda=value; #(high_ns-1100);
        end else #(high_ns);
    endtask
    task byte_bits(input [7:0] value,input bit owner);
        for(integer b=7;b>=0;b--) send_bit(value[b],owner,0,7-b);
    endtask
    initial begin
        if(!$value$plusargs("TARGET=%s",target)) target="GOOD";
        #100; rst_n=1; #10000;
        sda=0; #5000; // START, followed by a controller read address.
        byte_bits(8'hA1,1);
        send_bit(0,0,0,8); // target ACK for address
        byte_bits(8'h55,0); // target read data, ending in 1
        send_bit(0,0,1,8); // controller ACK changes 1->0
        byte_bits(8'hAA,0);
        send_bit(1,0,1,8); // controller final NACK changes 0->1
        scl=0; #2500; sda=0; #2500; scl=1; #5000; sda=1; #5000;
        mon.report();
        // Icarus 12 crashes on a string-valued case expression. Explicit
        // comparisons preserve the same selection without that tool defect.
        if(target=="GOOD") selected_errors=mon.period_errors+mon.setup_errors+mon.hold_errors+mon.vd_dat_errors+mon.vd_ack_errors;
        else if(target=="PERIOD") selected_errors=mon.period_errors;
        else if(target=="SETUP") selected_errors=mon.setup_errors;
        else if(target=="HOLD") selected_errors=mon.hold_errors;
        else if(target=="VD_DAT") selected_errors=mon.vd_dat_errors;
        else if(target=="VD_ACK") selected_errors=mon.vd_ack_errors;
        else $fatal(1,"UNKNOWN_TARGET");
        if(target=="GOOD") begin
            if(selected_errors!=0 || mon.period_n==0 || mon.setup_n==0 || mon.hold_n==0 || mon.vd_dat_n==0 || mon.vd_ack_n==0)
                $fatal(1,"TIMING_GOOD_CONTROL_FAILED");
            $display("TIMING_GOOD_CONTROL_PASSED"); $finish;
        end else begin
            if(selected_errors==0) $fatal(2,"TIMING_CONTROL_MISSED target=%s",target);
            $display("TIMING_CONTROL_DETECTED target=%s target_errors=%0d",target,selected_errors);
            $fatal(1,"EXPECTED_TIMING_CONTROL_FAILURE target=%s",target);
        end
    end
endmodule
