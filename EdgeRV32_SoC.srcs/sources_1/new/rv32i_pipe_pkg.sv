package rv32i_pipe_pkg;
  typedef enum logic [1:0] {
    WB_ALU = 2'b00,
    WB_MEM = 2'b01,
    WB_PC4 = 2'b10,
    WB_IMM = 2'b11
  } wb_sel_e;

  typedef struct packed {
    logic        valid;
    logic [31:0] pc;
    logic [31:0] pc4;
    logic [31:0] instr;
  } if_id_t;

  typedef struct packed {
    logic        valid;
    logic [31:0] pc;
    logic [31:0] pc4;
    logic [31:0] rs1_data;
    logic [31:0] rs2_data;
    logic [31:0] imm;
    logic [4:0]  rs1;
    logic [4:0]  rs2;
    logic [4:0]  rd;
    logic [2:0]  funct3;
    logic [3:0]  alu_op;        // match your existing ALU op width
    logic        alu_src_a_pc;  // 1 for AUIPC
    logic        alu_src_b_imm;
    logic        branch;
    logic        jal;
    logic        jalr;
    logic        mem_read;
    logic        mem_write;
    logic        reg_write;
    wb_sel_e     wb_sel;
    logic        illegal_instr;
  } id_ex_t;

  typedef struct packed {
    logic        valid;
    logic [31:0] pc;
    logic [31:0] ex_result;     // ALU out, PC+4 (JAL/JALR), or imm (LUI)
    logic [31:0] store_data;    // forwarded rs2
    logic [4:0]  rd;
    logic [2:0]  funct3;
    logic        mem_read;
    logic        mem_write;
    logic        reg_write;
    wb_sel_e     wb_sel;
    logic        illegal_instr;
  } ex_mem_t;

  typedef struct packed {
    logic        valid;
    logic [31:0] pc;
    logic [31:0] ex_result;
    logic [31:0] mem_rdata;     // unused if lsu_data_mem reads synchronously into WB
    logic [4:0]  rd;
    logic        reg_write;
    wb_sel_e     wb_sel;
  } mem_wb_t;
endpackage
