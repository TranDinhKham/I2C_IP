// Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
// Copyright 2022-2023 Advanced Micro Devices, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2023.2 (win64) Build 4029153 Fri Oct 13 20:14:34 MDT 2023
// Date        : Fri Dec  4 14:03:10 2026
// Host        : DESKTOP-PTHT5HK running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode timesim -sdf_anno true
//               D:/i2c_build_X009_20261204_135911/fpga/build/basys3_top_timesim.v
// Design      : basys3_top
// Purpose     : This verilog netlist is a timing simulation representation of the design and should not be modified or
//               synthesized. Please ensure that this netlist is used with the corresponding SDF file.
// Device      : xc7a35tcpg236-1
// --------------------------------------------------------------------------------
`timescale 1 ps / 1 ps
`define XIL_TIMING

module IOBUF_UNIQ_BASE_
   (IO,
    O,
    I,
    T);
  inout IO;
  output O;
  input I;
  input T;

  wire I;
  wire IO;
  wire O;
  wire T;

  IBUF IBUF
       (.I(IO),
        .O(O));
  OBUFT OBUFT
       (.I(I),
        .O(IO),
        .T(T));
endmodule

module IOBUF_HD1
   (IO,
    O,
    I,
    T);
  inout IO;
  output O;
  input I;
  input T;

  wire I;
  wire IO;
  wire O;
  wire T;

  IBUF IBUF
       (.I(IO),
        .O(O));
  OBUFT OBUFT
       (.I(I),
        .O(IO),
        .T(T));
endmodule

(* DB_CNT = "1000000" *) (* ECO_CHECKSUM = "66a9ce3b" *) 
(* NotValidForBitStream *)
module basys3_top
   (clk,
    btnC,
    btnU,
    sw,
    led,
    i2c_scl,
    i2c_sda);
  input clk;
  input btnC;
  input btnU;
  input [15:0]sw;
  output [15:0]led;
  inout i2c_scl;
  inout i2c_sda;

  wire btnC;
  wire btnC_IBUF;
  wire btnU;
  wire btnU_IBUF;
  wire btn_level_d;
  wire clk;
  wire clk_IBUF;
  wire clk_IBUF_BUFG;
  wire done;
  wire done_flag;
  wire i2c_scl;
  wire i2c_scl_IBUF;
  wire i2c_scl_TRI;
  wire i2c_sda;
  wire i2c_sda_IBUF;
  wire i2c_sda_TRI;
  wire [15:0]led;
  wire [15:0]led_OBUF;
  wire rst_n;
  wire \rst_sync_reg_n_0_[0] ;
  wire [15:0]sw;
  wire [15:0]sw_IBUF;
  wire u_db_start_n_1;
  wire u_db_start_n_3;
  wire u_i2c_n_0;
PULLUP pullup_i2c_scl
       (.O(i2c_scl));
PULLUP pullup_i2c_sda
       (.O(i2c_sda));

initial begin
 $sdf_annotate("basys3_top_timesim.sdf",,,,"tool_control");
