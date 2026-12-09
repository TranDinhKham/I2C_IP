# Tong hop ASIC - sky130_fd_sc_hd

Netlist: `i2c_master_sky130.v` (anh xa theo corner ss_n40C_1v40, muc tieu ABC 6,75 ns, driver buf_2, tai 17,5 fF)

## Doi chieu muc tieu PPA (00_doc/ppa_targets.json)

| Chi tieu | Do duoc | Muc tieu | Ket qua |
|---|---|---|---|
| Dien tich cell (tt) | 4105.2 um2 | <= 5000 um2 | DAT |
| So flip-flop | 76  | = 76 (bang RTL)  | DAT |
| Tre duong gang netlist chinh o ss (thanh ghi -> thanh ghi, bat dau \byte_cnt [4]) | 6889 ps | <= 8750 ps | DAT |
| Ro ri (tt) | 1.71 nW | <= 50 nW | DAT |
| Netlist sach (khong cell generic, khong latch, khong cell cam, check) | co  | co  | DAT |

## Duong gang (ABC stime -p, netlist chinh, corner ss)

Bat dau: `\byte_cnt [4]` (thanh ghi) - tong tre to hop 6889.18 ps

Chuoi cell: pi -> sky130_fd_sc_hd__or4_1 -> sky130_fd_sc_hd__nor3_2 -> sky130_fd_sc_hd__and3b_1 -> sky130_fd_sc_hd__buf_4 -> sky130_fd_sc_hd__o22ai_1 -> sky130_fd_sc_hd__o2111ai_2 -> sky130_fd_sc_hd__o21ai_4 -> sky130_fd_sc_hd__mux2_4

## Theo corner (anh xa lai doc lap moi corner, uoc luong)

| Corner | Thu vien | Tre ABC (uoc luong) | Ro ri |
|---|---|---|---|
| tt | `sky130_fd_sc_hd__tt_025C_1v80.lib` | 2147 ps | 1.71 nW |
| ss | `sky130_fd_sc_hd__ss_n40C_1v40.lib` | 6889 ps | 0.10 nW |
| ff | `sky130_fd_sc_hd__ff_100C_1v95.lib` | 1306 ps | 4871.99 nW |

Dien tich giong nhau o 3 corner (cung bo cell). Tre ABC la do sau to hop lon nhat sau anh xa,
chua tinh setup cua FF, skew, tai day that -> chi la uoc luong; STA day du o Ngay 6.

## Cell dung (435 cell, 63 loai)

| Cell | So luong |
|---|---|
| sky130_fd_sc_hd__dfrtp_1 | 68 |
| sky130_fd_sc_hd__nand2_1 | 67 |
| sky130_fd_sc_hd__nor2_1 | 47 |
| sky130_fd_sc_hd__a21oi_1 | 39 |
| sky130_fd_sc_hd__o21ai_0 | 36 |
| sky130_fd_sc_hd__mux2_2 | 16 |
| sky130_fd_sc_hd__nor3_1 | 13 |
| sky130_fd_sc_hd__buf_1 | 9 |
| sky130_fd_sc_hd__mux2i_1 | 9 |
| sky130_fd_sc_hd__o22ai_1 | 9 |
| sky130_fd_sc_hd__dfstp_1 | 8 |
| sky130_fd_sc_hd__mux2_4 | 8 |
| sky130_fd_sc_hd__nand3_1 | 8 |
| sky130_fd_sc_hd__clkbuf_1 | 7 |
| sky130_fd_sc_hd__buf_8 | 5 |
| sky130_fd_sc_hd__inv_1 | 5 |
| sky130_fd_sc_hd__o31ai_1 | 5 |
| sky130_fd_sc_hd__buf_2 | 4 |
| sky130_fd_sc_hd__or2_1 | 4 |
| sky130_fd_sc_hd__or4_1 | 4 |
| sky130_fd_sc_hd__and2_1 | 3 |
| sky130_fd_sc_hd__and3_1 | 3 |
| sky130_fd_sc_hd__clkbuf_2 | 3 |
| sky130_fd_sc_hd__nor2b_1 | 3 |
| sky130_fd_sc_hd__o21a_1 | 3 |
| sky130_fd_sc_hd__a211oi_1 | 2 |
| sky130_fd_sc_hd__a22o_1 | 2 |
| sky130_fd_sc_hd__a31oi_1 | 2 |
| sky130_fd_sc_hd__a31oi_4 | 2 |
| sky130_fd_sc_hd__a32o_1 | 2 |
| sky130_fd_sc_hd__buf_6 | 2 |
| sky130_fd_sc_hd__nand4_1 | 2 |
| sky130_fd_sc_hd__nor3_2 | 2 |
| sky130_fd_sc_hd__nor4_1 | 2 |
| sky130_fd_sc_hd__o2111ai_1 | 2 |
| sky130_fd_sc_hd__or3_1 | 2 |
| sky130_fd_sc_hd__a211o_1 | 1 |
| sky130_fd_sc_hd__a41oi_1 | 1 |
| sky130_fd_sc_hd__and2_0 | 1 |
| sky130_fd_sc_hd__and2b_1 | 1 |
| sky130_fd_sc_hd__and3b_1 | 1 |
| sky130_fd_sc_hd__and4_1 | 1 |
| sky130_fd_sc_hd__buf_4 | 1 |
| sky130_fd_sc_hd__nand2b_1 | 1 |
| sky130_fd_sc_hd__nand4b_1 | 1 |
| sky130_fd_sc_hd__nor2_2 | 1 |
| sky130_fd_sc_hd__nor2_4 | 1 |
| sky130_fd_sc_hd__nor2_8 | 1 |
| sky130_fd_sc_hd__nor3_4 | 1 |
| sky130_fd_sc_hd__nor3b_1 | 1 |
| sky130_fd_sc_hd__nor3b_2 | 1 |
| sky130_fd_sc_hd__nor4_4 | 1 |
| sky130_fd_sc_hd__o2111ai_2 | 1 |
| sky130_fd_sc_hd__o21ai_1 | 1 |
| sky130_fd_sc_hd__o21ai_2 | 1 |
| sky130_fd_sc_hd__o21ai_4 | 1 |
| sky130_fd_sc_hd__o221ai_1 | 1 |
| sky130_fd_sc_hd__o31a_1 | 1 |
| sky130_fd_sc_hd__o32ai_1 | 1 |
| sky130_fd_sc_hd__o41ai_1 | 1 |
| sky130_fd_sc_hd__or3b_1 | 1 |
| sky130_fd_sc_hd__xnor2_1 | 1 |
| sky130_fd_sc_hd__xor2_1 | 1 |

ASIC_SYN_PASSED
