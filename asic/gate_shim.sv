//==============================================================================
// File      : gate_shim.sv
// Mo ta     : Vo boc (shim) de chay testbench RTL tb_i2c_master tren NETLIST
//             mac cong Sky130 ma KHONG sua testbench.
//
//   - Module nay mang dung ten va tham so cua RTL (i2c_master), ben trong goi
//     netlist (da doi ten thanh i2c_master_gate boi run_frontend.py).
//   - Netlist khong co tham so: chi chap nhan cau hinh da tong hop
//     (100 MHz / 100 kHz), cau hinh khac -> $fatal.
//   - Testbench doc mot so tin hieu ben trong (dut.state, dut.bit_cnt, ...):
//     lay lai tu cac net trong netlist (ten thanh ghi duoc giu khi tong hop).
//   - Gan lai bo kiem tra SVA (rtl/i2c_master_sva.sv) len cac net cua netlist
//     -> 15 assertion kiem tra ca netlist.
//   - SCAN_NETLIST: netlist co scan chain, buoc scan_en = 0 (che do chuc nang).
//==============================================================================
`timescale 1ns/1ps
module i2c_master #(
    parameter integer SYS_CLK_HZ = 100_000_000,
    parameter integer I2C_HZ     = 100_000
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start,
    input  wire       rw,
    input  wire [6:0] slave_addr,
    input  wire       use_reg,
    input  wire [7:0] reg_addr,
    input  wire [7:0] nbytes,
    input  wire [7:0] wdata,
    output wire       wdata_taken,
    output wire [7:0] rdata,
    output wire       rdata_valid,
    output wire       busy,
    output wire       done,
    output wire       ack_err,
    input  wire       scl_i,
    output wire       scl_oe,
    input  wire       sda_i,
    output wire       sda_oe
);
    initial begin
        if (SYS_CLK_HZ != 100_000_000 || I2C_HZ != 100_000)
            $fatal(1, "GATE_SHIM: netlist chi tong hop cho SYS_CLK_HZ=100e6, I2C_HZ=100e3");
        $display("GATE_SHIM: mo phong netlist Sky130%s",
`ifdef SCAN_NETLIST
                 " co scan chain (scan_en = 0)"
`else
                 ""
`endif
        );
    end

    i2c_master_gate u_gate (
        .clk(clk), .rst_n(rst_n), .start(start), .rw(rw),
        .slave_addr(slave_addr), .use_reg(use_reg), .reg_addr(reg_addr),
        .nbytes(nbytes), .wdata(wdata), .wdata_taken(wdata_taken),
        .rdata(rdata), .rdata_valid(rdata_valid), .busy(busy), .done(done),
        .ack_err(ack_err), .scl_i(scl_i), .scl_oe(scl_oe), .sda_i(sda_i),
        .sda_oe(sda_oe)
`ifdef SCAN_NETLIST
        , .scan_en(1'b0), .scan_in(1'b0), .scan_out()
`endif
    );

    // ---- Tin hieu ben trong ma testbench va SVA can (lay tu net cua netlist) ----
    wire [3:0] state    = {u_gate.\state[3] , u_gate.\state[2] , u_gate.\state[1] , u_gate.\state[0] };
    wire [2:0] bit_cnt  = {u_gate.\bit_cnt[2] , u_gate.\bit_cnt[1] , u_gate.\bit_cnt[0] };
    wire [1:0] phase    = {u_gate.\phase[1] , u_gate.\phase[0] };
    wire [7:0] byte_cnt = {u_gate.\byte_cnt[7] , u_gate.\byte_cnt[6] , u_gate.\byte_cnt[5] , u_gate.\byte_cnt[4] ,
                           u_gate.\byte_cnt[3] , u_gate.\byte_cnt[2] , u_gate.\byte_cnt[1] , u_gate.\byte_cnt[0] };
    wire [7:0] shreg    = {u_gate.\shreg[7] , u_gate.\shreg[6] , u_gate.\shreg[5] , u_gate.\shreg[4] ,
                           u_gate.\shreg[3] , u_gate.\shreg[2] , u_gate.\shreg[1] , u_gate.\shreg[0] };
    wire [6:0] addr_r   = {u_gate.\addr_r[6] , u_gate.\addr_r[5] , u_gate.\addr_r[4] , u_gate.\addr_r[3] ,
                           u_gate.\addr_r[2] , u_gate.\addr_r[1] , u_gate.\addr_r[0] };
    wire [7:0] reg_r    = {u_gate.\reg_r[7] , u_gate.\reg_r[6] , u_gate.\reg_r[5] , u_gate.\reg_r[4] ,
                           u_gate.\reg_r[3] , u_gate.\reg_r[2] , u_gate.\reg_r[1] , u_gate.\reg_r[0] };
    wire       rw_r     = u_gate.rw_r;
    // stretch trong RTL: master da tha SCL (scl_oe_r = 0) nhung SCL dong bo van = 0
    wire       stretch  = !scl_oe && !u_gate.scl_in;

    i2c_master_sva u_sva (
        .clk(clk), .rst_n(rst_n), .state(state), .scl_oe(scl_oe), .sda_oe(sda_oe),
        .busy(busy), .done(done), .ack_err(ack_err), .rdata_valid(rdata_valid),
        .wdata_taken(wdata_taken), .addr_r(addr_r), .rw_r(rw_r), .reg_r(reg_r),
        .byte_cnt(byte_cnt)
    );

`ifdef PWR_VCD_NS
    // Lan chay rieng de tinh cong suat: ghi moi net cua netlist vao VCD (file do
    // testbench mo bang +VCD=...) trong PWR_VCD_NS ns dau roi dung mo phong.
    // #0: chay sau $dumpfile cua testbench o cung thoi diem 0.
    initial begin
        #0 $dumpvars(0, u_gate);
        #(`PWR_VCD_NS);
        $display("GATE_SHIM: ket thuc cua so VCD cong suat tai %0.3f ms", $realtime / 1.0e6);
        $finish;
    end
`endif
endmodule