end
  IBUF btnC_IBUF_inst
       (.I(btnC),
        .O(btnC_IBUF));
  IBUF btnU_IBUF_inst
       (.I(btnU),
        .O(btnU_IBUF));
  BUFG clk_IBUF_BUFG_inst
       (.I(clk_IBUF),
        .O(clk_IBUF_BUFG));
  IBUF clk_IBUF_inst
       (.I(clk),
        .O(clk_IBUF));
  FDCE done_flag_reg
       (.C(clk_IBUF_BUFG),
        .CE(u_db_start_n_3),
        .CLR(u_i2c_n_0),
        .D(done_flag),
        .Q(led_OBUF[14]));
  IOBUF_UNIQ_BASE_ i2c_scl_IOBUF_inst
       (.I(1'b0),
        .IO(i2c_scl),
        .O(i2c_scl_IBUF),
        .T(i2c_scl_TRI));
  IOBUF_HD1 i2c_sda_IOBUF_inst
       (.I(1'b0),
        .IO(i2c_sda),
        .O(i2c_sda_IBUF),
        .T(i2c_sda_TRI));
  OBUF \led_OBUF[0]_inst 
       (.I(led_OBUF[0]),
        .O(led[0]));
  OBUF \led_OBUF[10]_inst 
       (.I(1'b0),
        .O(led[10]));
  OBUF \led_OBUF[11]_inst 
       (.I(1'b0),
        .O(led[11]));
  OBUF \led_OBUF[12]_inst 
       (.I(1'b0),
        .O(led[12]));
  OBUF \led_OBUF[13]_inst 
       (.I(led_OBUF[13]),
        .O(led[13]));
  OBUF \led_OBUF[14]_inst 
       (.I(led_OBUF[14]),
        .O(led[14]));
  OBUF \led_OBUF[15]_inst 
       (.I(led_OBUF[15]),
        .O(led[15]));
  OBUF \led_OBUF[1]_inst 
       (.I(led_OBUF[1]),
        .O(led[1]));
  OBUF \led_OBUF[2]_inst 
       (.I(led_OBUF[2]),
        .O(led[2]));
  OBUF \led_OBUF[3]_inst 
       (.I(led_OBUF[3]),
        .O(led[3]));
  OBUF \led_OBUF[4]_inst 
       (.I(led_OBUF[4]),
        .O(led[4]));
  OBUF \led_OBUF[5]_inst 
       (.I(led_OBUF[5]),
        .O(led[5]));
  OBUF \led_OBUF[6]_inst 
       (.I(led_OBUF[6]),
        .O(led[6]));
  OBUF \led_OBUF[7]_inst 
       (.I(led_OBUF[7]),
        .O(led[7]));
  OBUF \led_OBUF[8]_inst 
       (.I(1'b0),
        .O(led[8]));
  OBUF \led_OBUF[9]_inst 
       (.I(1'b0),
        .O(led[9]));
  FDCE #(
    .INIT(1'b0)) 
    \rst_sync_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btnU_IBUF),
        .D(1'b1),
        .Q(\rst_sync_reg_n_0_[0] ));
  (* \PinAttr:D:HOLD_DETOUR  = "192" *) 
  FDCE #(
    .INIT(1'b0)) 
    \rst_sync_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btnU_IBUF),
        .D(\rst_sync_reg_n_0_[0] ),
        .Q(rst_n));
  IBUF \sw_IBUF[0]_inst 
       (.I(sw[0]),
        .O(sw_IBUF[0]));
  IBUF \sw_IBUF[10]_inst 
       (.I(sw[10]),
        .O(sw_IBUF[10]));
  IBUF \sw_IBUF[11]_inst 
       (.I(sw[11]),
        .O(sw_IBUF[11]));
  IBUF \sw_IBUF[12]_inst 
       (.I(sw[12]),
        .O(sw_IBUF[12]));
  IBUF \sw_IBUF[13]_inst 
       (.I(sw[13]),
        .O(sw_IBUF[13]));
  IBUF \sw_IBUF[14]_inst 
       (.I(sw[14]),
        .O(sw_IBUF[14]));
  IBUF \sw_IBUF[15]_inst 
       (.I(sw[15]),
        .O(sw_IBUF[15]));
  IBUF \sw_IBUF[1]_inst 
       (.I(sw[1]),
        .O(sw_IBUF[1]));
  IBUF \sw_IBUF[2]_inst 
       (.I(sw[2]),
        .O(sw_IBUF[2]));
  IBUF \sw_IBUF[3]_inst 
       (.I(sw[3]),
        .O(sw_IBUF[3]));
  IBUF \sw_IBUF[4]_inst 
       (.I(sw[4]),
        .O(sw_IBUF[4]));
  IBUF \sw_IBUF[5]_inst 
       (.I(sw[5]),
        .O(sw_IBUF[5]));
  IBUF \sw_IBUF[6]_inst 
       (.I(sw[6]),
        .O(sw_IBUF[6]));
  IBUF \sw_IBUF[7]_inst 
       (.I(sw[7]),
        .O(sw_IBUF[7]));
  IBUF \sw_IBUF[8]_inst 
       (.I(sw[8]),
        .O(sw_IBUF[8]));
  IBUF \sw_IBUF[9]_inst 
       (.I(sw[9]),
        .O(sw_IBUF[9]));
  debounce u_db_start
       (.D(btnC_IBUF),
        .btn_level_d(btn_level_d),
        .btn_level_d_reg_0(u_i2c_n_0),
        .btn_level_reg_0(u_db_start_n_1),
        .clk_IBUF_BUFG(clk_IBUF_BUFG),
        .done(done),
        .done_flag(done_flag),
        .done_reg(u_db_start_n_3));
  i2c_master u_i2c
       (.D(i2c_scl_IBUF),
        .Q(rst_n),
        .btn_level_d(btn_level_d),
        .clk_IBUF_BUFG(clk_IBUF_BUFG),
        .done(done),
        .i2c_scl_TRI(i2c_scl_TRI),
        .i2c_sda_TRI(i2c_sda_TRI),
        .led_OBUF({led_OBUF[15],led_OBUF[13],led_OBUF[7:0]}),
        .\rst_sync_reg[1] (u_i2c_n_0),
        .rw_r_reg_0(u_db_start_n_1),
        .\sda_sync_reg[0]_0 (i2c_sda_IBUF),
        .sw_IBUF(sw_IBUF));
endmodule

module debounce
   (btn_level_d,
    btn_level_reg_0,
    done_flag,
    done_reg,
    clk_IBUF_BUFG,
    btn_level_d_reg_0,
    done,
    D);
  output btn_level_d;
  output btn_level_reg_0;
  output done_flag;
  output done_reg;
  input clk_IBUF_BUFG;
  input btn_level_d_reg_0;
  input done;
  input [0:0]D;

  wire [0:0]D;
  wire btn_level_d;
  wire btn_level_d_reg_0;
  wire btn_level_i_1_n_0;
  wire btn_level_i_2_n_0;
  wire btn_level_reg_0;
  wire clk_IBUF_BUFG;
  wire [19:0]cnt;
  wire cnt0_carry__0_n_0;
  wire cnt0_carry__0_n_4;
  wire cnt0_carry__0_n_5;
  wire cnt0_carry__0_n_6;
  wire cnt0_carry__0_n_7;
  wire cnt0_carry__1_n_0;
  wire cnt0_carry__1_n_4;
  wire cnt0_carry__1_n_5;
  wire cnt0_carry__1_n_6;
  wire cnt0_carry__1_n_7;
  wire cnt0_carry__2_n_0;
  wire cnt0_carry__2_n_4;
  wire cnt0_carry__2_n_5;
  wire cnt0_carry__2_n_6;
  wire cnt0_carry__2_n_7;
  wire cnt0_carry__3_n_5;
  wire cnt0_carry__3_n_6;
  wire cnt0_carry__3_n_7;
  wire cnt0_carry_n_0;
  wire cnt0_carry_n_4;
  wire cnt0_carry_n_5;
  wire cnt0_carry_n_6;
  wire cnt0_carry_n_7;
  wire \cnt[0]_i_1_n_0 ;
  wire \cnt[10]_i_1_n_0 ;
  wire \cnt[11]_i_1_n_0 ;
  wire \cnt[12]_i_1_n_0 ;
  wire \cnt[13]_i_1_n_0 ;
  wire \cnt[14]_i_1_n_0 ;
  wire \cnt[15]_i_1_n_0 ;
  wire \cnt[16]_i_1_n_0 ;
  wire \cnt[17]_i_1_n_0 ;
  wire \cnt[18]_i_1_n_0 ;
  wire \cnt[19]_i_1_n_0 ;
  wire \cnt[19]_i_2_n_0 ;
  wire \cnt[19]_i_3_n_0 ;
  wire \cnt[19]_i_4_n_0 ;
  wire \cnt[19]_i_5_n_0 ;
  wire \cnt[19]_i_6_n_0 ;
  wire \cnt[19]_i_7_n_0 ;
  wire \cnt[19]_i_8_n_0 ;
  wire \cnt[1]_i_1_n_0 ;
  wire \cnt[2]_i_1_n_0 ;
  wire \cnt[3]_i_1_n_0 ;
  wire \cnt[4]_i_1_n_0 ;
  wire \cnt[5]_i_1_n_0 ;
  wire \cnt[6]_i_1_n_0 ;
  wire \cnt[7]_i_1_n_0 ;
  wire \cnt[8]_i_1_n_0 ;
  wire \cnt[9]_i_1_n_0 ;
  wire done;
  wire done_flag;
  wire done_reg;
  wire [1:0]sync;
  wire [2:0]NLW_cnt0_carry_CO_UNCONNECTED;
  wire [2:0]NLW_cnt0_carry__0_CO_UNCONNECTED;
  wire [2:0]NLW_cnt0_carry__1_CO_UNCONNECTED;
  wire [2:0]NLW_cnt0_carry__2_CO_UNCONNECTED;
  wire [3:0]NLW_cnt0_carry__3_CO_UNCONNECTED;
  wire [3:3]NLW_cnt0_carry__3_O_UNCONNECTED;

  FDCE btn_level_d_reg
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(btn_level_reg_0),
        .Q(btn_level_d));
  LUT3 #(
    .INIT(8'hE4)) 
    btn_level_i_1
       (.I0(btn_level_i_2_n_0),
        .I1(btn_level_reg_0),
        .I2(sync[1]),
        .O(btn_level_i_1_n_0));
  LUT5 #(
    .INIT(32'h00000004)) 
    btn_level_i_2
       (.I0(\cnt[19]_i_7_n_0 ),
        .I1(\cnt[19]_i_6_n_0 ),
        .I2(\cnt[19]_i_5_n_0 ),
        .I3(\cnt[19]_i_4_n_0 ),
        .I4(\cnt[19]_i_3_n_0 ),
        .O(btn_level_i_2_n_0));
  FDCE btn_level_reg
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(btn_level_i_1_n_0),
        .Q(btn_level_reg_0));
  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 cnt0_carry
       (.CI(1'b0),
        .CO({cnt0_carry_n_0,NLW_cnt0_carry_CO_UNCONNECTED[2:0]}),
        .CYINIT(cnt[0]),
        .DI({1'b0,1'b0,1'b0,1'b0}),
        .O({cnt0_carry_n_4,cnt0_carry_n_5,cnt0_carry_n_6,cnt0_carry_n_7}),
        .S(cnt[4:1]));
  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 cnt0_carry__0
       (.CI(cnt0_carry_n_0),
        .CO({cnt0_carry__0_n_0,NLW_cnt0_carry__0_CO_UNCONNECTED[2:0]}),
        .CYINIT(1'b0),
        .DI({1'b0,1'b0,1'b0,1'b0}),
        .O({cnt0_carry__0_n_4,cnt0_carry__0_n_5,cnt0_carry__0_n_6,cnt0_carry__0_n_7}),
        .S(cnt[8:5]));
  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 cnt0_carry__1
       (.CI(cnt0_carry__0_n_0),
        .CO({cnt0_carry__1_n_0,NLW_cnt0_carry__1_CO_UNCONNECTED[2:0]}),
        .CYINIT(1'b0),
        .DI({1'b0,1'b0,1'b0,1'b0}),
        .O({cnt0_carry__1_n_4,cnt0_carry__1_n_5,cnt0_carry__1_n_6,cnt0_carry__1_n_7}),
        .S(cnt[12:9]));
  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 cnt0_carry__2
       (.CI(cnt0_carry__1_n_0),
        .CO({cnt0_carry__2_n_0,NLW_cnt0_carry__2_CO_UNCONNECTED[2:0]}),
        .CYINIT(1'b0),
        .DI({1'b0,1'b0,1'b0,1'b0}),
        .O({cnt0_carry__2_n_4,cnt0_carry__2_n_5,cnt0_carry__2_n_6,cnt0_carry__2_n_7}),
        .S(cnt[16:13]));
  (* ADDER_THRESHOLD = "35" *) 
  CARRY4 cnt0_carry__3
       (.CI(cnt0_carry__2_n_0),
        .CO(NLW_cnt0_carry__3_CO_UNCONNECTED[3:0]),
        .CYINIT(1'b0),
        .DI({1'b0,1'b0,1'b0,1'b0}),
        .O({NLW_cnt0_carry__3_O_UNCONNECTED[3],cnt0_carry__3_n_5,cnt0_carry__3_n_6,cnt0_carry__3_n_7}),
        .S({1'b0,cnt[19:17]}));
  LUT3 #(
    .INIT(8'h06)) 
    \cnt[0]_i_1 
       (.I0(btn_level_reg_0),
        .I1(sync[1]),
        .I2(cnt[0]),
        .O(\cnt[0]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair5" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[10]_i_1 
       (.I0(cnt0_carry__1_n_6),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[10]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair6" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[11]_i_1 
       (.I0(cnt0_carry__1_n_5),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[11]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair6" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[12]_i_1 
       (.I0(cnt0_carry__1_n_4),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[12]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair5" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[13]_i_1 
       (.I0(cnt0_carry__2_n_7),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[13]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair3" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[14]_i_1 
       (.I0(cnt0_carry__2_n_6),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[14]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair4" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[15]_i_1 
       (.I0(cnt0_carry__2_n_5),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[15]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair4" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[16]_i_1 
       (.I0(cnt0_carry__2_n_4),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[16]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair3" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[17]_i_1 
       (.I0(cnt0_carry__3_n_7),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[17]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair2" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[18]_i_1 
       (.I0(cnt0_carry__3_n_6),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[18]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair2" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[19]_i_1 
       (.I0(cnt0_carry__3_n_5),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[19]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'h00000100FFFFFFFF)) 
    \cnt[19]_i_2 
       (.I0(\cnt[19]_i_3_n_0 ),
        .I1(\cnt[19]_i_4_n_0 ),
        .I2(\cnt[19]_i_5_n_0 ),
        .I3(\cnt[19]_i_6_n_0 ),
        .I4(\cnt[19]_i_7_n_0 ),
        .I5(\cnt[19]_i_8_n_0 ),
        .O(\cnt[19]_i_2_n_0 ));
  LUT4 #(
    .INIT(16'hDFFF)) 
    \cnt[19]_i_3 
       (.I0(cnt[3]),
        .I1(cnt[12]),
        .I2(cnt[17]),
        .I3(cnt[16]),
        .O(\cnt[19]_i_3_n_0 ));
  LUT4 #(
    .INIT(16'hFFEF)) 
    \cnt[19]_i_4 
       (.I0(cnt[8]),
        .I1(cnt[15]),
        .I2(cnt[4]),
        .I3(cnt[13]),
        .O(\cnt[19]_i_4_n_0 ));
  LUT4 #(
    .INIT(16'hFF7F)) 
    \cnt[19]_i_5 
       (.I0(cnt[18]),
        .I1(cnt[19]),
        .I2(cnt[14]),
        .I3(cnt[7]),
        .O(\cnt[19]_i_5_n_0 ));
  LUT4 #(
    .INIT(16'h1000)) 
    \cnt[19]_i_6 
       (.I0(cnt[10]),
        .I1(cnt[6]),
        .I2(cnt[9]),
        .I3(cnt[5]),
        .O(\cnt[19]_i_6_n_0 ));
  LUT4 #(
    .INIT(16'hFF7F)) 
    \cnt[19]_i_7 
       (.I0(cnt[2]),
        .I1(cnt[0]),
        .I2(cnt[1]),
        .I3(cnt[11]),
        .O(\cnt[19]_i_7_n_0 ));
  LUT2 #(
    .INIT(4'h6)) 
    \cnt[19]_i_8 
       (.I0(sync[1]),
        .I1(btn_level_reg_0),
        .O(\cnt[19]_i_8_n_0 ));
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[1]_i_1 
       (.I0(cnt0_carry_n_7),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[1]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair10" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[2]_i_1 
       (.I0(cnt0_carry_n_6),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[2]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair10" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[3]_i_1 
       (.I0(cnt0_carry_n_5),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[3]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair9" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[4]_i_1 
       (.I0(cnt0_carry_n_4),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[4]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair9" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[5]_i_1 
       (.I0(cnt0_carry__0_n_7),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[5]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair7" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[6]_i_1 
       (.I0(cnt0_carry__0_n_6),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[6]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair8" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[7]_i_1 
       (.I0(cnt0_carry__0_n_5),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[7]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair8" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[8]_i_1 
       (.I0(cnt0_carry__0_n_4),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[8]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair7" *) 
  LUT2 #(
    .INIT(4'h2)) 
    \cnt[9]_i_1 
       (.I0(cnt0_carry__1_n_7),
        .I1(\cnt[19]_i_2_n_0 ),
        .O(\cnt[9]_i_1_n_0 ));
  FDCE \cnt_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[0]_i_1_n_0 ),
        .Q(cnt[0]));
  FDCE \cnt_reg[10] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[10]_i_1_n_0 ),
        .Q(cnt[10]));
  FDCE \cnt_reg[11] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[11]_i_1_n_0 ),
        .Q(cnt[11]));
  FDCE \cnt_reg[12] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[12]_i_1_n_0 ),
        .Q(cnt[12]));
  FDCE \cnt_reg[13] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[13]_i_1_n_0 ),
        .Q(cnt[13]));
  FDCE \cnt_reg[14] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[14]_i_1_n_0 ),
        .Q(cnt[14]));
  FDCE \cnt_reg[15] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[15]_i_1_n_0 ),
        .Q(cnt[15]));
  FDCE \cnt_reg[16] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[16]_i_1_n_0 ),
        .Q(cnt[16]));
  FDCE \cnt_reg[17] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[17]_i_1_n_0 ),
        .Q(cnt[17]));
  FDCE \cnt_reg[18] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[18]_i_1_n_0 ),
        .Q(cnt[18]));
  FDCE \cnt_reg[19] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[19]_i_1_n_0 ),
        .Q(cnt[19]));
  FDCE \cnt_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[1]_i_1_n_0 ),
        .Q(cnt[1]));
  FDCE \cnt_reg[2] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[2]_i_1_n_0 ),
        .Q(cnt[2]));
  FDCE \cnt_reg[3] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[3]_i_1_n_0 ),
        .Q(cnt[3]));
  FDCE \cnt_reg[4] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[4]_i_1_n_0 ),
        .Q(cnt[4]));
  FDCE \cnt_reg[5] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[5]_i_1_n_0 ),
        .Q(cnt[5]));
  FDCE \cnt_reg[6] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[6]_i_1_n_0 ),
        .Q(cnt[6]));
  FDCE \cnt_reg[7] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[7]_i_1_n_0 ),
        .Q(cnt[7]));
  FDCE \cnt_reg[8] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[8]_i_1_n_0 ),
        .Q(cnt[8]));
  FDCE \cnt_reg[9] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(\cnt[9]_i_1_n_0 ),
        .Q(cnt[9]));
  LUT3 #(
    .INIT(8'hBA)) 
    done_flag_i_1
       (.I0(done),
        .I1(btn_level_d),
        .I2(btn_level_reg_0),
        .O(done_reg));
  LUT3 #(
    .INIT(8'h8A)) 
    done_flag_i_2
       (.I0(done),
        .I1(btn_level_d),
        .I2(btn_level_reg_0),
        .O(done_flag));
  FDCE \sync_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(D),
        .Q(sync[0]));
  FDCE \sync_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(btn_level_d_reg_0),
        .D(sync[0]),
        .Q(sync[1]));
endmodule

module i2c_master
   (\rst_sync_reg[1] ,
    done,
    led_OBUF,
    i2c_scl_TRI,
    i2c_sda_TRI,
    sw_IBUF,
    clk_IBUF_BUFG,
    btn_level_d,
    rw_r_reg_0,
    Q,
    D,
    \sda_sync_reg[0]_0 );
  output \rst_sync_reg[1] ;
  output done;
  output [9:0]led_OBUF;
  output i2c_scl_TRI;
  output i2c_sda_TRI;
  input [15:0]sw_IBUF;
  input clk_IBUF_BUFG;
  input btn_level_d;
  input rw_r_reg_0;
  input [0:0]Q;
  input [0:0]D;
  input [0:0]\sda_sync_reg[0]_0 ;

  wire [0:0]D;
  wire [0:0]Q;
  wire ack_err_i_1_n_0;
  wire ack_err_i_2_n_0;
  wire \bit_cnt[0]_i_1_n_0 ;
  wire \bit_cnt[1]_i_1_n_0 ;
  wire \bit_cnt[1]_i_2_n_0 ;
  wire \bit_cnt[1]_i_3_n_0 ;
  wire \bit_cnt[2]_i_1_n_0 ;
  wire \bit_cnt[2]_i_2_n_0 ;
  wire \bit_cnt[2]_i_3_n_0 ;
  wire \bit_cnt[2]_i_4_n_0 ;
  wire \bit_cnt[2]_i_5_n_0 ;
  wire \bit_cnt[2]_i_6_n_0 ;
  wire \bit_cnt_reg_n_0_[0] ;
  wire \bit_cnt_reg_n_0_[1] ;
  wire \bit_cnt_reg_n_0_[2] ;
  wire btn_level_d;
  wire [7:0]byte_cnt;
  wire \byte_cnt[7]_i_1_n_0 ;
  wire \byte_cnt[7]_i_3_n_0 ;
  wire \byte_cnt[7]_i_4_n_0 ;
  wire \byte_cnt_reg_n_0_[0] ;
  wire \byte_cnt_reg_n_0_[1] ;
  wire \byte_cnt_reg_n_0_[2] ;
  wire \byte_cnt_reg_n_0_[3] ;
  wire \byte_cnt_reg_n_0_[4] ;
  wire \byte_cnt_reg_n_0_[5] ;
  wire \byte_cnt_reg_n_0_[6] ;
  wire \byte_cnt_reg_n_0_[7] ;
  wire clk_IBUF_BUFG;
  wire [7:1]data4;
  wire [7:0]div_cnt;
  wire \div_cnt[5]_i_2_n_0 ;
  wire \div_cnt[7]_i_1_n_0 ;
  wire \div_cnt[7]_i_2_n_0 ;
  wire \div_cnt[7]_i_3_n_0 ;
  wire \div_cnt[7]_i_4_n_0 ;
  wire done;
  wire done_i_1_n_0;
  wire i2c_scl_TRI;
  wire i2c_sda_TRI;
  wire [9:0]led_OBUF;
  wire [6:0]p_1_in;
  wire [1:0]phase;
  wire \phase[0]_i_1_n_0 ;
  wire \phase[1]_i_1_n_0 ;
  wire \phase[1]_i_2_n_0 ;
  wire \rdata[7]_i_1_n_0 ;
  wire \rdata[7]_i_2_n_0 ;
  wire \rst_sync_reg[1] ;
  wire rw_r;
  wire rw_r_i_1_n_0;
  wire rw_r_reg_0;
  wire scl_in;
  wire scl_oe_r_i_1_n_0;
  wire scl_oe_r_i_2_n_0;
  wire scl_oe_r_i_3_n_0;
  wire \scl_sync_reg_n_0_[0] ;
  wire sda_in;
  wire sda_oe_r_i_10_n_0;
  wire sda_oe_r_i_11_n_0;
  wire sda_oe_r_i_12_n_0;
  wire sda_oe_r_i_13_n_0;
  wire sda_oe_r_i_1_n_0;
  wire sda_oe_r_i_2_n_0;
  wire sda_oe_r_i_3_n_0;
  wire sda_oe_r_i_4_n_0;
  wire sda_oe_r_i_5_n_0;
  wire sda_oe_r_i_6_n_0;
  wire sda_oe_r_i_7_n_0;
  wire sda_oe_r_i_8_n_0;
  wire sda_oe_r_i_9_n_0;
  wire [0:0]\sda_sync_reg[0]_0 ;
  wire \sda_sync_reg_n_0_[0] ;
  wire \shreg[0]_i_1_n_0 ;
  wire \shreg[1]_i_1_n_0 ;
  wire \shreg[2]_i_1_n_0 ;
  wire \shreg[3]_i_1_n_0 ;
  wire \shreg[4]_i_1_n_0 ;
  wire \shreg[5]_i_1_n_0 ;
  wire \shreg[6]_i_1_n_0 ;
  wire \shreg[7]_i_1_n_0 ;
  wire \shreg[7]_i_2_n_0 ;
  wire \shreg[7]_i_3_n_0 ;
  wire \shreg[7]_i_4_n_0 ;
  wire \shreg[7]_i_5_n_0 ;
  wire \shreg_reg_n_0_[7] ;
  wire \state[0]_i_1_n_0 ;
  wire \state[1]_i_1_n_0 ;
  wire \state[1]_i_2_n_0 ;
  wire \state[2]_i_1_n_0 ;
  wire \state[3]_i_1_n_0 ;
  wire \state[3]_i_2_n_0 ;
  wire \state[3]_i_3_n_0 ;
  wire \state[3]_i_4_n_0 ;
  wire \state[3]_i_5_n_0 ;
  wire \state[3]_i_6_n_0 ;
  wire \state[3]_i_7_n_0 ;
  wire \state[3]_i_8_n_0 ;
  wire \state[3]_i_9_n_0 ;
  wire \state_reg_n_0_[0] ;
  wire \state_reg_n_0_[1] ;
  wire \state_reg_n_0_[2] ;
  wire \state_reg_n_0_[3] ;
  wire [15:0]sw_IBUF;
  wire [7:0]wbuf_r;
  wire \wbuf_r[7]_i_1_n_0 ;
  wire \wbuf_r[7]_i_2_n_0 ;
  wire \wbuf_r[7]_i_3_n_0 ;
  wire \wbuf_r[7]_i_4_n_0 ;
  wire \wbuf_r[7]_i_5_n_0 ;
  wire \wbuf_r[7]_i_6_n_0 ;

  LUT6 #(
    .INIT(64'h8F888F8F80888080)) 
    ack_err_i_1
       (.I0(\state_reg_n_0_[0] ),
        .I1(sda_in),
        .I2(rw_r_i_1_n_0),
        .I3(ack_err_i_2_n_0),
        .I4(\state[3]_i_5_n_0 ),
        .I5(led_OBUF[9]),
        .O(ack_err_i_1_n_0));
  LUT6 #(
    .INIT(64'hFFFFFFFFFDDFFFFF)) 
    ack_err_i_2
       (.I0(phase[0]),
        .I1(phase[1]),
        .I2(\state_reg_n_0_[1] ),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[0] ),
        .I5(\state_reg_n_0_[3] ),
        .O(ack_err_i_2_n_0));
  FDCE ack_err_reg
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(\rst_sync_reg[1] ),
        .D(ack_err_i_1_n_0),
        .Q(led_OBUF[9]));
  LUT5 #(
    .INIT(32'hFFEF0030)) 
    \bit_cnt[0]_i_1 
       (.I0(\state_reg_n_0_[0] ),
        .I1(\phase[1]_i_2_n_0 ),
        .I2(\state[3]_i_5_n_0 ),
        .I3(\bit_cnt[1]_i_2_n_0 ),
        .I4(\bit_cnt_reg_n_0_[0] ),
        .O(\bit_cnt[0]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFFFFEFF00000B00)) 
    \bit_cnt[1]_i_1 
       (.I0(\state_reg_n_0_[0] ),
        .I1(\bit_cnt_reg_n_0_[0] ),
        .I2(\phase[1]_i_2_n_0 ),
        .I3(\state[3]_i_5_n_0 ),
        .I4(\bit_cnt[1]_i_2_n_0 ),
        .I5(\bit_cnt_reg_n_0_[1] ),
        .O(\bit_cnt[1]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFFFFFFF0FFFEFFF)) 
    \bit_cnt[1]_i_2 
       (.I0(\state[3]_i_7_n_0 ),
        .I1(\bit_cnt[1]_i_3_n_0 ),
        .I2(phase[1]),
        .I3(phase[0]),
        .I4(\state_reg_n_0_[0] ),
        .I5(\state_reg_n_0_[3] ),
        .O(\bit_cnt[1]_i_2_n_0 ));
  LUT3 #(
    .INIT(8'h01)) 
    \bit_cnt[1]_i_3 
       (.I0(\bit_cnt_reg_n_0_[2] ),
        .I1(\bit_cnt_reg_n_0_[0] ),
        .I2(\bit_cnt_reg_n_0_[1] ),
        .O(\bit_cnt[1]_i_3_n_0 ));
  LUT5 #(
    .INIT(32'hFEFFAB00)) 
    \bit_cnt[2]_i_1 
       (.I0(\state_reg_n_0_[0] ),
        .I1(\bit_cnt_reg_n_0_[1] ),
        .I2(\bit_cnt_reg_n_0_[0] ),
        .I3(\bit_cnt[2]_i_2_n_0 ),
        .I4(\bit_cnt_reg_n_0_[2] ),
        .O(\bit_cnt[2]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'h0404040004000400)) 
    \bit_cnt[2]_i_2 
       (.I0(\phase[1]_i_2_n_0 ),
        .I1(\bit_cnt[2]_i_3_n_0 ),
        .I2(\state[3]_i_8_n_0 ),
        .I3(\bit_cnt[2]_i_4_n_0 ),
        .I4(\bit_cnt[2]_i_5_n_0 ),
        .I5(\bit_cnt[2]_i_6_n_0 ),
        .O(\bit_cnt[2]_i_2_n_0 ));
  LUT4 #(
    .INIT(16'h4000)) 
    \bit_cnt[2]_i_3 
       (.I0(div_cnt[1]),
        .I1(div_cnt[3]),
        .I2(div_cnt[4]),
        .I3(div_cnt[7]),
        .O(\bit_cnt[2]_i_3_n_0 ));
  LUT4 #(
    .INIT(16'h4000)) 
    \bit_cnt[2]_i_4 
       (.I0(\state_reg_n_0_[3] ),
        .I1(\state_reg_n_0_[0] ),
        .I2(phase[0]),
        .I3(phase[1]),
        .O(\bit_cnt[2]_i_4_n_0 ));
  LUT5 #(
    .INIT(32'h88888880)) 
    \bit_cnt[2]_i_5 
       (.I0(phase[0]),
        .I1(phase[1]),
        .I2(\bit_cnt_reg_n_0_[1] ),
        .I3(\bit_cnt_reg_n_0_[0] ),
        .I4(\bit_cnt_reg_n_0_[2] ),
        .O(\bit_cnt[2]_i_5_n_0 ));
  LUT4 #(
    .INIT(16'h1110)) 
    \bit_cnt[2]_i_6 
       (.I0(\state_reg_n_0_[0] ),
        .I1(\state_reg_n_0_[3] ),
        .I2(\state_reg_n_0_[2] ),
        .I3(\state_reg_n_0_[1] ),
        .O(\bit_cnt[2]_i_6_n_0 ));
  FDPE \bit_cnt_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .D(\bit_cnt[0]_i_1_n_0 ),
        .PRE(\rst_sync_reg[1] ),
        .Q(\bit_cnt_reg_n_0_[0] ));
  FDPE \bit_cnt_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .D(\bit_cnt[1]_i_1_n_0 ),
        .PRE(\rst_sync_reg[1] ),
        .Q(\bit_cnt_reg_n_0_[1] ));
  FDPE \bit_cnt_reg[2] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .D(\bit_cnt[2]_i_1_n_0 ),
        .PRE(\rst_sync_reg[1] ),
        .Q(\bit_cnt_reg_n_0_[2] ));
  LUT2 #(
    .INIT(4'h7)) 
    \byte_cnt[0]_i_1 
       (.I0(\state_reg_n_0_[0] ),
        .I1(\byte_cnt_reg_n_0_[0] ),
        .O(byte_cnt[0]));
  (* SOFT_HLUTNM = "soft_lutpair28" *) 
  LUT3 #(
    .INIT(8'h82)) 
    \byte_cnt[1]_i_1 
       (.I0(\state_reg_n_0_[2] ),
        .I1(\byte_cnt_reg_n_0_[1] ),
        .I2(\byte_cnt_reg_n_0_[0] ),
        .O(byte_cnt[1]));
  (* \PinAttr:I3:HOLD_DETOUR  = "193" *) 
  (* SOFT_HLUTNM = "soft_lutpair22" *) 
  LUT4 #(
    .INIT(16'hA802)) 
    \byte_cnt[2]_i_1 
       (.I0(\state_reg_n_0_[2] ),
        .I1(\byte_cnt_reg_n_0_[0] ),
        .I2(\byte_cnt_reg_n_0_[1] ),
        .I3(\byte_cnt_reg_n_0_[2] ),
        .O(byte_cnt[2]));
  (* \PinAttr:I1:HOLD_DETOUR  = "193" *) 
  (* SOFT_HLUTNM = "soft_lutpair22" *) 
  LUT5 #(
    .INIT(32'hAAA80002)) 
    \byte_cnt[3]_i_1 
       (.I0(\state_reg_n_0_[2] ),
        .I1(\byte_cnt_reg_n_0_[2] ),
        .I2(\byte_cnt_reg_n_0_[1] ),
        .I3(\byte_cnt_reg_n_0_[0] ),
        .I4(\byte_cnt_reg_n_0_[3] ),
        .O(byte_cnt[3]));
  LUT6 #(
    .INIT(64'hAAAAAAA800000002)) 
    \byte_cnt[4]_i_1 
       (.I0(\state_reg_n_0_[2] ),
        .I1(\byte_cnt_reg_n_0_[1] ),
        .I2(\byte_cnt_reg_n_0_[0] ),
        .I3(\byte_cnt_reg_n_0_[2] ),
        .I4(\byte_cnt_reg_n_0_[3] ),
        .I5(\byte_cnt_reg_n_0_[4] ),
        .O(byte_cnt[4]));
  (* SOFT_HLUTNM = "soft_lutpair28" *) 
  LUT3 #(
    .INIT(8'h82)) 
    \byte_cnt[5]_i_1 
       (.I0(\state_reg_n_0_[2] ),
        .I1(\byte_cnt[7]_i_4_n_0 ),
        .I2(\byte_cnt_reg_n_0_[5] ),
        .O(byte_cnt[5]));
  (* SOFT_HLUTNM = "soft_lutpair21" *) 
  LUT4 #(
    .INIT(16'hA802)) 
    \byte_cnt[6]_i_1 
       (.I0(\state_reg_n_0_[2] ),
        .I1(\byte_cnt_reg_n_0_[5] ),
        .I2(\byte_cnt[7]_i_4_n_0 ),
        .I3(\byte_cnt_reg_n_0_[6] ),
        .O(byte_cnt[6]));
  LUT5 #(
    .INIT(32'hABAAAAAA)) 
    \byte_cnt[7]_i_1 
       (.I0(rw_r_i_1_n_0),
        .I1(\state[3]_i_6_n_0 ),
        .I2(\byte_cnt[7]_i_3_n_0 ),
        .I3(\state[3]_i_5_n_0 ),
        .I4(\state_reg_n_0_[0] ),
        .O(\byte_cnt[7]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair21" *) 
  LUT5 #(
    .INIT(32'hAAA80002)) 
    \byte_cnt[7]_i_2 
       (.I0(\state_reg_n_0_[2] ),
        .I1(\byte_cnt_reg_n_0_[5] ),
        .I2(\byte_cnt_reg_n_0_[6] ),
        .I3(\byte_cnt[7]_i_4_n_0 ),
        .I4(\byte_cnt_reg_n_0_[7] ),
        .O(byte_cnt[7]));
  LUT6 #(
    .INIT(64'hF7FFF7FFFFFFF7FF)) 
    \byte_cnt[7]_i_3 
       (.I0(phase[1]),
        .I1(phase[0]),
        .I2(\state_reg_n_0_[3] ),
        .I3(\state_reg_n_0_[2] ),
        .I4(led_OBUF[9]),
        .I5(\state_reg_n_0_[1] ),
        .O(\byte_cnt[7]_i_3_n_0 ));
  LUT5 #(
    .INIT(32'hFFFFFFFE)) 
    \byte_cnt[7]_i_4 
       (.I0(\byte_cnt_reg_n_0_[4] ),
        .I1(\byte_cnt_reg_n_0_[3] ),
        .I2(\byte_cnt_reg_n_0_[2] ),
        .I3(\byte_cnt_reg_n_0_[0] ),
        .I4(\byte_cnt_reg_n_0_[1] ),
        .O(\byte_cnt[7]_i_4_n_0 ));
  FDPE \byte_cnt_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(\byte_cnt[7]_i_1_n_0 ),
        .D(byte_cnt[0]),
        .PRE(\rst_sync_reg[1] ),
        .Q(\byte_cnt_reg_n_0_[0] ));
  FDCE \byte_cnt_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(\byte_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(byte_cnt[1]),
        .Q(\byte_cnt_reg_n_0_[1] ));
  FDCE \byte_cnt_reg[2] 
       (.C(clk_IBUF_BUFG),
        .CE(\byte_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(byte_cnt[2]),
        .Q(\byte_cnt_reg_n_0_[2] ));
  FDCE \byte_cnt_reg[3] 
       (.C(clk_IBUF_BUFG),
        .CE(\byte_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(byte_cnt[3]),
        .Q(\byte_cnt_reg_n_0_[3] ));
  FDCE \byte_cnt_reg[4] 
       (.C(clk_IBUF_BUFG),
        .CE(\byte_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(byte_cnt[4]),
        .Q(\byte_cnt_reg_n_0_[4] ));
  FDCE \byte_cnt_reg[5] 
       (.C(clk_IBUF_BUFG),
        .CE(\byte_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(byte_cnt[5]),
        .Q(\byte_cnt_reg_n_0_[5] ));
  FDCE \byte_cnt_reg[6] 
       (.C(clk_IBUF_BUFG),
        .CE(\byte_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(byte_cnt[6]),
        .Q(\byte_cnt_reg_n_0_[6] ));
  FDCE \byte_cnt_reg[7] 
       (.C(clk_IBUF_BUFG),
        .CE(\byte_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(byte_cnt[7]),
        .Q(\byte_cnt_reg_n_0_[7] ));
  LUT2 #(
    .INIT(4'h2)) 
    \div_cnt[0]_i_1 
       (.I0(\div_cnt[7]_i_3_n_0 ),
        .I1(div_cnt[0]),
        .O(p_1_in[0]));
  (* SOFT_HLUTNM = "soft_lutpair27" *) 
  LUT3 #(
    .INIT(8'h28)) 
    \div_cnt[1]_i_1 
       (.I0(\div_cnt[7]_i_3_n_0 ),
        .I1(div_cnt[1]),
        .I2(div_cnt[0]),
        .O(p_1_in[1]));
  (* \PinAttr:I3:HOLD_DETOUR  = "195" *) 
  (* SOFT_HLUTNM = "soft_lutpair12" *) 
  LUT4 #(
    .INIT(16'h2A80)) 
    \div_cnt[2]_i_1 
       (.I0(\div_cnt[7]_i_3_n_0 ),
        .I1(div_cnt[0]),
        .I2(div_cnt[1]),
        .I3(div_cnt[2]),
        .O(p_1_in[2]));
  (* \PinAttr:I3:HOLD_DETOUR  = "195" *) 
  (* SOFT_HLUTNM = "soft_lutpair12" *) 
  LUT5 #(
    .INIT(32'h2AAA8000)) 
    \div_cnt[3]_i_1 
       (.I0(\div_cnt[7]_i_3_n_0 ),
        .I1(div_cnt[1]),
        .I2(div_cnt[0]),
        .I3(div_cnt[2]),
        .I4(div_cnt[3]),
        .O(p_1_in[3]));
  LUT6 #(
    .INIT(64'h2AAAAAAA80000000)) 
    \div_cnt[4]_i_1 
       (.I0(\div_cnt[7]_i_3_n_0 ),
        .I1(div_cnt[2]),
        .I2(div_cnt[0]),
        .I3(div_cnt[1]),
        .I4(div_cnt[3]),
        .I5(div_cnt[4]),
        .O(p_1_in[4]));
  (* SOFT_HLUTNM = "soft_lutpair27" *) 
  LUT3 #(
    .INIT(8'h28)) 
    \div_cnt[5]_i_1 
       (.I0(\div_cnt[7]_i_3_n_0 ),
        .I1(\div_cnt[5]_i_2_n_0 ),
        .I2(div_cnt[5]),
        .O(p_1_in[5]));
  LUT5 #(
    .INIT(32'h80000000)) 
    \div_cnt[5]_i_2 
       (.I0(div_cnt[4]),
        .I1(div_cnt[3]),
        .I2(div_cnt[1]),
        .I3(div_cnt[0]),
        .I4(div_cnt[2]),
        .O(\div_cnt[5]_i_2_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair23" *) 
  LUT3 #(
    .INIT(8'h28)) 
    \div_cnt[6]_i_1 
       (.I0(\div_cnt[7]_i_3_n_0 ),
        .I1(\div_cnt[7]_i_4_n_0 ),
        .I2(div_cnt[6]),
        .O(p_1_in[6]));
  LUT3 #(
    .INIT(8'hDF)) 
    \div_cnt[7]_i_1 
       (.I0(i2c_scl_TRI),
        .I1(scl_in),
        .I2(\div_cnt[7]_i_3_n_0 ),
        .O(\div_cnt[7]_i_1_n_0 ));
  (* SOFT_HLUTNM = "soft_lutpair23" *) 
  LUT4 #(
    .INIT(16'h7800)) 
    \div_cnt[7]_i_2 
       (.I0(\div_cnt[7]_i_4_n_0 ),
        .I1(div_cnt[6]),
        .I2(div_cnt[7]),
        .I3(\div_cnt[7]_i_3_n_0 ),
        .O(\div_cnt[7]_i_2_n_0 ));
  LUT6 #(
    .INIT(64'h5455555555555555)) 
    \div_cnt[7]_i_3 
       (.I0(\phase[1]_i_2_n_0 ),
        .I1(\state[3]_i_8_n_0 ),
        .I2(div_cnt[1]),
        .I3(div_cnt[3]),
        .I4(div_cnt[4]),
        .I5(div_cnt[7]),
        .O(\div_cnt[7]_i_3_n_0 ));
  LUT6 #(
    .INIT(64'h8000000000000000)) 
    \div_cnt[7]_i_4 
       (.I0(div_cnt[2]),
        .I1(div_cnt[0]),
        .I2(div_cnt[1]),
        .I3(div_cnt[3]),
        .I4(div_cnt[4]),
        .I5(div_cnt[5]),
        .O(\div_cnt[7]_i_4_n_0 ));
  FDCE \div_cnt_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(\div_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(p_1_in[0]),
        .Q(div_cnt[0]));
  FDCE \div_cnt_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(\div_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(p_1_in[1]),
        .Q(div_cnt[1]));
  FDCE \div_cnt_reg[2] 
       (.C(clk_IBUF_BUFG),
        .CE(\div_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(p_1_in[2]),
        .Q(div_cnt[2]));
  FDCE \div_cnt_reg[3] 
       (.C(clk_IBUF_BUFG),
        .CE(\div_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(p_1_in[3]),
        .Q(div_cnt[3]));
  FDCE \div_cnt_reg[4] 
       (.C(clk_IBUF_BUFG),
        .CE(\div_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(p_1_in[4]),
        .Q(div_cnt[4]));
  FDCE \div_cnt_reg[5] 
       (.C(clk_IBUF_BUFG),
        .CE(\div_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(p_1_in[5]),
        .Q(div_cnt[5]));
  FDCE \div_cnt_reg[6] 
       (.C(clk_IBUF_BUFG),
        .CE(\div_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(p_1_in[6]),
        .Q(div_cnt[6]));
  FDCE \div_cnt_reg[7] 
       (.C(clk_IBUF_BUFG),
        .CE(\div_cnt[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\div_cnt[7]_i_2_n_0 ),
        .Q(div_cnt[7]));
  LUT6 #(
    .INIT(64'h0000000000000008)) 
    done_i_1
       (.I0(\state[3]_i_5_n_0 ),
        .I1(\state_reg_n_0_[3] ),
        .I2(\state[3]_i_3_n_0 ),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[1] ),
        .I5(\state_reg_n_0_[0] ),
        .O(done_i_1_n_0));
  FDCE done_reg
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(\rst_sync_reg[1] ),
        .D(done_i_1_n_0),
        .Q(done));
  LUT4 #(
    .INIT(16'hFFFE)) 
    \led_OBUF[13]_inst_i_1 
       (.I0(\state_reg_n_0_[0] ),
        .I1(\state_reg_n_0_[1] ),
        .I2(\state_reg_n_0_[3] ),
        .I3(\state_reg_n_0_[2] ),
        .O(led_OBUF[8]));
  LUT6 #(
    .INIT(64'hFFFF00000000FFFE)) 
    \phase[0]_i_1 
       (.I0(\state_reg_n_0_[0] ),
        .I1(\state_reg_n_0_[1] ),
        .I2(\state_reg_n_0_[3] ),
        .I3(\state_reg_n_0_[2] ),
        .I4(\div_cnt[7]_i_3_n_0 ),
        .I5(phase[0]),
        .O(\phase[0]_i_1_n_0 ));
  LUT4 #(
    .INIT(16'hF102)) 
    \phase[1]_i_1 
       (.I0(phase[0]),
        .I1(\phase[1]_i_2_n_0 ),
        .I2(\div_cnt[7]_i_3_n_0 ),
        .I3(phase[1]),
        .O(\phase[1]_i_1_n_0 ));
  LUT4 #(
    .INIT(16'h0001)) 
    \phase[1]_i_2 
       (.I0(\state_reg_n_0_[2] ),
        .I1(\state_reg_n_0_[3] ),
        .I2(\state_reg_n_0_[1] ),
        .I3(\state_reg_n_0_[0] ),
        .O(\phase[1]_i_2_n_0 ));
  FDCE \phase_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(\rst_sync_reg[1] ),
        .D(\phase[0]_i_1_n_0 ),
        .Q(phase[0]));
  FDCE \phase_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .CLR(\rst_sync_reg[1] ),
        .D(\phase[1]_i_1_n_0 ),
        .Q(phase[1]));
  LUT6 #(
    .INIT(64'h0200000000000000)) 
    \rdata[7]_i_1 
       (.I0(\state[3]_i_5_n_0 ),
        .I1(\state_reg_n_0_[0] ),
        .I2(\state_reg_n_0_[3] ),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[1] ),
        .I5(\rdata[7]_i_2_n_0 ),
        .O(\rdata[7]_i_1_n_0 ));
  LUT5 #(
    .INIT(32'h01000000)) 
    \rdata[7]_i_2 
       (.I0(\bit_cnt_reg_n_0_[1] ),
        .I1(\bit_cnt_reg_n_0_[0] ),
        .I2(\bit_cnt_reg_n_0_[2] ),
        .I3(phase[0]),
        .I4(phase[1]),
        .O(\rdata[7]_i_2_n_0 ));
  FDCE \rdata_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(\rdata[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(data4[1]),
        .Q(led_OBUF[0]));
  FDCE \rdata_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(\rdata[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(data4[2]),
        .Q(led_OBUF[1]));
  FDCE \rdata_reg[2] 
       (.C(clk_IBUF_BUFG),
        .CE(\rdata[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(data4[3]),
        .Q(led_OBUF[2]));
  FDCE \rdata_reg[3] 
       (.C(clk_IBUF_BUFG),
        .CE(\rdata[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(data4[4]),
        .Q(led_OBUF[3]));
  FDCE \rdata_reg[4] 
       (.C(clk_IBUF_BUFG),
        .CE(\rdata[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(data4[5]),
        .Q(led_OBUF[4]));
  FDCE \rdata_reg[5] 
       (.C(clk_IBUF_BUFG),
        .CE(\rdata[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(data4[6]),
        .Q(led_OBUF[5]));
  FDCE \rdata_reg[6] 
       (.C(clk_IBUF_BUFG),
        .CE(\rdata[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(data4[7]),
        .Q(led_OBUF[6]));
  FDCE \rdata_reg[7] 
       (.C(clk_IBUF_BUFG),
        .CE(\rdata[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\shreg_reg_n_0_[7] ),
        .Q(led_OBUF[7]));
  LUT6 #(
    .INIT(64'h0000000100000000)) 
    rw_r_i_1
       (.I0(\state_reg_n_0_[0] ),
        .I1(\state_reg_n_0_[1] ),
        .I2(\state_reg_n_0_[3] ),
        .I3(\state_reg_n_0_[2] ),
        .I4(btn_level_d),
        .I5(rw_r_reg_0),
        .O(rw_r_i_1_n_0));
  FDCE rw_r_reg
       (.C(clk_IBUF_BUFG),
        .CE(rw_r_i_1_n_0),
        .CLR(\rst_sync_reg[1] ),
        .D(sw_IBUF[15]),
        .Q(rw_r));
  LUT4 #(
    .INIT(16'hAAA3)) 
    scl_oe_r_i_1
       (.I0(i2c_scl_TRI),
        .I1(scl_oe_r_i_2_n_0),
        .I2(\div_cnt[7]_i_3_n_0 ),
        .I3(scl_oe_r_i_3_n_0),
        .O(scl_oe_r_i_1_n_0));
  LUT5 #(
    .INIT(32'h00A8ABA8)) 
    scl_oe_r_i_2
       (.I0(phase[1]),
        .I1(\state_reg_n_0_[2] ),
        .I2(\state_reg_n_0_[1] ),
        .I3(\state_reg_n_0_[0] ),
        .I4(\state_reg_n_0_[3] ),
        .O(scl_oe_r_i_2_n_0));
  LUT6 #(
    .INIT(64'hFFFFFFFCF0E1F0E0)) 
    scl_oe_r_i_3
       (.I0(phase[1]),
        .I1(\state_reg_n_0_[2] ),
        .I2(\state_reg_n_0_[3] ),
        .I3(\state_reg_n_0_[1] ),
        .I4(\state_reg_n_0_[0] ),
        .I5(phase[0]),
        .O(scl_oe_r_i_3_n_0));
  FDPE scl_oe_r_reg
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .D(scl_oe_r_i_1_n_0),
        .PRE(\rst_sync_reg[1] ),
        .Q(i2c_scl_TRI));
  FDPE \scl_sync_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .D(D),
        .PRE(\rst_sync_reg[1] ),
        .Q(\scl_sync_reg_n_0_[0] ));
  FDPE \scl_sync_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .D(\scl_sync_reg_n_0_[0] ),
        .PRE(\rst_sync_reg[1] ),
        .Q(scl_in));
  LUT6 #(
    .INIT(64'hAAAAAAAA3F33AAAA)) 
    sda_oe_r_i_1
       (.I0(i2c_sda_TRI),
        .I1(sda_oe_r_i_2_n_0),
        .I2(sda_oe_r_i_3_n_0),
        .I3(sda_oe_r_i_4_n_0),
        .I4(sda_oe_r_i_5_n_0),
        .I5(sda_oe_r_i_6_n_0),
        .O(sda_oe_r_i_1_n_0));
  LUT5 #(
    .INIT(32'h44004404)) 
    sda_oe_r_i_10
       (.I0(\state_reg_n_0_[2] ),
        .I1(\state_reg_n_0_[1] ),
        .I2(wbuf_r[7]),
        .I3(led_OBUF[9]),
        .I4(rw_r),
        .O(sda_oe_r_i_10_n_0));
  LUT2 #(
    .INIT(4'hB)) 
    sda_oe_r_i_11
       (.I0(\state_reg_n_0_[0] ),
        .I1(\state_reg_n_0_[1] ),
        .O(sda_oe_r_i_11_n_0));
  LUT6 #(
    .INIT(64'h000000001111F111)) 
    sda_oe_r_i_12
       (.I0(\state_reg_n_0_[0] ),
        .I1(\state_reg_n_0_[1] ),
        .I2(phase[1]),
        .I3(phase[0]),
        .I4(\state_reg_n_0_[3] ),
        .I5(\state_reg_n_0_[2] ),
        .O(sda_oe_r_i_12_n_0));
  LUT5 #(
    .INIT(32'hAAAAAA8A)) 
    sda_oe_r_i_13
       (.I0(\state_reg_n_0_[3] ),
        .I1(\state_reg_n_0_[0] ),
        .I2(phase[1]),
        .I3(\state_reg_n_0_[2] ),
        .I4(phase[0]),
        .O(sda_oe_r_i_13_n_0));
  LUT6 #(
    .INIT(64'hFFFFFFFFFFFFD000)) 
    sda_oe_r_i_2
       (.I0(\state[3]_i_9_n_0 ),
        .I1(sda_oe_r_i_7_n_0),
        .I2(\state_reg_n_0_[1] ),
        .I3(\state_reg_n_0_[2] ),
        .I4(sda_oe_r_i_8_n_0),
        .I5(\state_reg_n_0_[0] ),
        .O(sda_oe_r_i_2_n_0));
  LUT6 #(
    .INIT(64'hEEEEEEEEFEEEEEEE)) 
    sda_oe_r_i_3
       (.I0(sda_oe_r_i_9_n_0),
        .I1(sda_oe_r_i_10_n_0),
        .I2(\state_reg_n_0_[1] ),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state[3]_i_9_n_0 ),
        .I5(sda_oe_r_i_7_n_0),
        .O(sda_oe_r_i_3_n_0));
  LUT6 #(
    .INIT(64'hDFDDDFDFDDDDDDDD)) 
    sda_oe_r_i_4
       (.I0(\state_reg_n_0_[2] ),
        .I1(\state_reg_n_0_[1] ),
        .I2(led_OBUF[9]),
        .I3(sda_oe_r_i_7_n_0),
        .I4(\state[3]_i_9_n_0 ),
        .I5(wbuf_r[7]),
        .O(sda_oe_r_i_4_n_0));
  LUT6 #(
    .INIT(64'hFFFFFFFFFFFF8380)) 
    sda_oe_r_i_5
       (.I0(sda_oe_r_i_11_n_0),
        .I1(phase[0]),
        .I2(phase[1]),
        .I3(\state[3]_i_7_n_0 ),
        .I4(sda_oe_r_i_12_n_0),
        .I5(\rdata[7]_i_2_n_0 ),
        .O(sda_oe_r_i_5_n_0));
  LUT4 #(
    .INIT(16'hFF0D)) 
    sda_oe_r_i_6
       (.I0(\bit_cnt[2]_i_3_n_0 ),
        .I1(\state[3]_i_8_n_0 ),
        .I2(\phase[1]_i_2_n_0 ),
        .I3(sda_oe_r_i_13_n_0),
        .O(sda_oe_r_i_6_n_0));
  LUT4 #(
    .INIT(16'hFFEF)) 
    sda_oe_r_i_7
       (.I0(\byte_cnt_reg_n_0_[5] ),
        .I1(\byte_cnt_reg_n_0_[6] ),
        .I2(\byte_cnt_reg_n_0_[0] ),
        .I3(\byte_cnt_reg_n_0_[1] ),
        .O(sda_oe_r_i_7_n_0));
  LUT6 #(
    .INIT(64'h1414141414141400)) 
    sda_oe_r_i_8
       (.I0(data4[7]),
        .I1(\state_reg_n_0_[1] ),
        .I2(\state_reg_n_0_[2] ),
        .I3(\bit_cnt_reg_n_0_[1] ),
        .I4(\bit_cnt_reg_n_0_[0] ),
        .I5(\bit_cnt_reg_n_0_[2] ),
        .O(sda_oe_r_i_8_n_0));
  LUT5 #(
    .INIT(32'h0007FFFF)) 
    sda_oe_r_i_9
       (.I0(phase[1]),
        .I1(\shreg_reg_n_0_[7] ),
        .I2(\state_reg_n_0_[1] ),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[0] ),
        .O(sda_oe_r_i_9_n_0));
  FDPE sda_oe_r_reg
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .D(sda_oe_r_i_1_n_0),
        .PRE(\rst_sync_reg[1] ),
        .Q(i2c_sda_TRI));
  FDPE \sda_sync_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .D(\sda_sync_reg[0]_0 ),
        .PRE(\rst_sync_reg[1] ),
        .Q(\sda_sync_reg_n_0_[0] ));
  FDPE \sda_sync_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(1'b1),
        .D(\sda_sync_reg_n_0_[0] ),
        .PRE(\rst_sync_reg[1] ),
        .Q(sda_in));
  LUT6 #(
    .INIT(64'hF08888FFF0888800)) 
    \shreg[0]_i_1 
       (.I0(\state_reg_n_0_[0] ),
        .I1(wbuf_r[0]),
        .I2(sda_in),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[1] ),
        .I5(sw_IBUF[15]),
        .O(\shreg[0]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hF0B8B8FFF0B8B800)) 
    \shreg[1]_i_1 
       (.I0(wbuf_r[1]),
        .I1(\state_reg_n_0_[0] ),
        .I2(data4[1]),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[1] ),
        .I5(sw_IBUF[8]),
        .O(\shreg[1]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFBBBBF0008888F0)) 
    \shreg[2]_i_1 
       (.I0(wbuf_r[2]),
        .I1(\state_reg_n_0_[0] ),
        .I2(sw_IBUF[9]),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[1] ),
        .I5(data4[2]),
        .O(\shreg[2]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFBBBBF0008888F0)) 
    \shreg[3]_i_1 
       (.I0(wbuf_r[3]),
        .I1(\state_reg_n_0_[0] ),
        .I2(sw_IBUF[10]),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[1] ),
        .I5(data4[3]),
        .O(\shreg[3]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFBBBBF0008888F0)) 
    \shreg[4]_i_1 
       (.I0(wbuf_r[4]),
        .I1(\state_reg_n_0_[0] ),
        .I2(sw_IBUF[11]),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[1] ),
        .I5(data4[4]),
        .O(\shreg[4]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFBBBBF0008888F0)) 
    \shreg[5]_i_1 
       (.I0(wbuf_r[5]),
        .I1(\state_reg_n_0_[0] ),
        .I2(sw_IBUF[12]),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[1] ),
        .I5(data4[5]),
        .O(\shreg[5]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFBBBBF0008888F0)) 
    \shreg[6]_i_1 
       (.I0(wbuf_r[6]),
        .I1(\state_reg_n_0_[0] ),
        .I2(sw_IBUF[13]),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[1] ),
        .I5(data4[6]),
        .O(\shreg[6]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFBAAFBFFAAAAAAAA)) 
    \shreg[7]_i_1 
       (.I0(rw_r_i_1_n_0),
        .I1(\wbuf_r[7]_i_2_n_0 ),
        .I2(\shreg[7]_i_3_n_0 ),
        .I3(\state_reg_n_0_[0] ),
        .I4(\shreg[7]_i_4_n_0 ),
        .I5(\shreg[7]_i_5_n_0 ),
        .O(\shreg[7]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFBBBBF0008888F0)) 
    \shreg[7]_i_2 
       (.I0(wbuf_r[7]),
        .I1(\state_reg_n_0_[0] ),
        .I2(sw_IBUF[14]),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[1] ),
        .I5(data4[7]),
        .O(\shreg[7]_i_2_n_0 ));
  LUT6 #(
    .INIT(64'h000000000000FFDF)) 
    \shreg[7]_i_3 
       (.I0(\state[3]_i_9_n_0 ),
        .I1(\byte_cnt_reg_n_0_[1] ),
        .I2(\byte_cnt_reg_n_0_[0] ),
        .I3(\wbuf_r[7]_i_6_n_0 ),
        .I4(led_OBUF[9]),
        .I5(\wbuf_r[7]_i_5_n_0 ),
        .O(\shreg[7]_i_3_n_0 ));
  LUT6 #(
    .INIT(64'hFAFFEFFFEFFFFFFF)) 
    \shreg[7]_i_4 
       (.I0(\state_reg_n_0_[3] ),
        .I1(\bit_cnt[1]_i_3_n_0 ),
        .I2(phase[1]),
        .I3(phase[0]),
        .I4(\state_reg_n_0_[2] ),
        .I5(\state_reg_n_0_[1] ),
        .O(\shreg[7]_i_4_n_0 ));
  LUT6 #(
    .INIT(64'h0000000010000000)) 
    \shreg[7]_i_5 
       (.I0(\state[3]_i_8_n_0 ),
        .I1(div_cnt[1]),
        .I2(div_cnt[3]),
        .I3(div_cnt[4]),
        .I4(div_cnt[7]),
        .I5(\phase[1]_i_2_n_0 ),
        .O(\shreg[7]_i_5_n_0 ));
  FDCE \shreg_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(\shreg[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\shreg[0]_i_1_n_0 ),
        .Q(data4[1]));
  FDCE \shreg_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(\shreg[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\shreg[1]_i_1_n_0 ),
        .Q(data4[2]));
  FDCE \shreg_reg[2] 
       (.C(clk_IBUF_BUFG),
        .CE(\shreg[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\shreg[2]_i_1_n_0 ),
        .Q(data4[3]));
  FDCE \shreg_reg[3] 
       (.C(clk_IBUF_BUFG),
        .CE(\shreg[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\shreg[3]_i_1_n_0 ),
        .Q(data4[4]));
  FDCE \shreg_reg[4] 
       (.C(clk_IBUF_BUFG),
        .CE(\shreg[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\shreg[4]_i_1_n_0 ),
        .Q(data4[5]));
  FDCE \shreg_reg[5] 
       (.C(clk_IBUF_BUFG),
        .CE(\shreg[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\shreg[5]_i_1_n_0 ),
        .Q(data4[6]));
  FDCE \shreg_reg[6] 
       (.C(clk_IBUF_BUFG),
        .CE(\shreg[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\shreg[6]_i_1_n_0 ),
        .Q(data4[7]));
  FDCE \shreg_reg[7] 
       (.C(clk_IBUF_BUFG),
        .CE(\shreg[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\shreg[7]_i_2_n_0 ),
        .Q(\shreg_reg_n_0_[7] ));
  LUT4 #(
    .INIT(16'h1119)) 
    \state[0]_i_1 
       (.I0(\state_reg_n_0_[3] ),
        .I1(\state_reg_n_0_[0] ),
        .I2(\state_reg_n_0_[1] ),
        .I3(\state_reg_n_0_[2] ),
        .O(\state[0]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'h1151014150505050)) 
    \state[1]_i_1 
       (.I0(\state_reg_n_0_[3] ),
        .I1(\state_reg_n_0_[2] ),
        .I2(\state_reg_n_0_[1] ),
        .I3(\state[3]_i_6_n_0 ),
        .I4(\state[1]_i_2_n_0 ),
        .I5(\state_reg_n_0_[0] ),
        .O(\state[1]_i_1_n_0 ));
  LUT2 #(
    .INIT(4'h2)) 
    \state[1]_i_2 
       (.I0(rw_r),
        .I1(led_OBUF[9]),
        .O(\state[1]_i_2_n_0 ));
  LUT6 #(
    .INIT(64'h000031500000FF00)) 
    \state[2]_i_1 
       (.I0(led_OBUF[9]),
        .I1(\state[3]_i_6_n_0 ),
        .I2(\state_reg_n_0_[1] ),
        .I3(\state_reg_n_0_[2] ),
        .I4(\state_reg_n_0_[3] ),
        .I5(\state_reg_n_0_[0] ),
        .O(\state[2]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFFFBBBAAAAAAAAA)) 
    \state[3]_i_1 
       (.I0(rw_r_i_1_n_0),
        .I1(\state[3]_i_3_n_0 ),
        .I2(\state_reg_n_0_[3] ),
        .I3(\state_reg_n_0_[0] ),
        .I4(\state[3]_i_4_n_0 ),
        .I5(\state[3]_i_5_n_0 ),
        .O(\state[3]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'h0000EC2800000000)) 
    \state[3]_i_2 
       (.I0(led_OBUF[9]),
        .I1(\state_reg_n_0_[2] ),
        .I2(\state_reg_n_0_[1] ),
        .I3(\state[3]_i_6_n_0 ),
        .I4(\state_reg_n_0_[3] ),
        .I5(\state_reg_n_0_[0] ),
        .O(\state[3]_i_2_n_0 ));
  LUT2 #(
    .INIT(4'h7)) 
    \state[3]_i_3 
       (.I0(phase[1]),
        .I1(phase[0]),
        .O(\state[3]_i_3_n_0 ));
  LUT6 #(
    .INIT(64'h5555555500000001)) 
    \state[3]_i_4 
       (.I0(\state[3]_i_7_n_0 ),
        .I1(\bit_cnt_reg_n_0_[1] ),
        .I2(\bit_cnt_reg_n_0_[0] ),
        .I3(\bit_cnt_reg_n_0_[2] ),
        .I4(\state[3]_i_3_n_0 ),
        .I5(\state_reg_n_0_[3] ),
        .O(\state[3]_i_4_n_0 ));
  LUT5 #(
    .INIT(32'h00000080)) 
    \state[3]_i_5 
       (.I0(div_cnt[7]),
        .I1(div_cnt[4]),
        .I2(div_cnt[3]),
        .I3(div_cnt[1]),
        .I4(\state[3]_i_8_n_0 ),
        .O(\state[3]_i_5_n_0 ));
  LUT5 #(
    .INIT(32'h00000020)) 
    \state[3]_i_6 
       (.I0(\state[3]_i_9_n_0 ),
        .I1(\byte_cnt_reg_n_0_[1] ),
        .I2(\byte_cnt_reg_n_0_[0] ),
        .I3(\byte_cnt_reg_n_0_[6] ),
        .I4(\byte_cnt_reg_n_0_[5] ),
        .O(\state[3]_i_6_n_0 ));
  LUT2 #(
    .INIT(4'h1)) 
    \state[3]_i_7 
       (.I0(\state_reg_n_0_[1] ),
        .I1(\state_reg_n_0_[2] ),
        .O(\state[3]_i_7_n_0 ));
  LUT6 #(
    .INIT(64'hF2FFFFFFFFFFFFFF)) 
    \state[3]_i_8 
       (.I0(i2c_scl_TRI),
        .I1(scl_in),
        .I2(div_cnt[2]),
        .I3(div_cnt[6]),
        .I4(div_cnt[0]),
        .I5(div_cnt[5]),
        .O(\state[3]_i_8_n_0 ));
  LUT4 #(
    .INIT(16'h0001)) 
    \state[3]_i_9 
       (.I0(\byte_cnt_reg_n_0_[2] ),
        .I1(\byte_cnt_reg_n_0_[3] ),
        .I2(\byte_cnt_reg_n_0_[4] ),
        .I3(\byte_cnt_reg_n_0_[7] ),
        .O(\state[3]_i_9_n_0 ));
  FDCE \state_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(\state[3]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\state[0]_i_1_n_0 ),
        .Q(\state_reg_n_0_[0] ));
  FDCE \state_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(\state[3]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\state[1]_i_1_n_0 ),
        .Q(\state_reg_n_0_[1] ));
  FDCE \state_reg[2] 
       (.C(clk_IBUF_BUFG),
        .CE(\state[3]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\state[2]_i_1_n_0 ),
        .Q(\state_reg_n_0_[2] ));
  FDCE \state_reg[3] 
       (.C(clk_IBUF_BUFG),
        .CE(\state[3]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(\state[3]_i_2_n_0 ),
        .Q(\state_reg_n_0_[3] ));
  LUT1 #(
    .INIT(2'h1)) 
    \sync[1]_i_1 
       (.I0(Q),
        .O(\rst_sync_reg[1] ));
  LUT6 #(
    .INIT(64'hFFFF444F44444444)) 
    \wbuf_r[7]_i_1 
       (.I0(sw_IBUF[15]),
        .I1(rw_r_i_1_n_0),
        .I2(\wbuf_r[7]_i_2_n_0 ),
        .I3(\state[3]_i_6_n_0 ),
        .I4(\wbuf_r[7]_i_3_n_0 ),
        .I5(\wbuf_r[7]_i_4_n_0 ),
        .O(\wbuf_r[7]_i_1_n_0 ));
  LUT6 #(
    .INIT(64'hFFFFFFFFFFFEFFFF)) 
    \wbuf_r[7]_i_2 
       (.I0(\state[3]_i_3_n_0 ),
        .I1(\state_reg_n_0_[3] ),
        .I2(led_OBUF[9]),
        .I3(rw_r),
        .I4(\state_reg_n_0_[1] ),
        .I5(\state_reg_n_0_[2] ),
        .O(\wbuf_r[7]_i_2_n_0 ));
  LUT6 #(
    .INIT(64'h1110101011111111)) 
    \wbuf_r[7]_i_3 
       (.I0(\wbuf_r[7]_i_5_n_0 ),
        .I1(led_OBUF[9]),
        .I2(\wbuf_r[7]_i_6_n_0 ),
        .I3(\byte_cnt_reg_n_0_[1] ),
        .I4(\byte_cnt_reg_n_0_[0] ),
        .I5(\state[3]_i_9_n_0 ),
        .O(\wbuf_r[7]_i_3_n_0 ));
  LUT6 #(
    .INIT(64'h1000000000000000)) 
    \wbuf_r[7]_i_4 
       (.I0(\state[3]_i_8_n_0 ),
        .I1(div_cnt[1]),
        .I2(div_cnt[3]),
        .I3(div_cnt[4]),
        .I4(div_cnt[7]),
        .I5(\state_reg_n_0_[0] ),
        .O(\wbuf_r[7]_i_4_n_0 ));
  LUT5 #(
    .INIT(32'hFFFFDFFF)) 
    \wbuf_r[7]_i_5 
       (.I0(\state_reg_n_0_[2] ),
        .I1(\state_reg_n_0_[1] ),
        .I2(phase[1]),
        .I3(phase[0]),
        .I4(\state_reg_n_0_[3] ),
        .O(\wbuf_r[7]_i_5_n_0 ));
  LUT2 #(
    .INIT(4'hE)) 
    \wbuf_r[7]_i_6 
       (.I0(\byte_cnt_reg_n_0_[6] ),
        .I1(\byte_cnt_reg_n_0_[5] ),
        .O(\wbuf_r[7]_i_6_n_0 ));
  FDCE \wbuf_r_reg[0] 
       (.C(clk_IBUF_BUFG),
        .CE(\wbuf_r[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(sw_IBUF[0]),
        .Q(wbuf_r[0]));
  FDCE \wbuf_r_reg[1] 
       (.C(clk_IBUF_BUFG),
        .CE(\wbuf_r[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(sw_IBUF[1]),
        .Q(wbuf_r[1]));
  FDCE \wbuf_r_reg[2] 
       (.C(clk_IBUF_BUFG),
        .CE(\wbuf_r[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(sw_IBUF[2]),
        .Q(wbuf_r[2]));
  FDCE \wbuf_r_reg[3] 
       (.C(clk_IBUF_BUFG),
        .CE(\wbuf_r[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(sw_IBUF[3]),
        .Q(wbuf_r[3]));
  FDCE \wbuf_r_reg[4] 
       (.C(clk_IBUF_BUFG),
        .CE(\wbuf_r[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(sw_IBUF[4]),
        .Q(wbuf_r[4]));
  FDCE \wbuf_r_reg[5] 
       (.C(clk_IBUF_BUFG),
        .CE(\wbuf_r[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(sw_IBUF[5]),
        .Q(wbuf_r[5]));
  FDCE \wbuf_r_reg[6] 
       (.C(clk_IBUF_BUFG),
        .CE(\wbuf_r[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(sw_IBUF[6]),
        .Q(wbuf_r[6]));
  FDCE \wbuf_r_reg[7] 
       (.C(clk_IBUF_BUFG),
        .CE(\wbuf_r[7]_i_1_n_0 ),
        .CLR(\rst_sync_reg[1] ),
        .D(sw_IBUF[7]),
        .Q(wbuf_r[7]));
endmodule
`ifndef GLBL
`define GLBL
`timescale  1 ps / 1 ps

module glbl ();

    parameter ROC_WIDTH = 100000;
    parameter TOC_WIDTH = 0;
    parameter GRES_WIDTH = 10000;
    parameter GRES_START = 10000;

//--------   STARTUP Globals --------------
    wire GSR;
    wire GTS;
    wire GWE;
    wire PRLD;
    wire GRESTORE;
    tri1 p_up_tmp;
    tri (weak1, strong0) PLL_LOCKG = p_up_tmp;

    wire PROGB_GLBL;
    wire CCLKO_GLBL;
    wire FCSBO_GLBL;
    wire [3:0] DO_GLBL;
    wire [3:0] DI_GLBL;
   
    reg GSR_int;
    reg GTS_int;
    reg PRLD_int;
    reg GRESTORE_int;

//--------   JTAG Globals --------------
    wire JTAG_TDO_GLBL;
    wire JTAG_TCK_GLBL;
    wire JTAG_TDI_GLBL;
    wire JTAG_TMS_GLBL;
    wire JTAG_TRST_GLBL;

    reg JTAG_CAPTURE_GLBL;
    reg JTAG_RESET_GLBL;
    reg JTAG_SHIFT_GLBL;
    reg JTAG_UPDATE_GLBL;
    reg JTAG_RUNTEST_GLBL;

    reg JTAG_SEL1_GLBL = 0;
    reg JTAG_SEL2_GLBL = 0 ;
    reg JTAG_SEL3_GLBL = 0;
    reg JTAG_SEL4_GLBL = 0;

    reg JTAG_USER_TDO1_GLBL = 1'bz;
    reg JTAG_USER_TDO2_GLBL = 1'bz;
    reg JTAG_USER_TDO3_GLBL = 1'bz;
    reg JTAG_USER_TDO4_GLBL = 1'bz;

    assign (strong1, weak0) GSR = GSR_int;
    assign (strong1, weak0) GTS = GTS_int;
    assign (weak1, weak0) PRLD = PRLD_int;
    assign (strong1, weak0) GRESTORE = GRESTORE_int;

    initial begin
	GSR_int = 1'b1;
	PRLD_int = 1'b1;
	#(ROC_WIDTH)
	GSR_int = 1'b0;
	PRLD_int = 1'b0;
    end

    initial begin
	GTS_int = 1'b1;
	#(TOC_WIDTH)
	GTS_int = 1'b0;
    end

    initial begin 
	GRESTORE_int = 1'b0;
	#(GRES_START);
	GRESTORE_int = 1'b1;
	#(GRES_WIDTH);
	GRESTORE_int = 1'b0;
    end

endmodule
`endif
