`timescale 1ns / 1ps

module tb_rv32im_top;
  logic        clk = 1'b0;
  logic        rst_n;
  logic [31:0] pc_out;
  logic [31:0] instr_out;
  logic        illegal_instr;
  logic        misaligned;
  logic        muldiv_busy;

  int err_cnt = 0;
  int busy_cycles = 0;
  int wb_pulses = 0;
  int stall_violations = 0;
  logic [31:0] prev_pc;
  logic        prev_busy;

  always #5 clk = ~clk;

  rv32im_top dut (
    .clk           (clk),
    .rst_n         (rst_n),
    .pc_out        (pc_out),
    .instr_out     (instr_out),
    .illegal_instr (illegal_instr),
    .misaligned    (misaligned),
    .muldiv_busy   (muldiv_busy)
  );

  initial begin
    rst_n            = 1'b0;
    prev_busy        = 1'b0;
    prev_pc          = 32'd0;
    err_cnt          = 0;
    busy_cycles      = 0;
    wb_pulses        = 0;
    stall_violations = 0;

    repeat (4) @(posedge clk);
    @(negedge clk);
    rst_n = 1'b1;

    for (int cyc = 0; cyc < 300; cyc++) begin
      @(posedge clk);
      #1;

      if (illegal_instr || misaligned) begin
        err_cnt++;
        $display("ERR cyc=%0d pc=0x%08h instr=0x%08h illegal=%b misaligned=%b",
                 cyc, pc_out, instr_out, illegal_instr, misaligned);
      end

      if (dut.md_wb_valid)
        wb_pulses++;

      if (muldiv_busy)
        busy_cycles++;

      if (prev_busy && muldiv_busy && (pc_out !== prev_pc)) begin
        stall_violations++;
        err_cnt++;
        $display("ERR STALL cyc=%0d: pc_out moved 0x%08h -> 0x%08h while muldiv_busy=1",
                 cyc, prev_pc, pc_out);
      end

      prev_pc   = pc_out;
      prev_busy = muldiv_busy;
    end

    

    $display("----------------------------------------");
    $display("RV32IM_TOP FINAL: errors=%0d busy_cycles=%0d wb_pulses=%0d stall_violations=%0d final_pc=0x%08h",
             err_cnt, busy_cycles, wb_pulses, stall_violations, pc_out);
    if (err_cnt == 0)
      $display("RV32IM_TOP FINAL PASSED!");
    else
      $display("RV32IM_TOP FINAL FAILED!");
    $display("----------------------------------------");
    $finish;
  end
endmodule






