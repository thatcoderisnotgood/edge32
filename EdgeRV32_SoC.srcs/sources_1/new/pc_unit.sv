`timescale 1ns / 1ps

module pc_unit #(
    parameter logic [31:0] RESET_PC = 32'h0000_0000
)(
    input  logic        clk,
    input  logic        rst,               // Synchronous active-high reset
    input  logic        en,                // 1: update PC, 0: hold/stall PC
    input  logic        branch_taken,
    input  logic        jump,              // High for JAL or JALR
    input  logic        jalr,              // High only for JALR
    input  logic [31:0] branch_jal_target, // From EX stage (PC_EX + imm_B / imm_J)
    input  logic [31:0] jalr_target,       // From EX stage (rs1 + imm_I)

    output logic [31:0] pc,
    output logic [31:0] pc_plus4,
    output logic [31:0] pc_next
);

    always_comb begin
        pc_plus4 = pc + 32'd4;

        if (jalr) begin
            // RV32I spec: clear LSB of JALR target address
            pc_next = {jalr_target[31:1], 1'b0};
        end else if (jump || branch_taken) begin
            pc_next = branch_jal_target;
        end else begin
            pc_next = pc_plus4;
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            pc <= RESET_PC;
        end else if (en) begin
            pc <= pc_next;
        end
    end

endmodule

