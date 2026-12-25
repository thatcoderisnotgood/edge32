`timescale 1ns / 1ps

module tb_mem;

    logic        clk = 1'b0;
    logic [31:0] imem_addr;
    logic [31:0] imem_instr;

    logic        mem_read, mem_write;
    logic [2:0]  funct3;
    logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    logic        misaligned;

    int pass_cnt = 0;
    int fail_cnt = 0;

    always #5 clk = ~clk;

    instr_mem #(.WORDS(4096)) u_imem (
        .addr  (imem_addr),
        .instr (imem_instr)
    );

    lsu_data_mem #(.WORDS(4096)) u_dmem (
        .clk        (clk),
        .mem_read   (mem_read),
        .mem_write  (mem_write),
        .funct3     (funct3),
        .addr       (dmem_addr),
        .wdata      (dmem_wdata),
        .rdata      (dmem_rdata),
        .misaligned (misaligned)
    );

    task automatic check_imem (
        input string       name,
        input logic [31:0] addr,
        input logic [31:0] exp_instr
    );
        imem_addr = addr;
        #5;
        if (imem_instr !== exp_instr) begin
            $display("[FAIL] %s | addr=0x%08h exp=0x%08h got=0x%08h", name, addr, exp_instr, imem_instr);
            fail_cnt++;
        end else begin
            $display("[PASS] %s", name);
            pass_cnt++;
        end
    endtask

    task automatic write_dmem (
        input logic [2:0]  f3,
        input logic [31:0] addr,
        input logic [31:0] data
    );
        @(negedge clk);
        mem_read   = 1'b0;
        mem_write  = 1'b1;
        funct3     = f3;
        dmem_addr  = addr;
        dmem_wdata = data;
        @(posedge clk);
        #1;
        mem_write  = 1'b0;
    endtask

    task automatic check_dmem (
        input string       name,
        input logic        rd_en,
        input logic [2:0]  f3,
        input logic [31:0] addr,
        input logic [31:0] exp_data,
        input logic        exp_misalign
    );
        mem_write = 1'b0;
        mem_read  = rd_en;
        funct3    = f3;
        dmem_addr = addr;
        #5;
        if (dmem_rdata !== exp_data || misaligned !== exp_misalign) begin
            $display("[FAIL] %s | addr=0x%08h exp=0x%08h(mis=%b) got=0x%08h(mis=%b)",
                     name, addr, exp_data, exp_misalign, dmem_rdata, misaligned);
            fail_cnt++;
        end else begin
            $display("[PASS] %s", name);
            pass_cnt++;
        end
    endtask

    initial begin
        imem_addr  = 32'd0;
        mem_read   = 1'b0;
        mem_write  = 1'b0;
        funct3     = 3'b000;
        dmem_addr  = 32'd0;
        dmem_wdata = 32'd0;

        // -------------------------
        // Part A: IMEM Tests
        // -------------------------
        check_imem("IMEM_default_nop", 32'h0000_0000, 32'h0000_0013);

        u_imem.mem[0]    = 32'h0050_0093; // addi x1, x0, 5
        u_imem.mem[1]    = 32'h00A0_0113; // addi x2, x0, 10
        u_imem.mem[4095] = 32'hDEAD_BEEF;

        check_imem("IMEM_word0",     32'h0000_0000, 32'h0050_0093);
        check_imem("IMEM_word1",     32'h0000_0004, 32'h00A0_0113);
        check_imem("IMEM_last_word", 32'h0000_3FFC, 32'hDEAD_BEEF);

        // -------------------------
        // Part B: DMEM Full Word + Sign/Zero Extensions
        // -------------------------
        write_dmem(3'b010, 32'h1000_0000, 32'h80F5_7A12);
        check_dmem("LW_full", 1'b1, 3'b010, 32'h1000_0000, 32'h80F5_7A12, 1'b0);

        // LB (signed)
        check_dmem("LB_b0",   1'b1, 3'b000, 32'h1000_0000, 32'h0000_0012, 1'b0);
        check_dmem("LB_b1",   1'b1, 3'b000, 32'h1000_0001, 32'h0000_007A, 1'b0);
        check_dmem("LB_b2",   1'b1, 3'b000, 32'h1000_0002, 32'hFFFF_FFF5, 1'b0);
        check_dmem("LB_b3",   1'b1, 3'b000, 32'h1000_0003, 32'hFFFF_FF80, 1'b0);

        // LBU (unsigned)
        check_dmem("LBU_b0",  1'b1, 3'b100, 32'h1000_0000, 32'h0000_0012, 1'b0);
        check_dmem("LBU_b1",  1'b1, 3'b100, 32'h1000_0001, 32'h0000_007A, 1'b0);
        check_dmem("LBU_b2",  1'b1, 3'b100, 32'h1000_0002, 32'h0000_00F5, 1'b0);
        check_dmem("LBU_b3",  1'b1, 3'b100, 32'h1000_0003, 32'h0000_0080, 1'b0);

        // LH / LHU
        check_dmem("LH_h0",   1'b1, 3'b001, 32'h1000_0000, 32'h0000_7A12, 1'b0);
        check_dmem("LH_h1",   1'b1, 3'b001, 32'h1000_0002, 32'hFFFF_80F5, 1'b0);
        check_dmem("LHU_h0",  1'b1, 3'b101, 32'h1000_0000, 32'h0000_7A12, 1'b0);
        check_dmem("LHU_h1",  1'b1, 3'b101, 32'h1000_0002, 32'h0000_80F5, 1'b0);

        // -------------------------
        // Part C: SB / SH Lane Isolation
        // -------------------------
        write_dmem(3'b000, 32'h1000_0001, 32'hFFFF_FFCC);
        check_dmem("SB_lane1_lw", 1'b1, 3'b010, 32'h1000_0000, 32'h80F5_CC12, 1'b0);

        write_dmem(3'b000, 32'h1000_0003, 32'h0000_0041);
        check_dmem("SB_lane3_lw", 1'b1, 3'b010, 32'h1000_0000, 32'h41F5_CC12, 1'b0);

        write_dmem(3'b001, 32'h1000_0002, 32'h0000_BEEF);
        check_dmem("SH_hi_lw",    1'b1, 3'b010, 32'h1000_0000, 32'hBEEF_CC12, 1'b0);

        write_dmem(3'b001, 32'h1000_0000, 32'h0000_1234);
        check_dmem("SH_lo_lw",    1'b1, 3'b010, 32'h1000_0000, 32'hBEEF_1234, 1'b0);

        // Write-enable hold
        @(negedge clk);
        mem_read   = 1'b0;
        mem_write  = 1'b0;
        funct3     = 3'b010;
        dmem_addr  = 32'h1000_0000;
        dmem_wdata = 32'h0000_0000;
        @(posedge clk); #1;
        check_dmem("WE_low_hold", 1'b1, 3'b010, 32'h1000_0000, 32'hBEEF_1234, 1'b0);

        // Upper boundary & no aliasing
        write_dmem(3'b010, 32'h1000_3FFC, 32'hCAFE_BABE);
        check_dmem("DMEM_last_word",   1'b1, 3'b010, 32'h1000_3FFC, 32'hCAFE_BABE, 1'b0);
        check_dmem("DMEM_no_alias_w0", 1'b1, 3'b010, 32'h1000_0000, 32'hBEEF_1234, 1'b0);

        // -------------------------
        // Part D: Misaligned Access Protection
        // -------------------------
        @(negedge clk);
        mem_read   = 1'b0;
        mem_write  = 1'b1;
        funct3     = 3'b010; // SW at +2
        dmem_addr  = 32'h1000_0002;
        dmem_wdata = 32'hBAD0_BAD0;
        #1;
        if (misaligned === 1'b1) begin
            $display("[PASS] Misalign_SW_flag");
            pass_cnt++;
        end else begin
            $display("[FAIL] Misalign_SW_flag | got=%b", misaligned);
            fail_cnt++;
        end
        @(posedge clk); #1;
        mem_write = 1'b0;
        check_dmem("Misalign_SW_no_corrupt", 1'b1, 3'b010, 32'h1000_0000, 32'hBEEF_1234, 1'b0);

        @(negedge clk);
        mem_write  = 1'b1;
        funct3     = 3'b001; // SH at +1
        dmem_addr  = 32'h1000_0001;
        dmem_wdata = 32'h0000_DEAD;
        #1;
        if (misaligned === 1'b1) begin
            $display("[PASS] Misalign_SH_flag");
            pass_cnt++;
        end else begin
            $display("[FAIL] Misalign_SH_flag | got=%b", misaligned);
            fail_cnt++;
        end
        @(posedge clk); #1;
        mem_write = 1'b0;
        check_dmem("Misalign_SH_no_corrupt", 1'b1, 3'b010, 32'h1000_0000, 32'hBEEF_1234, 1'b0);

        check_dmem("Misalign_LW",     1'b1, 3'b010, 32'h1000_0001, 32'h0000_0000, 1'b1);
        check_dmem("Misalign_LH",     1'b1, 3'b001, 32'h1000_0003, 32'h0000_0000, 1'b1);
        check_dmem("Misalign_LHU",    1'b1, 3'b101, 32'h1000_0001, 32'h0000_0000, 1'b1);
        check_dmem("Read_gated_zero", 1'b0, 3'b010, 32'h1000_0000, 32'h0000_0000, 1'b0);

        $display("----------------------------------------");
        $display("MEM TB DONE: %0d PASSED, %0d FAILED", pass_cnt, fail_cnt);
        if (fail_cnt == 0) $display("ALL TESTS PASSED!");
        $display("----------------------------------------");
        $finish;
    end

endmodule

