// ============================================================================
// Module      : i2c_coverage
// Description : Functional coverage of the verification plan (section 6.1).
//               Compiled only when COVERAGE is defined (Verilator, Questa,
//               XSim). FSM covergroups use the internal state of the RTL and
//               are excluded for netlist simulation (GATE_SIM).
//   cg_bit_fsm  : 16 states + 30 transitions of i2c_bit_ctrl
//                 (15 forward transitions, 15 "X -> IDLE" incl. aborts)
//   cg_byte_fsm : 6 states + 13 transitions of i2c_byte_ctrl
//   cg_cmd      : every valid CMD combination accepted (go), RD ACK/NACK
//   cg_byte     : ACK/NACK of bytes written by the DUT, master ACK/NACK
//   cg_txn      : length 1 / 2 / 3..15 / >=16, repeated START, stretching,
//                 speed 100k/400k, direction, crosses with speed
//   cg_al       : arbitration-lost causes provoked by the tests
// ============================================================================
`timescale 1ns/1ps
`ifdef COVERAGE
module i2c_coverage (
    input logic       clk,
    input logic       rst_n,
    input logic [3:0] bit_state,
    input logic [2:0] byte_state,
    input logic       go,
    input logic       c_sta,
    input logic       c_sto,
    input logic       c_rd,
    input logic       c_wr,
    input logic       c_ack,
    input logic       al_flag,
    // from the bus monitor
    input logic       byte_stb,
    input logic       byte_ack,
    input logic       byte_is_addr,
    input logic       byte_master_tx,
    input logic       byte_dut_clk,
    input logic       txn_stb,
    input int         txn_len,
    input logic       txn_sr,
    input logic       txn_read,
    input logic       txn_stretch,
    input int         txn_mode
);
    import tb_pkg::*;

