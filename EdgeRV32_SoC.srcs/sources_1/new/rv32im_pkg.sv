`timescale 1ns / 1ps

package rv32im_pkg;
  typedef enum logic [2:0] {
    MULDIV_MUL    = 3'd0, // MUL    (lower 32 bits)
    MULDIV_MULH   = 3'd1, // MULH   (signed x signed, upper 32)
    MULDIV_MULHSU = 3'd2, // MULHSU (signed x unsigned, upper 32)
    MULDIV_MULHU  = 3'd3, // MULHU  (unsigned x unsigned, upper 32)
    MULDIV_DIV    = 3'd4, // DIV    (signed)
    MULDIV_DIVU   = 3'd5, // DIVU   (unsigned)
    MULDIV_REM    = 3'd6, // REM    (signed)
    MULDIV_REMU   = 3'd7  // REMU   (unsigned)
  } muldiv_op_e;

  function automatic logic is_muldiv_funct3(input logic [2:0] funct3);
    return 1'b1; // All 8 funct3 values in OP with funct7==7'b0000001 are RV32M
  endfunction
endpackage

