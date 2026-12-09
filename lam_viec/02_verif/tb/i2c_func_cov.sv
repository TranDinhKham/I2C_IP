//==============================================================================
// File      : i2c_func_cov.sv
// Mo ta     : Functional coverage cho loi i2c_master, viet bang bo dem thuong
//             (Icarus chua ho tro covergroup). CHI dung cho mo phong.
//   - Gan vao moi testbench; cuoi mo phong (khoi final) in moi bin:
//         FCOV <TAG> <stt> <ten_bin> <so_lan>
//   - 02_verif/scripts/cov_merge.py gop cac log -> bao cao % bin.
//   - Mot so bin can tin hieu ben trong DUT (trang thai FSM, stretch...):
//     day la coverage "hop trang", chi do muc do kich thich, khong dung de
//     ket luan dung/sai (viec do la cua check, SVA va mo hinh chuan).
//
// Nhom bin (77):
//   ST_*     10  moi trang thai FSM duoc vao
//   TR_*     15  moi cung chuyen trang thai hop le
//   TX_*      4  rw x use_reg cua giao dich duoc nhan
//   NB_*     12  lop nbytes {0,1,2,3-15,16-254,255} x {ghi, doc}
//   NACK_*    7  vi tri slave NACK
//   STR_*     9  clock stretching that (SCL bi giu >= 10 chu ky) o moi trang thai
//   RST_*     9  reset bat dong bo xay ra o moi trang thai khac IDLE
//   MISC_*    3  start khi busy (bi bo qua), ack_err giu khi ranh, start xoa ack_err
//   DW_/DR_*  8  mau du lieu ghi/doc 00, FF, 55, AA
// Ngoai ra dem cung chuyen KHONG hop le (phai = 0), in rieng: FCOV_ILLEGAL.
//==============================================================================
`timescale 1ns/1ps
module i2c_func_cov #(
    parameter TAG = "tb"
)(
    input wire       clk,
    input wire       rst_n,
    input wire       start,
    input wire       busy,
    input wire       rw,
    input wire       use_reg,
    input wire [7:0] nbytes,
    input wire [7:0] wdata,
    input wire       wdata_taken,
    input wire [7:0] rdata,
    input wire       rdata_valid,
    input wire       ack_err,
    // tin hieu ben trong DUT (hop trang)
    input wire [3:0] state,
    input wire       stretch,
    input wire       rw_r,
    input wire       reg_phase,
    input wire [7:0] byte_cnt
);
    localparam [3:0] S_IDLE = 0, S_START = 1, S_ADDR = 2, S_ADDR_ACK = 3, S_WRITE = 4,
                     S_WRITE_ACK = 5, S_READ = 6, S_READ_ACK = 7, S_STOP = 8, S_RESTART = 9;
    localparam integer NB = 77;
    localparam integer B_ST = 0, B_TR = 10, B_TX = 25, B_NB = 29, B_NACK = 41,
                       B_STR = 48, B_RST = 57, B_MISC = 66, B_D = 69;

    integer cnt [0:NB-1];
    integer illegal = 0;
    integer i;
    initial for (i = 0; i < NB; i = i + 1) cnt[i] = 0;

    function automatic string sname(input [3:0] s);
        case (s)
            S_IDLE: sname = "IDLE";   S_START: sname = "START";  S_ADDR: sname = "ADDR";
            S_ADDR_ACK: sname = "ADDR_ACK"; S_WRITE: sname = "WRITE"; S_WRITE_ACK: sname = "WRITE_ACK";
            S_READ: sname = "READ";   S_READ_ACK: sname = "READ_ACK"; S_STOP: sname = "STOP";
            S_RESTART: sname = "RESTART"; default: sname = "?";
        endcase
    endfunction

    // so thu tu cung chuyen hop le, -1 neu khong hop le
    function automatic integer arc(input [3:0] a, input [3:0] b);
        arc = -1;
        case ({a, b})
            {S_IDLE, S_START}:          arc = 0;
            {S_START, S_ADDR}:          arc = 1;
            {S_ADDR, S_ADDR_ACK}:       arc = 2;
            {S_ADDR_ACK, S_WRITE}:      arc = 3;
            {S_ADDR_ACK, S_READ}:       arc = 4;
            {S_ADDR_ACK, S_STOP}:       arc = 5;
            {S_WRITE, S_WRITE_ACK}:     arc = 6;
            {S_WRITE_ACK, S_WRITE}:     arc = 7;
            {S_WRITE_ACK, S_STOP}:      arc = 8;
            {S_WRITE_ACK, S_RESTART}:   arc = 9;
            {S_RESTART, S_START}:       arc = 10;
            {S_READ, S_READ_ACK}:       arc = 11;
            {S_READ_ACK, S_READ}:       arc = 12;
            {S_READ_ACK, S_STOP}:       arc = 13;
            {S_STOP, S_IDLE}:           arc = 14;
            default:                    arc = -1;
        endcase
    endfunction

    function automatic string bin_name(input integer b);
        integer k;
        if (b < B_TR) bin_name = {"ST_", sname(b)};
        else if (b < B_TX) begin
            case (b - B_TR)
                0: bin_name = "TR_IDLE>START";        1: bin_name = "TR_START>ADDR";
                2: bin_name = "TR_ADDR>ADDR_ACK";     3: bin_name = "TR_ADDR_ACK>WRITE";
                4: bin_name = "TR_ADDR_ACK>READ";     5: bin_name = "TR_ADDR_ACK>STOP";
                6: bin_name = "TR_WRITE>WRITE_ACK";   7: bin_name = "TR_WRITE_ACK>WRITE";
                8: bin_name = "TR_WRITE_ACK>STOP";    9: bin_name = "TR_WRITE_ACK>RESTART";
                10: bin_name = "TR_RESTART>START";    11: bin_name = "TR_READ>READ_ACK";
                12: bin_name = "TR_READ_ACK>READ";    13: bin_name = "TR_READ_ACK>STOP";
                default: bin_name = "TR_STOP>IDLE";
            endcase
        end else if (b < B_NB) begin
            case (b - B_TX)
                0: bin_name = "TX_GHI_TRUC_TIEP";  1: bin_name = "TX_GHI_THANH_GHI";
                2: bin_name = "TX_DOC_TRUC_TIEP";  default: bin_name = "TX_DOC_THANH_GHI";
            endcase
        end else if (b < B_NACK) begin
            k = b - B_NB;
            bin_name = {(k < 6) ? "NB_GHI_" : "NB_DOC_",
                        (k % 6 == 0) ? "0" : (k % 6 == 1) ? "1" : (k % 6 == 2) ? "2" :
                        (k % 6 == 3) ? "3-15" : (k % 6 == 4) ? "16-254" : "255"};
        end else if (b < B_STR) begin
            case (b - B_NACK)
                0: bin_name = "NACK_DIA_CHI_GHI";         1: bin_name = "NACK_DIA_CHI_DOC";
                2: bin_name = "NACK_DIA_CHI_CO_THANH_GHI"; 3: bin_name = "NACK_BYTE_THANH_GHI";
                4: bin_name = "NACK_DU_LIEU_GIUA";        5: bin_name = "NACK_DU_LIEU_CUOI";
                default: bin_name = "NACK_DIA_CHI_DOC_SAU_SR";
            endcase
        end else if (b < B_RST) bin_name = {"STR_", sname(b - B_STR + 1)};
        else if (b < B_MISC) bin_name = {"RST_", sname(b - B_RST + 1)};
        else if (b < B_D) begin
            case (b - B_MISC)
                0: bin_name = "MISC_START_KHI_BUSY_BI_BO_QUA";
                1: bin_name = "MISC_ACK_ERR_GIU_KHI_RANH";
                default: bin_name = "MISC_START_XOA_ACK_ERR";
            endcase
        end else begin
            k = b - B_D;
            bin_name = {(k < 4) ? "DW_" : "DR_",
                        (k % 4 == 0) ? "00" : (k % 4 == 1) ? "FF" : (k % 4 == 2) ? "55" : "AA"};
        end
    endfunction

    function automatic integer nb_class(input [7:0] n);
        if (n == 0) nb_class = 0;
        else if (n == 1) nb_class = 1;
        else if (n == 2) nb_class = 2;
        else if (n <= 15) nb_class = 3;
        else if (n <= 254) nb_class = 4;
        else nb_class = 5;
    endfunction

    function automatic integer pat(input [7:0] v);
        case (v) 8'h00: pat = 0; 8'hFF: pat = 1; 8'h55: pat = 2; 8'hAA: pat = 3; default: pat = -1; endcase
    endfunction

    reg [3:0] state_q = S_IDLE;
    reg       sr_seen = 1'b0;      // da co repeated START trong giao dich
    integer   str_len = 0;
    reg [7:0] wdata_prev = 8'h00;
    integer   a;

    always @(posedge clk) if (rst_n) begin
        cnt[B_ST + state] = cnt[B_ST + state] + 1;
        if (state != state_q) begin
            a = arc(state_q, state);
            if (a >= 0) cnt[B_TR + a] = cnt[B_TR + a] + 1;
            else begin
                illegal = illegal + 1;
                $display("FCOV_ILLEGAL_ARC %s>%s t=%0t", sname(state_q), sname(state), $time);
            end
            // vi tri NACK: roi ACK sang STOP vi slave NACK
            if (state == S_STOP && state_q == S_ADDR_ACK) begin
                if (reg_phase)       cnt[B_NACK + 2] = cnt[B_NACK + 2] + 1;
                else if (sr_seen)    cnt[B_NACK + 6] = cnt[B_NACK + 6] + 1;
                else if (rw_r)       cnt[B_NACK + 1] = cnt[B_NACK + 1] + 1;
                else                 cnt[B_NACK + 0] = cnt[B_NACK + 0] + 1;
            end
            if (state == S_STOP && state_q == S_WRITE_ACK && ack_err) begin
                if (reg_phase)              cnt[B_NACK + 3] = cnt[B_NACK + 3] + 1;
                else if (byte_cnt == 8'd1)  cnt[B_NACK + 5] = cnt[B_NACK + 5] + 1;
                else                        cnt[B_NACK + 4] = cnt[B_NACK + 4] + 1;
            end
        end
        if (state == S_RESTART) sr_seen = 1'b1;
        if (state == S_IDLE)    sr_seen = 1'b0;

        // clock stretching that: SCL bi giu thap lien tuc >= 10 chu ky clk
        if (stretch && state != S_IDLE) begin
            str_len = str_len + 1;
            if (str_len == 10) cnt[B_STR + state - 1] = cnt[B_STR + state - 1] + 1;
        end else str_len = 0;

        // giao dich duoc nhan
        if (start && !busy) begin
            cnt[B_TX + {rw, use_reg}] = cnt[B_TX + {rw, use_reg}] + 1;
            cnt[B_NB + (rw ? 6 : 0) + nb_class(nbytes)] = cnt[B_NB + (rw ? 6 : 0) + nb_class(nbytes)] + 1;
            if (ack_err) cnt[B_MISC + 2] = cnt[B_MISC + 2] + 1;
        end
        if (start && busy) cnt[B_MISC + 0] = cnt[B_MISC + 0] + 1;
        if (!busy && ack_err) cnt[B_MISC + 1] = cnt[B_MISC + 1] + 1;

        if (wdata_taken && pat(wdata_prev) >= 0) cnt[B_D + pat(wdata_prev)] = cnt[B_D + pat(wdata_prev)] + 1;
        if (rdata_valid && pat(rdata) >= 0)      cnt[B_D + 4 + pat(rdata)] = cnt[B_D + 4 + pat(rdata)] + 1;
        state_q = state;
    end
    always @(posedge clk) wdata_prev <= wdata;

    // reset bat dong bo: ghi nhan trang thai cuoi cung truoc reset
    always @(negedge rst_n) begin
        if (state_q != S_IDLE && state_q <= S_RESTART)
            cnt[B_RST + state_q - 1] = cnt[B_RST + state_q - 1] + 1;
        state_q = S_IDLE;
        str_len = 0;
        sr_seen = 1'b0;
    end

    final begin
        for (i = 0; i < NB; i = i + 1)
            $display("FCOV %s %0d %s %0d", TAG, i, bin_name(i), cnt[i]);
        $display("FCOV_ILLEGAL %s %0d", TAG, illegal);
    end
endmodule
