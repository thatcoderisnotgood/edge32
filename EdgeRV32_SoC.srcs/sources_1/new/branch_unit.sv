`timescale 1ns / 1ps

module branch_unit (
    input  logic [31:0] rs1_data,
    input  logic [31:0] rs2_data,
    input  logic [2:0]  funct3,
    input  logic        branch,

    output logic        branch_taken
);

    logic cond;

    always_comb begin
        unique case (funct3)
            3'b000:  cond = (rs1_data == rs2_data);                   // BEQ
            3'b001:  cond = (rs1_data != rs2_data);                   // BNE
            3'b100:  cond = ($signed(rs1_data) <  $signed(rs2_data)); // BLT
            3'b101:  cond = ($signed(rs1_data) >= $signed(rs2_data)); // BGE
            3'b110:  cond = (rs1_data <  rs2_data);                   // BLTU
            3'b111:  cond = (rs1_data >= rs2_data);                   // BGEU
            default: cond = 1'b0;
        endcase
    end

    assign branch_taken = branch & cond;

endmodule

