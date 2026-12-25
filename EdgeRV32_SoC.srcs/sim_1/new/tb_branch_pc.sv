`timescale 1ns / 1ps

module tb_branch_pc;

    logic        clk = 1'b0;
    logic        rst;
    logic        en;
    logic [31:0] rs1_data, rs2_data;
    logic [2:0]  funct3;
    logic        branch;
    logic        branch_taken;
    logic        jump, jalr;
    logic [31:0] branch_jal_target, jalr_target;
    logic [31:0] pc, pc_plus4, pc_next;

    int pass_cnt = 0;
    int fail_cnt = 0;

    always #5 clk = ~clk;

    branch_unit u_branch (
        .rs1_data     (rs1_data),
        .rs2_data     (rs2_data),
        .funct3       (funct3),
        .branch       (branch),
        .branch_taken (branch_taken)
    );

    pc_unit #(.RESET_PC(32'h0000_0000)) u_pc (
        .clk               (clk),
        .rst               (rst),
        .en                (en),
        .branch_taken      (branch_taken),
        .jump              (jump),
        .jalr              (jalr),
        .branch_jal_target (branch_jal_target),
        .jalr_target       (jalr_target),
        .pc                (pc),
        .pc_plus4          (pc_plus4),
        .pc_next           (pc_next)
    );

    task automatic check_branch (
        input string       name,
        input logic [2:0]  t_f3,
        input logic        t_br,
        input logic [31:0] t_rs1,
        input logic [31:0] t_rs2,
        input logic        exp_taken
    );
        funct3   = t_f3;
        branch   = t_br;
        rs1_data = t_rs1;
        rs2_data = t_rs2;
        #5;
        if (branch_taken !== exp_taken) begin
            $display("[FAIL] %s | exp=%b got=%b", name, exp_taken, branch_taken);
            fail_cnt++;
        end else begin
            $display("[PASS] %s", name);
            pass_cnt++;
        end
    endtask

    task automatic check_pc (
        input string       name,
        input logic [31:0] exp_pc
    );
        if (pc !== exp_pc) begin
            $display("[FAIL] %s | exp_pc=0x%08h got_pc=0x%08h", name, exp_pc, pc);
            fail_cnt++;
        end else begin
            $display("[PASS] %s (pc=0x%08h)", name, pc);
            pass_cnt++;
        end
    endtask

    initial begin
        // Defaults (hold PC in reset while checking branch_unit)
        rst               = 1'b1;
        en                = 1'b0;
        rs1_data          = 32'd0;
        rs2_data          = 32'd0;
        funct3            = 3'b000;
        branch            = 1'b0;
        jump              = 1'b0;
        jalr              = 1'b0;
        branch_jal_target = 32'd0;
        jalr_target       = 32'd0;

        // -------------------------
        // Part A: Branch Unit Tests
        // -------------------------
        check_branch("BEQ_eq",        3'b000, 1'b1, 32'h1234_5678, 32'h1234_5678, 1'b1);
        check_branch("BEQ_ne",        3'b000, 1'b1, 32'h1234_5678, 32'h1234_5679, 1'b0);
        check_branch("BEQ_gated",     3'b000, 1'b0, 32'h1234_5678, 32'h1234_5678, 1'b0);

        check_branch("BNE_ne",        3'b001, 1'b1, 32'd10,        32'd20,        1'b1);
        check_branch("BNE_eq",        3'b001, 1'b1, 32'd10,        32'd10,        1'b0);

        // Signed vs Unsigned trap: -5 (0xFFFF_FFFB) vs +3 (0x0000_0003)
        check_branch("BLT_neg_lt_pos",  3'b100, 1'b1, 32'hFFFF_FFFB, 32'h0000_0003, 1'b1);
        check_branch("BLT_pos_lt_neg",  3'b100, 1'b1, 32'h0000_0003, 32'hFFFF_FFFB, 1'b0);
        check_branch("BLT_eq",          3'b100, 1'b1, 32'hFFFF_FFFB, 32'hFFFF_FFFB, 1'b0);

        check_branch("BGE_pos_ge_neg",  3'b101, 1'b1, 32'h0000_0003, 32'hFFFF_FFFB, 1'b1);
        check_branch("BGE_eq",          3'b101, 1'b1, 32'hFFFF_FFFB, 32'hFFFF_FFFB, 1'b1);
        check_branch("BGE_neg_ge_pos",  3'b101, 1'b1, 32'hFFFF_FFFB, 32'h0000_0003, 1'b0);

        check_branch("BLTU_small_big",  3'b110, 1'b1, 32'h0000_0003, 32'hFFFF_FFFB, 1'b1);
        check_branch("BLTU_big_small",  3'b110, 1'b1, 32'hFFFF_FFFB, 32'h0000_0003, 1'b0);

        check_branch("BGEU_big_small",  3'b111, 1'b1, 32'hFFFF_FFFB, 32'h0000_0003, 1'b1);
        check_branch("BGEU_eq",         3'b111, 1'b1, 32'h0000_0003, 32'h0000_0003, 1'b1);
        check_branch("BGEU_small_big",  3'b111, 1'b1, 32'h0000_0003, 32'hFFFF_FFFB, 1'b0);

        check_branch("INVALID_f3",      3'b010, 1'b1, 32'd0,         32'd0,         1'b0);

        // -------------------------
        // Part B: PC Unit Tests (wired to branch_unit)
        // -------------------------
        @(negedge clk);
        check_pc("PC_reset", 32'h0000_0000);

        // Sequential +4
        rst    = 1'b0;
        en     = 1'b1;
        branch = 1'b0;
        jump   = 1'b0;
        jalr   = 1'b0;
        @(posedge clk); #1;
        check_pc("PC_seq_1", 32'h0000_0004);

        @(posedge clk); #1;
        check_pc("PC_seq_2", 32'h0000_0008);

        // Stall check (en = 0 holds PC even if branch_taken = 1)
        @(negedge clk);
        en                = 1'b0;
        branch            = 1'b1;
        funct3            = 3'b000;
        rs1_data          = 32'd5;
        rs2_data          = 32'd5;
        branch_jal_target = 32'h0000_0100;
        @(posedge clk); #1;
        @(posedge clk); #1;
        check_pc("PC_stall_hold", 32'h0000_0008);

        // Branch taken (driven by real branch_unit output)
        @(negedge clk);
        en = 1'b1;
        @(posedge clk); #1;
        check_pc("PC_branch_taken", 32'h0000_0100);

        // Branch not taken
        @(negedge clk);
        rs2_data = 32'd9;
        @(posedge clk); #1;
        check_pc("PC_branch_not_taken", 32'h0000_0104);

        // JAL
        @(negedge clk);
        branch            = 1'b0;
        jump              = 1'b1;
        jalr              = 1'b0;
        branch_jal_target = 32'h0000_0240;
        @(posedge clk); #1;
        check_pc("PC_jal", 32'h0000_0240);

        // JALR with odd target (must clear bit 0 -> 0x304)
        @(negedge clk);
        jump        = 1'b1;
        jalr        = 1'b1;
        jalr_target = 32'h0000_0305;
        @(posedge clk); #1;
        check_pc("PC_jalr_lsb_clear", 32'h0000_0304);

        // Back to sequential
        @(negedge clk);
        jump = 1'b0;
        jalr = 1'b0;
        @(posedge clk); #1;
        check_pc("PC_post_jalr_seq", 32'h0000_0308);

        // Mid-run synchronous reset
        @(negedge clk);
        rst = 1'b1;
        @(posedge clk); #1;
        check_pc("PC_mid_run_reset", 32'h0000_0000);

        $display("----------------------------------------");
        $display("BRANCH + PC TB DONE: %0d PASSED, %0d FAILED", pass_cnt, fail_cnt);
        if (fail_cnt == 0) $display("ALL TESTS PASSED!");
        $display("----------------------------------------");
        $finish;
    end

endmodule

