`timescale 1ns / 1ps

module tb_rv32i_sc;

    logic        clk;
    logic        rst_n;
    logic [31:0] pc_out;
    logic [31:0] instr_out;
    logic        illegal_instr;
    logic        misaligned;

    int pass_cnt = 0;
    int fail_cnt = 0;
    int cycles   = 0;

    rv32i_single_cycle dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .pc_out        (pc_out),
        .instr_out     (instr_out),
        .illegal_instr (illegal_instr),
        .misaligned    (misaligned)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic check_eq(string name, logic [31:0] got, logic [31:0] exp);
        if (got === exp) begin
            pass_cnt++;
        end else begin
            $display("FAIL [%s]: got 0x%08h, expected 0x%08h", name, got, exp);
            fail_cnt++;
        end
    endtask

    initial begin
        // Preload program into instruction memory (word-indexed)
        dut.u_imem.mem[0]  = 32'h10000537; // 0x00: lui   x10, 0x10000      -> x10 = 0x1000_0000
        dut.u_imem.mem[1]  = 32'h00001597; // 0x04: auipc x11, 0x00001      -> x11 = 0x0000_1004
        dut.u_imem.mem[2]  = 32'h00100093; // 0x08: addi  x1, x0, 1         -> i = 1
        dut.u_imem.mem[3]  = 32'h00000113; // 0x0C: addi  x2, x0, 0         -> sum = 0
        dut.u_imem.mem[4]  = 32'h00600193; // 0x10: addi  x3, x0, 6         -> limit = 6
        dut.u_imem.mem[5]  = 32'h00110133; // 0x14: add   x2, x2, x1        -> loop: sum += i
        dut.u_imem.mem[6]  = 32'h00108093; // 0x18: addi  x1, x1, 1         -> i++
        dut.u_imem.mem[7]  = 32'hFE309CE3; // 0x1C: bne   x1, x3, -8        -> goto 0x14
        dut.u_imem.mem[8]  = 32'h00252023; // 0x20: sw    x2, 0(x10)        -> dmem[0x1000_0000] = 15
        dut.u_imem.mem[9]  = 32'h00052203; // 0x24: lw    x4, 0(x10)        -> x4 = 15
        dut.u_imem.mem[10] = 32'hFFB00293; // 0x28: addi  x5, x0, -5        -> x5 = 0xFFFF_FFFB
        dut.u_imem.mem[11] = 32'h00550223; // 0x2C: sb    x5, 4(x10)        -> dmem[0x1000_0004] = 0xFB
        dut.u_imem.mem[12] = 32'h00450303; // 0x30: lb    x6, 4(x10)        -> x6 = 0xFFFF_FFFB
        dut.u_imem.mem[13] = 32'h00454383; // 0x34: lbu   x7, 4(x10)        -> x7 = 0x0000_00FB
        dut.u_imem.mem[14] = 32'h40520433; // 0x38: sub   x8, x4, x5        -> x8 = 20
        dut.u_imem.mem[15] = 32'h00C000EF; // 0x3C: jal   x1, +12           -> call 0x48, x1 = 0x40
        dut.u_imem.mem[16] = 32'h00952423; // 0x40: sw    x9, 8(x10)        -> dmem[0x1000_0008] = 120
        dut.u_imem.mem[17] = 32'h00000063; // 0x44: beq   x0, x0, 0         -> halt loop
        dut.u_imem.mem[18] = 32'h06440493; // 0x48: addi  x9, x8, 100       -> sub: x9 = 120
        dut.u_imem.mem[19] = 32'h00008067; // 0x4C: jalr  x0, 0(x1)         -> ret to 0x40 (x0 stays 0)

        // Hold reset
        rst_n = 1'b0;
        repeat (2) @(posedge clk);
        rst_n = 1'b1;

        // Wait until halt PC (0x44) is reached (expect ~32 cycles)
        while (pc_out !== 32'h0000_0044 && cycles < 60) begin
            @(posedge clk);
            #1;
            if (illegal_instr) begin
                $display("FAIL: illegal_instr at PC=0x%08h instr=0x%08h", pc_out, instr_out);
                fail_cnt++;
            end
            if (misaligned) begin
                $display("FAIL: misaligned access at PC=0x%08h", pc_out);
                fail_cnt++;
            end
            cycles++;
        end
        // Let the halt cycle settle
        @(posedge clk); #1;

        check_eq("halt_pc", pc_out,               32'h0000_0044);
        check_eq("x0",      dut.u_regfile.regs[0],  32'h0000_0000);
        check_eq("x1_ret",  dut.u_regfile.regs[1],  32'h0000_0040);
        check_eq("x2_sum",  dut.u_regfile.regs[2],  32'd15);
        check_eq("x3_lim",  dut.u_regfile.regs[3],  32'd6);
        check_eq("x4_lw",   dut.u_regfile.regs[4],  32'd15);
        check_eq("x5_neg",  dut.u_regfile.regs[5],  32'hFFFF_FFFB);
        check_eq("x6_lb",   dut.u_regfile.regs[6],  32'hFFFF_FFFB);
        check_eq("x7_lbu",  dut.u_regfile.regs[7],  32'h0000_00FB);
        check_eq("x8_sub",  dut.u_regfile.regs[8],  32'd20);
        check_eq("x9_subr", dut.u_regfile.regs[9],  32'd120);
        check_eq("x10_lui", dut.u_regfile.regs[10], 32'h1000_0000);
        check_eq("x11_aui", dut.u_regfile.regs[11], 32'h0000_1004);

        // Optional: also verify DMEM words directly once you check array name in lsu_data_mem.sv
        // check_eq("dmem_0", dut.u_dmem.mem[0], 32'd15);
        // check_eq("dmem_2", dut.u_dmem.mem[2], 32'd120);

        $display("-----------------------------------------");
        $display("Cycles executed: %0d | PASS: %0d | FAIL: %0d", cycles, pass_cnt, fail_cnt);
        if (fail_cnt == 0)
            $display("ALL TESTS PASSED!");
        else
            $display("TESTS FAILED!");
        $display("-----------------------------------------");
        $finish;
    end

endmodule