`ifndef GATE_SIM
    covergroup cg_bit_fsm @(posedge clk iff rst_n);
        option.per_instance = 1;
        cp_state: coverpoint bit_state {
            bins IDLE = {0}; bins STA_HOLD = {1}; bins STA_REL_SDA = {2}; bins STA_WAIT_SCL = {3};
            bins STA_SETUP = {4}; bins STA_HOLD_STA = {5}; bins STO_HOLD = {6}; bins STO_LOW_SDA = {7};
            bins STO_WAIT_SCL = {8}; bins STO_SETUP = {9}; bins STO_BUF = {10}; bins BIT_HOLD = {11};
            bins BIT_SETUP = {12}; bins BIT_WAIT_SCL = {13}; bins BIT_HIGH1 = {14}; bins BIT_HIGH2 = {15};
        }
        cp_trans: coverpoint bit_state {
            // forward transitions
            bins idle_sta   = (0 => 1);   bins idle_sto  = (0 => 6);   bins idle_bit  = (0 => 11);
            bins sta_1_2    = (1 => 2);   bins sta_2_3   = (2 => 3);   bins sta_3_4   = (3 => 4);
            bins sta_4_5    = (4 => 5);
            bins sto_6_7    = (6 => 7);   bins sto_7_8   = (7 => 8);   bins sto_8_9   = (8 => 9);
            bins sto_9_10   = (9 => 10);
            bins bit_11_12  = (11 => 12); bins bit_12_13 = (12 => 13); bins bit_13_14 = (13 => 14);
            bins bit_14_15  = (14 => 15);
            // return to IDLE: normal end (5, 10, 15), AL (4 = A2, 14 = A1, 10 = A3) or abort
            bins to_idle_1  = (1 => 0);   bins to_idle_2  = (2 => 0);   bins to_idle_3  = (3 => 0);
            bins to_idle_4  = (4 => 0);   bins to_idle_5  = (5 => 0);   bins to_idle_6  = (6 => 0);
            bins to_idle_7  = (7 => 0);   bins to_idle_8  = (8 => 0);   bins to_idle_9  = (9 => 0);
            bins to_idle_10 = (10 => 0);  bins to_idle_11 = (11 => 0);  bins to_idle_12 = (12 => 0);
            bins to_idle_13 = (13 => 0);  bins to_idle_14 = (14 => 0);  bins to_idle_15 = (15 => 0);
        }
    endgroup

    covergroup cg_byte_fsm @(posedge clk iff rst_n);
        option.per_instance = 1;
        cp_state: coverpoint byte_state {
            bins B_IDLE = {0}; bins B_START = {1}; bins B_WRITE = {2};
            bins B_READ = {3}; bins B_ACK = {4};   bins B_STOP = {5};
        }
        cp_trans: coverpoint byte_state {
            bins idle_start = (0 => 1); bins idle_write = (0 => 2); bins idle_read = (0 => 3);
            bins idle_stop  = (0 => 5); bins start_write = (1 => 2); bins write_ack = (2 => 4);
            bins read_ack   = (3 => 4); bins ack_stop    = (4 => 5); bins ack_idle  = (4 => 0);
            bins stop_idle  = (5 => 0);
            bins start_abort = (1 => 0); bins write_abort = (2 => 0); bins read_abort = (3 => 0);
        }
    endgroup

    covergroup cg_cmd @(posedge clk iff (rst_n && go));
        option.per_instance = 1;
        cp_cmd: coverpoint {c_sta, c_sto, c_rd, c_wr} {
            bins sta_wr     = {4'b1001};
            bins sta_wr_sto = {4'b1101};
            bins wr         = {4'b0001};
            bins wr_sto     = {4'b0101};
            bins rd         = {4'b0010};
            bins rd_sto     = {4'b0110};
            bins sto        = {4'b0100};
        }
        cp_rd_ack: coverpoint c_ack iff (c_rd) {
            bins send_ack  = {1'b0};
            bins send_nack = {1'b1};
        }
    endgroup

    cg_bit_fsm  cg_bit_fsm_i  = new();
    cg_byte_fsm cg_byte_fsm_i = new();
    cg_cmd      cg_cmd_i      = new();
`endif

    // ---------------- bus-level (monitor) ----------------
    logic s_ack, s_master_ack_bin;
    covergroup cg_byte;
        option.per_instance = 1;
        cp_rxack: coverpoint s_ack {                  // bytes written by the DUT
            bins ACK  = {1'b0};
            bins NACK = {1'b1};
        }
    endgroup
    covergroup cg_master_ack;
        option.per_instance = 1;
        cp_master_ack: coverpoint s_master_ack_bin {  // bytes read by the DUT
            bins ACK  = {1'b0};
            bins NACK = {1'b1};
        }
    endgroup

    int   s_len;
    logic s_sr, s_stretch, s_read;
    int   s_mode;
    covergroup cg_txn;
        option.per_instance = 1;
        cp_len: coverpoint s_len {
            bins len_1     = {1};
            bins len_2     = {2};
            bins len_3_15  = {[3:15]};
            bins len_16_up = {[16:$]};
        }
        cp_sr:      coverpoint s_sr      { bins no_sr = {1'b0};      bins sr = {1'b1}; }
        cp_stretch: coverpoint s_stretch { bins no_stretch = {1'b0}; bins stretch = {1'b1}; }
        cp_speed:   coverpoint s_mode    { bins k100 = {0};          bins k400 = {1}; }
        cp_dir:     coverpoint s_read    { bins write = {1'b0};      bins read = {1'b1}; }
        x_speed_len:     cross cp_speed, cp_len;
        x_speed_sr:      cross cp_speed, cp_sr;
        x_speed_stretch: cross cp_speed, cp_stretch;
    endgroup

    int s_cause;
    covergroup cg_al;
        option.per_instance = 1;
        cp_cause: coverpoint s_cause {
            bins a1_data = {AL_A1_DATA};
            bins a1_nack = {AL_A1_NACK};
            bins a4      = {AL_A4};
            bins a6      = {AL_A6};
        }
    endgroup

    cg_byte       cg_byte_i       = new();
    cg_master_ack cg_master_ack_i = new();
    cg_txn        cg_txn_i        = new();
    cg_al         cg_al_i         = new();

    always @(byte_stb) begin
        if ($realtime > 0 && byte_dut_clk) begin
            if (byte_master_tx) begin
                s_ack = byte_ack;
                cg_byte_i.sample();
            end else begin
                s_master_ack_bin = byte_ack;
                cg_master_ack_i.sample();
            end
        end
    end

    always @(txn_stb) begin
        s_len = txn_len; s_sr = txn_sr; s_stretch = txn_stretch; s_read = txn_read; s_mode = txn_mode;
        if ($realtime > 0 && txn_len > 0) cg_txn_i.sample();
    end

    always @(posedge al_flag) begin
        s_cause = int'(al_cause);
        if (al_cause != AL_NONE) cg_al_i.sample();
    end
endmodule
`endif
