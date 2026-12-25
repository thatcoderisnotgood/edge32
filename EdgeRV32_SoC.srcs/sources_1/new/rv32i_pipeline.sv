import rv32i_pipe_pkg::*;

module rv32i_pipeline (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        muldiv_busy,
  input  logic        md_wb_valid,
  input  logic [4:0]  md_wb_rd,
  input  logic [31:0] md_wb_data,
  output logic [31:0] pc_out,
  output logic [31:0] instr_out,
  output logic        illegal_instr,
  output logic        misaligned
);
  // ------------------------------------------------------------------
  // Pipeline registers
  // ------------------------------------------------------------------
  if_id_t  if_id,  if_id_next;
  id_ex_t  id_ex,  id_ex_next;
  ex_mem_t ex_mem, ex_mem_next;
  mem_wb_t mem_wb, mem_wb_next;

  // Hazard control signals
  logic [1:0] fwd_a, fwd_b;
  logic       stall_if, stall_id, flush_id, flush_ex;

  // ------------------------------------------------------------------
  // IF stage
  // ------------------------------------------------------------------
  logic [31:0] pc, pc_plus4, pc_next, if_instr;
  logic        ex_branch_taken, ex_redirect;
  logic [31:0] ex_branch_jal_target, ex_jalr_target;

  pc_unit u_pc (
    .clk               (clk),
    .rst               (~rst_n),
    .en                (ex_redirect || !stall_if),
    .branch_taken      (ex_branch_taken),
    .jump              (id_ex.valid && id_ex.jal && !id_ex.jalr),
    .jalr              (id_ex.valid && id_ex.jalr),
    .branch_jal_target (ex_branch_jal_target),
    .jalr_target       (ex_jalr_target),
    .pc                (pc),
    .pc_plus4          (pc_plus4),
    .pc_next           (pc_next)
  );

  instr_mem u_imem (
    .addr  (pc),
    .instr (if_instr)
  );

  always_comb begin
    if_id_next       = '0;
    if_id_next.valid = rst_n;
    if_id_next.pc    = pc;
    if_id_next.pc4   = pc_plus4;
    if_id_next.instr = if_instr;
  end

  assign pc_out    = pc;
  assign instr_out = if_instr;

  // ------------------------------------------------------------------
  // ID stage
  // ------------------------------------------------------------------
  logic [6:0]  id_opcode;
  logic [2:0]  id_funct3;
  logic        id_funct7_b5;
  logic [4:0]  id_rs1, id_rs2, id_rd;
  logic        id_uses_rs1, id_uses_rs2;

  logic        id_reg_write, id_alu_src_a, id_alu_src_b;
  logic        id_mem_read, id_mem_write, id_branch, id_jump, id_jalr;
  logic [1:0]  id_result_src;
  logic [2:0]  id_imm_src;
  logic [3:0]  id_alu_ctrl;
  logic        id_illegal_instr;

  logic [31:0] rf_rs1_rdata, rf_rs2_rdata;
  logic [31:0] id_rs1_data, id_rs2_data;
  logic [31:0] id_imm;

  logic        pipe_wb_reg_write;
  logic [31:0] pipe_wb_wdata;
  logic        wb_reg_write;
  logic [4:0]  wb_rd_addr;
  logic [31:0] wb_wdata;

  assign id_opcode    = if_id.instr[6:0];
  assign id_rd        = if_id.instr[11:7];
  assign id_funct3    = if_id.instr[14:12];
  assign id_rs1       = if_id.instr[19:15];
  assign id_rs2       = if_id.instr[24:20];
  assign id_funct7_b5 = if_id.instr[30];

  assign id_uses_rs1 = if_id.valid &&
    !(id_opcode inside {7'b0110111, 7'b0010111, 7'b1101111, 7'b0001111, 7'b1110011});
  assign id_uses_rs2 = if_id.valid &&
    (id_opcode inside {7'b0110011, 7'b1100011, 7'b0100011});

  control_unit u_ctrl (
    .opcode        (id_opcode),
    .funct3        (id_funct3),
    .funct7_b5     (id_funct7_b5),
    .reg_write     (id_reg_write),
    .alu_src_a     (id_alu_src_a),
    .alu_src_b     (id_alu_src_b),
    .mem_read      (id_mem_read),
    .mem_write     (id_mem_write),
    .branch        (id_branch),
    .jump          (id_jump),
    .jalr          (id_jalr),
    .result_src    (id_result_src),
    .imm_src       (id_imm_src),
    .alu_ctrl      (id_alu_ctrl),
    .illegal_instr (id_illegal_instr)
  );

  // Option B WB mux: MULDIV completion takes the single regfile write port
  assign wb_reg_write = md_wb_valid ? (md_wb_rd != 5'd0) : pipe_wb_reg_write;
  assign wb_rd_addr   = md_wb_valid ? md_wb_rd : mem_wb.rd;
  assign wb_wdata     = md_wb_valid ? md_wb_data : pipe_wb_wdata;

  regfile u_rf (
    .clk      (clk),
    .rst_n    (rst_n),
    .we       (wb_reg_write),
    .rs1_addr (id_rs1),
    .rs2_addr (id_rs2),
    .rd_addr  (wb_rd_addr),
    .rd_data  (wb_wdata),
    .rs1_data (rf_rs1_rdata),
    .rs2_data (rf_rs2_rdata)
  );

  // WB-to-ID bypass (external to regfile so single-cycle stays loop-free)
  assign id_rs1_data = (id_rs1 == 5'd0) ? 32'd0 :
                       (wb_reg_write && (wb_rd_addr == id_rs1)) ? wb_wdata :
                       rf_rs1_rdata;
  assign id_rs2_data = (id_rs2 == 5'd0) ? 32'd0 :
                       (wb_reg_write && (wb_rd_addr == id_rs2)) ? wb_wdata :
                       rf_rs2_rdata;

  imm_gen u_imm (
    .inst (if_id.instr),
    .imm  (id_imm)
  );

  always_comb begin
    id_ex_next               = '0;
    id_ex_next.valid         = if_id.valid;
    id_ex_next.pc            = if_id.pc;
    id_ex_next.pc4           = if_id.pc4;
    id_ex_next.rs1_data      = id_rs1_data;
    id_ex_next.rs2_data      = id_rs2_data;
    id_ex_next.imm           = id_imm;
    id_ex_next.rs1           = id_rs1;
    id_ex_next.rs2           = id_rs2;
    id_ex_next.rd            = id_rd;
    id_ex_next.funct3        = id_funct3;
    id_ex_next.alu_op        = id_alu_ctrl;
    id_ex_next.alu_src_a_pc  = id_alu_src_a;
    id_ex_next.alu_src_b_imm = id_alu_src_b;
    id_ex_next.branch        = id_branch;
    id_ex_next.jal           = id_jump;
    id_ex_next.jalr          = id_jalr;
    id_ex_next.mem_read      = id_mem_read;
    id_ex_next.mem_write     = id_mem_write;
    id_ex_next.reg_write     = id_reg_write;
    id_ex_next.wb_sel        = wb_sel_e'(id_result_src);
    id_ex_next.illegal_instr = if_id.valid && id_illegal_instr;
  end

  // ------------------------------------------------------------------
  // Hazard unit
  // ------------------------------------------------------------------
  hazard_unit u_hazard (
    .if_id_rs1        (id_rs1),
    .if_id_rs2        (id_rs2),
    .if_id_uses_rs1   (id_uses_rs1),
    .if_id_uses_rs2   (id_uses_rs2),
    .id_ex_rs1        (id_ex.rs1),
    .id_ex_rs2        (id_ex.rs2),
    .id_ex_rd         (id_ex.rd),
    .id_ex_mem_read   (id_ex.valid && id_ex.mem_read),
    .ex_mem_rd        (ex_mem.rd),
    .ex_mem_reg_write (ex_mem.valid && ex_mem.reg_write),
    .mem_wb_rd        (mem_wb.rd),
    .mem_wb_reg_write (pipe_wb_reg_write),
    .ex_redirect      (ex_redirect),
    .muldiv_busy      (muldiv_busy),
    .fwd_a            (fwd_a),
    .fwd_b            (fwd_b),
    .stall_if         (stall_if),
    .stall_id         (stall_id),
    .flush_id         (flush_id),
    .flush_ex         (flush_ex)
  );

  // ------------------------------------------------------------------
  // EX stage
  // ------------------------------------------------------------------
  logic [31:0] rs1_fwd, rs2_fwd, alu_a, alu_b, alu_out, ex_result;
  logic        alu_zero;

  always_comb begin
    rs1_fwd = (fwd_a == 2'b10) ? ex_mem.ex_result :
              (fwd_a == 2'b01) ? wb_wdata         : id_ex.rs1_data;
    rs2_fwd = (fwd_b == 2'b10) ? ex_mem.ex_result :
              (fwd_b == 2'b01) ? wb_wdata         : id_ex.rs2_data;

    alu_a = id_ex.alu_src_a_pc  ? id_ex.pc  : rs1_fwd;
    alu_b = id_ex.alu_src_b_imm ? id_ex.imm : rs2_fwd;
  end

  alu u_alu (
    .a      (alu_a),
    .b      (alu_b),
    .op     (id_ex.alu_op),
    .result (alu_out),
    .zero   (alu_zero)
  );

  branch_unit u_br (
    .rs1_data     (rs1_fwd),
    .rs2_data     (rs2_fwd),
    .funct3       (id_ex.funct3),
    .branch       (id_ex.valid && id_ex.branch),
    .branch_taken (ex_branch_taken)
  );

  assign ex_branch_jal_target = id_ex.pc + id_ex.imm;
  assign ex_jalr_target       = (rs1_fwd + id_ex.imm) & ~32'd1;
  assign ex_redirect          = id_ex.valid && (ex_branch_taken || id_ex.jal || id_ex.jalr);

  always_comb begin
    case (id_ex.wb_sel)
      WB_PC4:  ex_result = id_ex.pc4;
      WB_IMM:  ex_result = id_ex.imm;
      default: ex_result = alu_out;
    endcase

    ex_mem_next               = '0;
    ex_mem_next.valid         = id_ex.valid;
    ex_mem_next.pc            = id_ex.pc;
    ex_mem_next.ex_result     = ex_result;
    ex_mem_next.store_data    = rs2_fwd;
    ex_mem_next.rd            = id_ex.rd;
    ex_mem_next.funct3        = id_ex.funct3;
    ex_mem_next.mem_read      = id_ex.mem_read;
    ex_mem_next.mem_write     = id_ex.mem_write;
    ex_mem_next.reg_write     = id_ex.reg_write;
    ex_mem_next.wb_sel        = id_ex.wb_sel;
    ex_mem_next.illegal_instr = id_ex.illegal_instr;
  end

  // ------------------------------------------------------------------
  // MEM stage (combinational rdata captured into MEM/WB on posedge clk)
  // ------------------------------------------------------------------
  logic [31:0] mem_rdata;

  lsu_data_mem u_dmem (
    .clk        (clk),
    .mem_read   (ex_mem.valid && ex_mem.mem_read),
    .mem_write  (ex_mem.valid && ex_mem.mem_write),
    .funct3     (ex_mem.funct3),
    .addr       (ex_mem.ex_result),
    .wdata      (ex_mem.store_data),
    .rdata      (mem_rdata),
    .misaligned (misaligned)
  );

  assign illegal_instr = ex_mem.valid && ex_mem.illegal_instr;

  always_comb begin
    mem_wb_next           = '0;
    mem_wb_next.valid     = ex_mem.valid;
    mem_wb_next.pc        = ex_mem.pc;
    mem_wb_next.ex_result = ex_mem.ex_result;
    mem_wb_next.mem_rdata = mem_rdata;
    mem_wb_next.rd        = ex_mem.rd;
    mem_wb_next.reg_write = ex_mem.reg_write;
    mem_wb_next.wb_sel    = ex_mem.wb_sel;
  end

  // ------------------------------------------------------------------
  // WB stage
  // ------------------------------------------------------------------
  assign pipe_wb_reg_write = mem_wb.valid && mem_wb.reg_write;
  assign pipe_wb_wdata     = (mem_wb.wb_sel == WB_MEM) ? mem_wb.mem_rdata : mem_wb.ex_result;

  // ------------------------------------------------------------------
  // Pipeline register updates
  // ------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      if_id  <= '0;
      id_ex  <= '0;
      ex_mem <= '0;
      mem_wb <= '0;
    end else begin
      if (flush_id)       if_id <= '0;
      else if (!stall_id) if_id <= if_id_next;

      if (flush_ex)       id_ex <= '0;
      else                id_ex <= id_ex_next;

      ex_mem <= ex_mem_next;
      mem_wb <= mem_wb_next;
    end
  end

endmodule





