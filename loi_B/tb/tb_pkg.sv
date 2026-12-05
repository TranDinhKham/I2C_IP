// ============================================================================
// Package     : tb_pkg
// Description : Shared testbench state: assertion failure counter (written by
//               the bound SVA module and by the port-level checkers) and the
//               cause tag of the next expected arbitration-lost event
//               (used by the coverage collector).
// ============================================================================
`timescale 1ns/1ps
package tb_pkg;
    int ast_fail  = 0;      // number of assertion failures (all checkers)
    int ast_print = 0;      // number of failures printed so far

    // cause of the AL event a test is about to provoke (for coverage)
    typedef enum int {AL_NONE = 0, AL_A1_DATA = 1, AL_A1_NACK = 2, AL_A4 = 3, AL_A6 = 4} al_cause_e;
    al_cause_e al_cause = AL_NONE;

    // setter (some simulators do not allow assigning package variables
    // through a scoped name from a module)
    function automatic void set_al_cause(input al_cause_e c);
        al_cause = c;
    endfunction

    function automatic void ast_failed(input string id, input string msg);
        ast_fail++;
        if (ast_print < 50) begin
            ast_print++;
            $display("[%0t] ASSERTION FAILED: %s %s", $time, id, msg);
        end
    endfunction
endpackage
