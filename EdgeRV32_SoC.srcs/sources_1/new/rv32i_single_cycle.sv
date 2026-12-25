`timescale 1ns / 1ps

module rv32i_single_cycle (
    input  logic        clk,
    input  logic        rst_n,          // Active-low system reset
    output logic [31:0] pc_out,
    output logic [31:0] instr_out,
    output logic        illegal_instr,
    output logic        misaligned
);

    // PC & instruction signals
    logic [31:0] pc, pc_plus4, pc_next, instr;
    logic [31:0] branch_jal_target, jalr_target;

    // Decode / Control signals
    logic [6:0]  opcode;
    logic [2:0]  funct3;
    logic        funct7_b5;
    logic [4:0]  rs1_addr, rs2_addr, rd_addr;
    logic        reg_write, alu_src_a, alu_src_b;
    logic        mem_read, mem_write;
    logic        branch, jump, jalr;
    logic [1:0]  result_src;
    logic [2:0]  imm_src;
    logic [3:0]  alu_ctrl;              // Widen/match to your alu/control_unit

    // Datapath signals
    logic [31:0] rs1_data, rs2_data, rd_data;
    logic [31:0] imm;
    logic [31:0] alu_a, alu_b, alu_result;
    logic        alu_zero;
    logic        branch_taken;
    logic [31:0] dmem_rdata;

    // Field slicing
    assign opcode    = instr[6:0];
    assign rd_addr   = instr[11:7];
    assign funct3    = instr[14:12];
    assign rs1_addr  = instr[19:15];
    assign rs2_addr  = instr[24:20];
    assign funct7_b5 = instr[30];

    // Branch / JAL / JALR targets
    assign branch_jal_target = pc + imm;
    assign jalr_target       = {alu_result[31:1], 1'b0};

    // ALU operand muxes
    assign alu_a = alu_src_a ? pc  : rs1_data;
    assign alu_b = alu_src_b ? imm : rs2_data;

    // Writeback mux (00: ALU, 01: Mem, 10: PC+4, 11: Imm/LUI)
    always_comb begin
        unique case (result_src)
            2'b00:   rd_data = alu_result;
            2'b01:   rd_data = dmem_rdata;
            2'b10:   rd_data = pc_plus4;
            2'b11:   rd_data = imm;
            default: rd_data = 32'd0;
        endcase
    end

    // Top-level observability
    assign pc_out    = pc;
    assign instr_out = instr;

    // -------------------------------------------------------------------------
    // Submodule instantiations
    // -------------------------------------------------------------------------
    pc_unit u_pc (
        .clk               (clk),
        .rst               (~rst_n),     // pc_unit is synchronous active-high
        .en                (1'b1),
        .branch_taken      (branch_taken),
        .jump              (jump),
        .jalr              (jalr),
        .branch_jal_target (branch_jal_target),
        .jalr_target       (jalr_target),
        .pc                (pc),
        .pc_plus4          (pc_plus4),
        .pc_next           (pc_next)
    );

    instr_mem u_imem (
        .addr  (pc),
        .instr (instr)
    );

    control_unit u_ctrl (
        .opcode        (opcode),
        .funct3        (funct3),
        .funct7_b5     (funct7_b5),
        .reg_write     (reg_write),
        .alu_src_a     (alu_src_a),
        .alu_src_b     (alu_src_b),
        .mem_read      (mem_read),
        .mem_write     (mem_write),
        .branch        (branch),
        .jump          (jump),
        .jalr          (jalr),
        .result_src    (result_src),
        .imm_src       (imm_src),
        .alu_ctrl      (alu_ctrl),
        .illegal_instr (illegal_instr)
    );

    regfile u_regfile (
        .clk      (clk),
        .rst_n    (rst_n),               // regfile is async active-low
        .we       (reg_write),
        .rs1_addr (rs1_addr),
        .rs2_addr (rs2_addr),
        .rd_addr  (rd_addr),
        .rd_data  (rd_data),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    imm_gen u_imm (
        .inst (instr),
        .imm  (imm)
    );

    alu u_alu (
        .a      (alu_a),
        .b      (alu_b),
        .op     (alu_ctrl),
        .result (alu_result),
        .zero   (alu_zero)
    );

    branch_unit u_branch (
        .rs1_data     (rs1_data),
        .rs2_data     (rs2_data),
        .funct3       (funct3),
        .branch       (branch),
        .branch_taken (branch_taken)
    );

    lsu_data_mem u_dmem (
        .clk        (clk),
        .mem_read   (mem_read),
        .mem_write  (mem_write),
        .funct3     (funct3),
        .addr       (alu_result),
        .wdata      (rs2_data),
        .rdata      (dmem_rdata),
        .misaligned (misaligned)
    );

endmodule

