`timescale 1ns/1ps

module tb_rv32i_pipe;
  logic        clk;
  logic        rst_n;
  logic [31:0] pc_out;
  logic [31:0] instr_out;
  logic        illegal_instr;
  logic        misaligned;

  int pass_cnt;
  int fail_cnt;
  int cycles;
  bit illegal_seen;
  bit misaligned_seen;

  rv32i_pipeline dut (
    .clk           (clk),
    .rst_n         (rst_n),
    .pc_out        (pc_out),
    .instr_out     (instr_out),
    .illegal_instr (illegal_instr),
    .misaligned    (misaligned)
  );

  // 100 MHz clock (10 ns period)
  initial clk = 1'b0;
  always #5 clk = ~clk;

  task automatic check_eq(
    input string       name,
    input logic [31:0] got,
    input logic [31:0] exp
  );
    if (got === exp) begin
      pass_cnt++;
    end else begin
      fail_cnt++;
      $display("FAIL: %s | got=0x%08h (%0d) exp=0x%08h (%0d)", name, got, got, exp, exp);
    end
  endtask

  initial begin
    pass_cnt        = 0;
    fail_cnt        = 0;
    cycles          = 0;
    illegal_seen    = 1'b0;
    misaligned_seen = 1'b0;
    rst_n           = 1'b0;

    // Pre-fill unused instruction memory with NOP so speculative fetches stay clean
    for (int i = 0; i < 64; i++) begin
      dut.u_imem.mem[i] = 32'h0000_0013;
    end

    // Test 1: Back-to-back RAW (EX/MEM -> EX)
    dut.u_imem.mem[0]  = 32'h0050_0093; // 0x00: addi x1,  x0, 5
    dut.u_imem.mem[1]  = 32'h0030_8113; // 0x04: addi x2,  x1, 3      -> x2  = 8

    // Test 2: Distance-2 RAW (MEM/WB -> EX)
    dut.u_imem.mem[2]  = 32'h0070_0193; // 0x08: addi x3,  x0, 7
    dut.u_imem.mem[3]  = 32'h0000_0013; // 0x0C: nop
    dut.u_imem.mem[4]  = 32'h0031_8233; // 0x10: add  x4,  x3, x3     -> x4  = 14

    // Test 3: Distance-3 RAW (WB-to-ID bypass)
    dut.u_imem.mem[5]  = 32'h00B0_0293; // 0x14: addi x5,  x0, 11
    dut.u_imem.mem[6]  = 32'h0000_0013; // 0x18: nop
    dut.u_imem.mem[7]  = 32'h0000_0013; // 0x1C: nop
    dut.u_imem.mem[8]  = 32'h0042_8313; // 0x20: addi x6,  x5, 4      -> x6  = 15

    // Test 4: x0 forwarding trap
    dut.u_imem.mem[9]  = 32'h0630_0013; // 0x24: addi x0,  x0, 99     -> x0  = 0
    dut.u_imem.mem[10] = 32'h0040_0393; // 0x28: addi x7,  x0, 4      -> x7  = 4

    // Test 5: Double-data hazard priority (EX/MEM beats MEM/WB)
    dut.u_imem.mem[11] = 32'h0010_0413; // 0x2C: addi x8,  x0, 1
    dut.u_imem.mem[12] = 32'h0020_0413; // 0x30: addi x8,  x0, 2
    dut.u_imem.mem[13] = 32'h0004_04B3; // 0x34: add  x9,  x8, x0     -> x9  = 2

    // Test 6: Load-use stalls + store forwarding (LW -> ALU, LW -> SW)
    dut.u_imem.mem[14] = 32'h0000_0513; // 0x38: addi x10, x0, 0      (base addr)
    dut.u_imem.mem[15] = 32'h0190_0593; // 0x3C: addi x11, x0, 25
    dut.u_imem.mem[16] = 32'h00B5_2023; // 0x40: sw   x11, 0(x10)
    dut.u_imem.mem[17] = 32'h0005_2603; // 0x44: lw   x12, 0(x10)     -> x12 = 25
    dut.u_imem.mem[18] = 32'h00C6_06B3; // 0x48: add  x13, x12, x12   -> x13 = 50
    dut.u_imem.mem[19] = 32'h00D5_2223; // 0x4C: sw   x13, 4(x10)
    dut.u_imem.mem[20] = 32'h0045_2703; // 0x50: lw   x14, 4(x10)     -> x14 = 50
    dut.u_imem.mem[21] = 32'h00E5_2423; // 0x54: sw   x14, 8(x10)
    dut.u_imem.mem[22] = 32'h0085_2783; // 0x58: lw   x15, 8(x10)     -> x15 = 50

    // Test 7: Taken BEQ (with forwarded operand) + flush poisons
    dut.u_imem.mem[23] = 32'h02A0_0813; // 0x5C: addi x16, x0, 42
    dut.u_imem.mem[24] = 32'h0050_0893; // 0x60: addi x17, x0, 5
    dut.u_imem.mem[25] = 32'h0018_8663; // 0x64: beq  x17, x1, +12    (-> 0x70)
    dut.u_imem.mem[26] = 32'h0630_0813; // 0x68: addi x16, x0, 99     (poison 1)
    dut.u_imem.mem[27] = 32'h0580_0813; // 0x6C: addi x16, x0, 88     (poison 2)

    // Test 8: JAL link forwarding + flush poisons
    dut.u_imem.mem[28] = 32'h00C0_096F; // 0x70: jal  x18, +12        (-> 0x7C, x18=0x74)
    dut.u_imem.mem[29] = 32'h04D0_0813; // 0x74: addi x16, x0, 77     (poison 3)
    dut.u_imem.mem[30] = 32'h0420_0813; // 0x78: addi x16, x0, 66     (poison 4)
    dut.u_imem.mem[31] = 32'h0049_0993; // 0x7C: addi x19, x18, 4     -> x19 = 0x78

    // Test 9: JALR forwarding + LSB clear + flush poisons
    dut.u_imem.mem[32] = 32'h0910_0A13; // 0x80: addi x20, x0, 0x91
    dut.u_imem.mem[33] = 32'h000A_0AE7; // 0x84: jalr x21, 0(x20)     (-> 0x90, x21=0x88)
    dut.u_imem.mem[34] = 32'h0370_0813; // 0x88: addi x16, x0, 55     (poison 5)
    dut.u_imem.mem[35] = 32'h02C0_0813; // 0x8C: addi x16, x0, 44     (poison 6)

    // Test 10: LUI forwarding (WB_IMM) + halt
    dut.u_imem.mem[36] = 32'h1234_5B37; // 0x90: lui  x22, 0x12345    -> x22 = 0x12345000
    dut.u_imem.mem[37] = 32'h006B_0B93; // 0x94: addi x23, x22, 6     -> x23 = 0x12345006
    dut.u_imem.mem[38] = 32'h0000_0063; // 0x98: beq  x0,  x0, 0      (halt)

    // Hold reset for 2 cycles, release on negedge
    repeat (2) @(posedge clk);
    @(negedge clk);
    rst_n = 1'b1;

    // Run until halt PC is fetched (or timeout)
    while (pc_out !== 32'h0000_0098 && cycles < 200) begin
      @(posedge clk);
      cycles++;
      if (illegal_instr) illegal_seen = 1'b1;
      if (misaligned)    misaligned_seen = 1'b1;
    end

    // Drain pipeline so instructions ahead of halt finish WB
    repeat (6) begin
      @(posedge clk);
      cycles++;
      if (illegal_instr) illegal_seen = 1'b1;
      if (misaligned)    misaligned_seen = 1'b1;
    end

    check_eq("x0  (zero)",        dut.u_rf.regs[0],  32'h0000_0000);
    check_eq("x1  (seed)",        dut.u_rf.regs[1],  32'd5);
    check_eq("x2  (EX/MEM fwd)",  dut.u_rf.regs[2],  32'd8);
    check_eq("x4  (MEM/WB fwd)",  dut.u_rf.regs[4],  32'd14);
    check_eq("x6  (WB->ID byp)",  dut.u_rf.regs[6],  32'd15);
    check_eq("x7  (x0 trap)",     dut.u_rf.regs[7],  32'd4);
    check_eq("x9  (dbl hazard)",  dut.u_rf.regs[9],  32'd2);
    check_eq("x12 (SW/LW)",       dut.u_rf.regs[12], 32'd25);
    check_eq("x13 (LW->ALU)",     dut.u_rf.regs[13], 32'd50);
    check_eq("x14 (ALU->SW/LW)",  dut.u_rf.regs[14], 32'd50);
    check_eq("x15 (LW->SW/LW)",   dut.u_rf.regs[15], 32'd50);
    check_eq("x16 (flush guard)", dut.u_rf.regs[16], 32'd42);
    check_eq("x18 (JAL link)",    dut.u_rf.regs[18], 32'h0000_0074);
    check_eq("x19 (JAL fwd)",     dut.u_rf.regs[19], 32'h0000_0078);
    check_eq("x21 (JALR link)",   dut.u_rf.regs[21], 32'h0000_0088);
    check_eq("x22 (LUI)",         dut.u_rf.regs[22], 32'h1234_5000);
    check_eq("x23 (LUI fwd)",     dut.u_rf.regs[23], 32'h1234_5006);
    check_eq("illegal_seen",      {31'd0, illegal_seen},    32'd0);
    check_eq("misaligned_seen",   {31'd0, misaligned_seen}, 32'd0);

    $display("--------------------------------------------------");
    $display("Cycles executed: %0d | PASS: %0d | FAIL: %0d", cycles, pass_cnt, fail_cnt);
    if (fail_cnt == 0 && cycles < 200)
      $display("ALL PIPELINE TESTS PASSED!");
    else
      $display("PIPELINE TESTS FAILED!");
    $display("--------------------------------------------------");
    $finish;
  end
endmodule

