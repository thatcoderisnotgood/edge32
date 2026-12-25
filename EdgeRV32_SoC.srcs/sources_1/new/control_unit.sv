`timescale 1ns / 1ps

module control_unit (
    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic       funct7_b5,      // instr[30]

    output logic       reg_write,
    output logic       alu_src_a,      // 0: rs1, 1: PC
    output logic       alu_src_b,      // 0: rs2, 1: imm
    output logic       mem_read,
    output logic       mem_write,
    output logic       branch,
    output logic       jump,
    output logic       jalr,
    output logic [1:0] result_src,     // 00: ALU, 01: Mem, 10: PC+4, 11: Imm (LUI)
    output logic [2:0] imm_src,        // Match this encoding to your imm_gen
    output logic [3:0] alu_ctrl,       // Match this encoding to your ALU
    output logic       illegal_instr
);

    // RV32I Opcodes
    localparam logic [6:0] OPC_RTYPE  = 7'b0110011;
    localparam logic [6:0] OPC_ITYPE  = 7'b0010011;
    localparam logic [6:0] OPC_LOAD   = 7'b0000011;
    localparam logic [6:0] OPC_STORE  = 7'b0100011;
    localparam logic [6:0] OPC_BRANCH = 7'b1100011;
    localparam logic [6:0] OPC_JAL    = 7'b1101111;
    localparam logic [6:0] OPC_JALR   = 7'b1100111;
    localparam logic [6:0] OPC_LUI    = 7'b0110111;
    localparam logic [6:0] OPC_AUIPC  = 7'b0010111;

    // Immediate Format Encoding (match to your imm_gen)
    localparam logic [2:0] IMM_I = 3'b000;
    localparam logic [2:0] IMM_S = 3'b001;
    localparam logic [2:0] IMM_B = 3'b010;
    localparam logic [2:0] IMM_J = 3'b011;
    localparam logic [2:0] IMM_U = 3'b100;

    // ALU Operation Encoding (match to your ALU)
    localparam logic [3:0] ALU_ADD  = 4'b0000;
    localparam logic [3:0] ALU_SUB  = 4'b0001;
    localparam logic [3:0] ALU_AND  = 4'b0010;
    localparam logic [3:0] ALU_OR   = 4'b0011;
    localparam logic [3:0] ALU_XOR  = 4'b0100;
    localparam logic [3:0] ALU_SLL  = 4'b0101;
    localparam logic [3:0] ALU_SRL  = 4'b0110;
    localparam logic [3:0] ALU_SRA  = 4'b0111;
    localparam logic [3:0] ALU_SLT  = 4'b1000;
    localparam logic [3:0] ALU_SLTU = 4'b1001;

    logic [1:0] alu_op;

    // -------------------------
    // Main Decoder
    // -------------------------
    always_comb begin
        // Safe defaults (prevents latches)
        reg_write     = 1'b0;
        alu_src_a     = 1'b0;
        alu_src_b     = 1'b0;
        mem_read      = 1'b0;
        mem_write     = 1'b0;
        branch        = 1'b0;
        jump          = 1'b0;
        jalr          = 1'b0;
        result_src    = 2'b00;
        imm_src       = IMM_I;
        alu_op        = 2'b00;
        illegal_instr = 1'b0;

        unique case (opcode)
            OPC_RTYPE: begin
                reg_write  = 1'b1;
                alu_op     = 2'b10;
            end

            OPC_ITYPE: begin
                reg_write  = 1'b1;
                alu_src_b  = 1'b1;
                imm_src    = IMM_I;
                alu_op     = 2'b10;
            end

            OPC_LOAD: begin
                reg_write  = 1'b1;
                alu_src_b  = 1'b1;
                mem_read   = 1'b1;
                result_src = 2'b01;
                imm_src    = IMM_I;
                alu_op     = 2'b00;
            end

            OPC_STORE: begin
                alu_src_b  = 1'b1;
                mem_write  = 1'b1;
                imm_src    = IMM_S;
                alu_op     = 2'b00;
            end

            OPC_BRANCH: begin
                branch     = 1'b1;
                imm_src    = IMM_B;
                alu_op     = 2'b01;
            end

            OPC_JAL: begin
                reg_write  = 1'b1;
                alu_src_a  = 1'b1;
                alu_src_b  = 1'b1;
                jump       = 1'b1;
                result_src = 2'b10;
                imm_src    = IMM_J;
                alu_op     = 2'b00;
            end

            OPC_JALR: begin
                reg_write  = 1'b1;
                alu_src_b  = 1'b1;
                jump       = 1'b1;
                jalr       = 1'b1;
                result_src = 2'b10;
                imm_src    = IMM_I;
                alu_op     = 2'b00;
            end

            OPC_LUI: begin
                reg_write  = 1'b1;
                alu_src_b  = 1'b1;
                result_src = 2'b11;
                imm_src    = IMM_U;
                alu_op     = 2'b00;
            end

            OPC_AUIPC: begin
                reg_write  = 1'b1;
                alu_src_a  = 1'b1;
                alu_src_b  = 1'b1;
                result_src = 2'b00;
                imm_src    = IMM_U;
                alu_op     = 2'b00;
            end

            default: begin
                illegal_instr = 1'b1;
            end
        endcase
    end

    // -------------------------
    // ALU Decoder
    // -------------------------
    always_comb begin
        unique case (alu_op)
            2'b00: alu_ctrl = ALU_ADD;

            2'b01: begin
                case (funct3)
                    3'b000, 3'b001: alu_ctrl = ALU_SUB;  // BEQ, BNE
                    3'b100, 3'b101: alu_ctrl = ALU_SLT;  // BLT, BGE
                    3'b110, 3'b111: alu_ctrl = ALU_SLTU; // BLTU, BGEU
                    default:        alu_ctrl = ALU_SUB;
                endcase
            end

            2'b10: begin
                case (funct3)
                    // opcode[5] distinguishes R-type SUB from I-type ADDI w/ negative imm
                    3'b000: alu_ctrl = (opcode[5] & funct7_b5) ? ALU_SUB : ALU_ADD;
                    3'b001: alu_ctrl = ALU_SLL;
                    3'b010: alu_ctrl = ALU_SLT;
                    3'b011: alu_ctrl = ALU_SLTU;
                    3'b100: alu_ctrl = ALU_XOR;
                    3'b101: alu_ctrl = funct7_b5 ? ALU_SRA : ALU_SRL; // SRL/SRA & SRLI/SRAI
                    3'b110: alu_ctrl = ALU_OR;
                    3'b111: alu_ctrl = ALU_AND;
                    default: alu_ctrl = ALU_ADD;
                endcase
            end

            default: alu_ctrl = ALU_ADD;
        endcase
    end

endmodule

