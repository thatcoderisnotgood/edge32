`timescale 1ns / 1ps

module tb_control_unit;

    logic [6:0] opcode;
    logic [2:0] funct3;
    logic       funct7_b5;

    logic       reg_write, alu_src_a, alu_src_b;
    logic       mem_read, mem_write;
    logic       branch, jump, jalr;
    logic [1:0] result_src;
    logic [2:0] imm_src;
    logic [3:0] alu_ctrl;
    logic       illegal_instr;

    int pass_cnt = 0;
    int fail_cnt = 0;

    localparam logic [2:0] IMM_I = 3'b000, IMM_S = 3'b001, IMM_B = 3'b010, IMM_J = 3'b011, IMM_U = 3'b100;
    localparam logic [3:0] ALU_ADD  = 4'b0000, ALU_SUB  = 4'b0001, ALU_AND  = 4'b0010, ALU_OR   = 4'b0011,
                           ALU_XOR  = 4'b0100, ALU_SLL  = 4'b0101, ALU_SRL  = 4'b0110, ALU_SRA  = 4'b0111,
                           ALU_SLT  = 4'b1000, ALU_SLTU = 4'b1001;

    control_unit dut (.*);

    task automatic check_case (
        input string      name,
        input logic [6:0] t_opc,
        input logic [2:0] t_f3,
        input logic       t_f7b5,
        input logic       e_rw, e_sa, e_sb, e_mr, e_mw, e_br, e_jmp, e_jalr,
        input logic [1:0] e_rsrc,
        input logic [2:0] e_isrc,
        input logic [3:0] e_actrl,
        input logic       e_ill
    );
        opcode    = t_opc;
        funct3    = t_f3;
        funct7_b5 = t_f7b5;
        #10;

        if ({reg_write, alu_src_a, alu_src_b, mem_read, mem_write, branch, jump, jalr, result_src, imm_src, alu_ctrl, illegal_instr} !==
            {e_rw,      e_sa,      e_sb,      e_mr,     e_mw,      e_br,   e_jmp, e_jalr, e_rsrc,   e_isrc,  e_actrl,  e_ill}) begin
            $display("[FAIL] %s | got rw=%b sa=%b sb=%b mr=%b mw=%b br=%b jmp=%b jalr=%b rsrc=%b isrc=%b actrl=%b ill=%b",
                     name, reg_write, alu_src_a, alu_src_b, mem_read, mem_write, branch, jump, jalr, result_src, imm_src, alu_ctrl, illegal_instr);
            fail_cnt++;
        end else begin
            $display("[PASS] %s", name);
            pass_cnt++;
        end
    endtask

    initial begin
        // R-type
        check_case("ADD",        7'b0110011, 3'b000, 1'b0, 1,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_ADD,  0);
        check_case("SUB",        7'b0110011, 3'b000, 1'b1, 1,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_SUB,  0);
        check_case("SLL",        7'b0110011, 3'b001, 1'b0, 1,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_SLL,  0);
        check_case("SLT",        7'b0110011, 3'b010, 1'b0, 1,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_SLT,  0);
        check_case("SLTU",       7'b0110011, 3'b011, 1'b0, 1,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_SLTU, 0);
        check_case("XOR",        7'b0110011, 3'b100, 1'b0, 1,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_XOR,  0);
        check_case("SRL",        7'b0110011, 3'b101, 1'b0, 1,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_SRL,  0);
        check_case("SRA",        7'b0110011, 3'b101, 1'b1, 1,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_SRA,  0);
        check_case("OR",         7'b0110011, 3'b110, 1'b0, 1,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_OR,   0);
        check_case("AND",        7'b0110011, 3'b111, 1'b0, 1,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_AND,  0);

        // I-type (including negative-imm ADDI & SRAI)
        check_case("ADDI(-imm)", 7'b0010011, 3'b000, 1'b1, 1,0,1, 0,0, 0,0,0, 2'b00, IMM_I, ALU_ADD,  0);
        check_case("SRAI",       7'b0010011, 3'b101, 1'b1, 1,0,1, 0,0, 0,0,0, 2'b00, IMM_I, ALU_SRA,  0);

        // Load / Store / Branch
        check_case("LW",         7'b0000011, 3'b010, 1'b0, 1,0,1, 1,0, 0,0,0, 2'b01, IMM_I, ALU_ADD,  0);
        check_case("SW",         7'b0100011, 3'b010, 1'b0, 0,0,1, 0,1, 0,0,0, 2'b00, IMM_S, ALU_ADD,  0);
        check_case("BEQ",        7'b1100011, 3'b000, 1'b0, 0,0,0, 0,0, 1,0,0, 2'b00, IMM_B, ALU_SUB,  0);
        check_case("BLT",        7'b1100011, 3'b100, 1'b0, 0,0,0, 0,0, 1,0,0, 2'b00, IMM_B, ALU_SLT,  0);
        check_case("BLTU",       7'b1100011, 3'b110, 1'b0, 0,0,0, 0,0, 1,0,0, 2'b00, IMM_B, ALU_SLTU, 0);

        // Jumps & Upper Immediates
        check_case("JAL",        7'b1101111, 3'b000, 1'b0, 1,1,1, 0,0, 0,1,0, 2'b10, IMM_J, ALU_ADD,  0);
        check_case("JALR",       7'b1100111, 3'b000, 1'b0, 1,0,1, 0,0, 0,1,1, 2'b10, IMM_I, ALU_ADD,  0);
        check_case("LUI",        7'b0110111, 3'b000, 1'b0, 1,0,1, 0,0, 0,0,0, 2'b11, IMM_U, ALU_ADD,  0);
        check_case("AUIPC",      7'b0010111, 3'b000, 1'b0, 1,1,1, 0,0, 0,0,0, 2'b00, IMM_U, ALU_ADD,  0);

        // Illegal Opcode
        check_case("ILLEGAL",    7'b1111111, 3'b000, 1'b0, 0,0,0, 0,0, 0,0,0, 2'b00, IMM_I, ALU_ADD,  1);

        $display("----------------------------------------");
        $display("CONTROL UNIT TB DONE: %0d PASSED, %0d FAILED", pass_cnt, fail_cnt);
        if (fail_cnt == 0) $display("ALL TESTS PASSED!");
        $display("----------------------------------------");
        $finish;
    end

endmodule
