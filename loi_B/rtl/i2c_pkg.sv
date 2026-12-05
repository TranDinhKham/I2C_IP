// ============================================================================
// Package     : i2c_pkg
// Description : Shared type definitions for the I2C master core.
//               bit_cmd_e - command issued by i2c_byte_ctrl to i2c_bit_ctrl.
//                 BC_START : generate START or repeated START
//                 BC_STOP  : generate STOP
//                 BC_BIT   : transfer one bit (din = 1 releases SDA, which is
//                            also how a bit is read; chk enables the
//                            arbitration check for master-transmitted bits)
// ============================================================================
`timescale 1ns/1ps
package i2c_pkg;

    typedef enum logic [1:0] {
        BC_NOP   = 2'd0,
        BC_START = 2'd1,
        BC_STOP  = 2'd2,
        BC_BIT   = 2'd3
    } bit_cmd_e;

endpackage
