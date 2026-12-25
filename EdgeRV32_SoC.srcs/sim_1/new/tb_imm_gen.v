`timescale 1ns / 1ps

module tb_imm_gen;

    reg  [31:0] inst;
    wire [31:0] imm;

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    imm_gen dut (
        .inst (inst),
        .imm  (imm)
    );

    task check;
        input [31:0]  in_inst;
        input [31:0]  exp_imm;
        input [127:0] name;
        begin
            inst = in_inst;
            #5;
            if (imm === exp_imm) begin
                pass_cnt = pass_cnt + 1;
            end else begin
                fail_cnt = fail_cnt + 1;
                $display("FAIL [%0s]: inst=%08h got=%08h exp=%08h", name, in_inst, imm, exp_imm);
            end
        end
    endtask

    initial begin
        // I-type
        check({12'h005, 5'd2, 3'b000, 5'd1, 7'b0010011}, 32'h00000005, "I_ADDI_POS");
        check({12'hFF0, 5'd1, 3'b010, 5'd2, 7'b0000011}, 32'hFFFFFFF0, "I_LW_NEG");
        check({12'h00C, 5'd5, 3'b000, 5'd1, 7'b1100111}, 32'h0000000C, "I_JALR_POS");

        // S-type
        check({7'b1111111, 5'd2, 5'd1, 3'b010, 5'b11100, 7'b0100011}, 32'hFFFFFFFC, "S_SW_NEG");

        // B-type (raw hex, exercises inst[7] -> imm[11] and sign ext)
        check(32'h000006E3, 32'h0000080C, "B_BEQ_POS");
        check(32'hFE001CE3, 32'hFFFFFFF8, "B_BNE_NEG");

        // U-type
        check({20'hABCDE, 5'd1, 7'b0110111}, 32'hABCDE000, "U_LUI");
        check({20'h12345, 5'd2, 7'b0010111}, 32'h12345000, "U_AUIPC");

        // J-type (raw hex, exercises inst[20] -> imm[11] and inst[19:12])
        check(32'h00DA50EF, 32'h000A580C, "J_JAL_POS");
        check(32'hFFDFF06F, 32'hFFFFFFFC, "J_JAL_NEG");

        // R-type (default -> 0)
        check({7'b0000000, 5'd2, 5'd1, 3'b000, 5'd3, 7'b0110011}, 32'h00000000, "R_DEFAULT");

        $display("----------------------------------------");
        $display("DONE: %0d PASSED, %0d FAILED", pass_cnt, fail_cnt);
        $finish;
    end

endmodule

