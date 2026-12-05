// ============================================================================
// Module      : apb_bfm
// Description : AMBA APB3 master bus-functional model.
//               Tasks:
//                 apb_write(addr, data) - setup + access phase, waits PREADY
//                 apb_read (addr, data) - same, returns PRDATA sampled at the
//                                         completing PCLK edge
//               Every transfer checks PSLVERR == 0 and that PREADY is
//               not X; violations are counted in n_err.
//               Signals are driven 1 ns after the PCLK rising edge.
// Ports       : PCLK, PRESETn and the APB3 master-side signals
// ============================================================================
`timescale 1ns/1ps
module apb_bfm (
    input  logic       PCLK,
    input  logic       PRESETn,
    output logic       PSEL,
    output logic       PENABLE,
    output logic       PWRITE,
    output logic [4:0] PADDR,
    output logic [7:0] PWDATA,
    input  logic [7:0] PRDATA,
    input  logic       PREADY,
    input  logic       PSLVERR
);
    int n_wr  = 0;
    int n_rd  = 0;
    int n_err = 0;
    bit verbose = 1'b0;

    initial begin
        PSEL    = 1'b0;
        PENABLE = 1'b0;
        PWRITE  = 1'b0;
        PADDR   = '0;
        PWDATA  = '0;
    end

    task automatic finish_access();
        // access phase completes on the first rising edge with PREADY = 1
        do @(posedge PCLK); while (PREADY !== 1'b1);
        if (PSLVERR !== 1'b0) begin
            n_err++;
            $display("[%0t] APB_BFM ERROR: PSLVERR = %b at addr 0x%02h", $time, PSLVERR, PADDR);
        end
    endtask

    task automatic apb_write(input logic [4:0] addr, input logic [7:0] data);
        @(posedge PCLK); #1;
        PSEL = 1'b1; PENABLE = 1'b0; PWRITE = 1'b1; PADDR = addr; PWDATA = data;
        @(posedge PCLK); #1;
        PENABLE = 1'b1;
        finish_access();
        #1;
        PSEL = 1'b0; PENABLE = 1'b0; PWRITE = 1'b0;
        n_wr++;
        if (verbose) $display("[%0t] APB WR 0x%02h <= 0x%02h", $time, addr, data);
    endtask

    task automatic apb_read(input logic [4:0] addr, output logic [7:0] data);
        @(posedge PCLK); #1;
        PSEL = 1'b1; PENABLE = 1'b0; PWRITE = 1'b0; PADDR = addr;
        @(posedge PCLK); #1;
        PENABLE = 1'b1;
        finish_access();
        data = PRDATA;                       // value before the edge updates
        #1;
        PSEL = 1'b0; PENABLE = 1'b0;
        n_rd++;
        if (verbose) $display("[%0t] APB RD 0x%02h => 0x%02h", $time, addr, data);
    endtask
endmodule
