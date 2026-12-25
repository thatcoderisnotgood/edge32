`timescale 1ns / 1ps

module hazard_unit (
  input  logic [4:0] if_id_rs1,
  input  logic [4:0] if_id_rs2,
  input  logic       if_id_uses_rs1,
  input  logic       if_id_uses_rs2,
  input  logic [4:0] id_ex_rs1,
  input  logic [4:0] id_ex_rs2,
  input  logic [4:0] id_ex_rd,
  input  logic       id_ex_mem_read,
  input  logic [4:0] ex_mem_rd,
  input  logic       ex_mem_reg_write,
  input  logic [4:0] mem_wb_rd,
  input  logic       mem_wb_reg_write,
  input  logic       ex_redirect,
  input  logic       muldiv_busy,
  output logic [1:0] fwd_a,
  output logic [1:0] fwd_b,
  output logic       stall_if,
  output logic       stall_id,
  output logic       flush_id,
  output logic       flush_ex
);
  logic load_use_hazard;

  always_comb begin
    // EX/MEM and MEM/WB forwarding
    if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs1))
      fwd_a = 2'b10;
    else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs1))
      fwd_a = 2'b01;
    else
      fwd_a = 2'b00;

    if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs2))
      fwd_b = 2'b10;
    else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs2))
      fwd_b = 2'b01;
    else
      fwd_b = 2'b00;

    // Load-use hazard detection
    load_use_hazard = id_ex_mem_read && (id_ex_rd != 5'd0) &&
      ((if_id_uses_rs1 && (id_ex_rd == if_id_rs1)) ||
       (if_id_uses_rs2 && (id_ex_rd == if_id_rs2)));

    // Control hazards + MULDIV stall
    stall_if = muldiv_busy || load_use_hazard;
    stall_id = muldiv_busy || load_use_hazard;
    flush_id = !muldiv_busy && ex_redirect;
    flush_ex = muldiv_busy || load_use_hazard || ex_redirect;
  end
endmodule

