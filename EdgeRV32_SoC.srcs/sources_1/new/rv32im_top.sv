`timescale 1ns / 1ps

module rv32im_top (
  input  logic        clk,
  input  logic        rst_n,
  output logic [31:0] pc_out,
  output logic [31:0] instr_out,
  output logic        illegal_instr,
  output logic        misaligned,
  output logic        muldiv_busy
);
  import rv32i_pipe_pkg::*;
  import rv32im_pkg::*;

  // Base RV32I pipeline outputs (used for debug / commit visibility)
  logic [31:0] pipe_pc_out;
  logic [31:0] pipe_instr_out;
  logic        pipe_illegal_instr;
  logic        pipe_misaligned;

  // Decode RV32M instructions in ID stage: OP (7'b0110011) + funct7 (7'b0000001)
  wire [31:0] id_instr_w   = pipe_instr_out;
  wire        is_m_instr_w = (id_instr_w[6:0] == 7'b0110011) && (id_instr_w[31:25] == 7'b0000001);
  wire [2:0]  m_funct3_w   = id_instr_w[14:12];
  wire [4:0]  m_rs1_w      = id_instr_w[19:15];
  wire [4:0]  m_rs2_w      = id_instr_w[24:20];
  wire [4:0]  m_rd_w       = id_instr_w[11:7];

  // MULDIV control & handshake state
  logic        md_start;
  muldiv_op_e  md_op;
  logic [31:0] md_a, md_b;
  logic [31:0] md_result;
  logic        md_busy, md_done;

  logic        md_pending;
  logic [4:0]  md_rd_q;
  logic [31:0] md_res_q;
  logic        md_wb_valid;

  assign muldiv_busy = md_busy || md_pending;

  // Instantiate verified RV32I pipeline with MULDIV stall & WB commit mux
  rv32i_pipeline u_pipe (
    .clk           (clk),
    .rst_n         (rst_n),
    .muldiv_busy   (muldiv_busy),
    .md_wb_valid   (md_wb_valid),
    .md_wb_rd      (md_rd_q),
    .md_wb_data    (md_res_q),
    .pc_out        (pipe_pc_out),
    .instr_out     (pipe_instr_out),
    .illegal_instr (pipe_illegal_instr),
    .misaligned    (pipe_misaligned)
  );

  // Instantiate verified MULDIV unit
  muldiv_unit u_muldiv (
    .clk    (clk),
    .rst_n  (rst_n),
    .start  (md_start),
    .op     (md_op),
    .a      (md_a),
    .b      (md_b),
    .result (md_result),
    .busy   (md_busy),
    .done   (md_done)
  );

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      md_start    <= 1'b0;
      md_op       <= MULDIV_MUL;
      md_a        <= 32'd0;
      md_b        <= 32'd0;
      md_pending  <= 1'b0;
      md_rd_q     <= 5'd0;
      md_res_q    <= 32'd0;
      md_wb_valid <= 1'b0;
    end else begin
      md_start    <= 1'b0;
      md_wb_valid <= 1'b0;

      if (!md_pending && !md_busy && is_m_instr_w) begin
        md_op      <= muldiv_op_e'(m_funct3_w);
        md_a       <= (m_rs1_w == 5'd0) ? 32'd0 : u_pipe.u_rf.regs[m_rs1_w];
        md_b       <= (m_rs2_w == 5'd0) ? 32'd0 : u_pipe.u_rf.regs[m_rs2_w];
        md_rd_q    <= m_rd_w;
        md_start   <= 1'b1;
        md_pending <= 1'b1;
      end

      if (md_done) begin
        md_res_q    <= md_result;
        md_pending  <= 1'b0;
        md_wb_valid <= 1'b1;
      end
    end
  end

  assign pc_out        = pipe_pc_out;
  assign instr_out     = pipe_instr_out;
  assign illegal_instr = pipe_illegal_instr;
  assign misaligned    = pipe_misaligned;
endmodule



