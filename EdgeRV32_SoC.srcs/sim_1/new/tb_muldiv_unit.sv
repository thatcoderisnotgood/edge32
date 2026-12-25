`timescale 1ns / 1ps

module tb_muldiv_unit;
    import rv32im_pkg::*;

    logic         clk = 1'b0;
    logic         rst_n;
    logic         start;
    muldiv_op_e   op;
    logic [31:0]  a;
    logic [31:0]  b;
    logic [31:0]  result;
    logic         busy;
    logic         done;

    int pass_cnt = 0;
    int fail_cnt = 0;

    always #5 clk = ~clk;

    muldiv_unit dut (
        .clk    (clk),
        .rst_n  (rst_n),
        .start  (start),
        .op     (op),
        .a      (a),
        .b      (b),
        .result (result),
        .busy   (busy),
        .done   (done)
    );

    task automatic run_check(
        input string       name,
        input muldiv_op_e  t_op,
        input logic [31:0] t_a,
        input logic [31:0] t_b,
        input logic [31:0] exp_res
    );
        int cyc;
        bit done_seen;
        logic [31:0] latched_res;
        begin
            @(negedge clk);
            op          = t_op;
            a           = t_a;
            b           = t_b;
            start       = 1'b1;
            done_seen   = 1'b0;
            latched_res = 'x;

            @(posedge clk);
            @(negedge clk);
            start = 1'b0;

            cyc = 0;
            while (!done_seen && cyc < 100) begin
                @(posedge clk);
                cyc++;
                if (done) begin
                    done_seen   = 1'b1;
                    latched_res = result;
                end
            end

            if (done_seen && (latched_res === exp_res)) begin
                pass_cnt++;
            end else begin
                fail_cnt++;
                $display("FAIL [%s]: got=0x%08h (%0d) exp=0x%08h (%0d) done=%b cyc=%0d",
                         name, latched_res, $signed(latched_res), exp_res, $signed(exp_res), done_seen, cyc);
            end

            @(posedge clk);
        end
    endtask

    initial begin
        start = 1'b0;
        op    = MULDIV_MUL;
        a     = 32'd0;
        b     = 32'd0;
        rst_n = 1'b0;

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        // Multiply checks
        run_check("MUL_pos",      MULDIV_MUL,    32'd12,        32'd7,         32'd84);
        run_check("MUL_neg",      MULDIV_MUL,    -32'sd6,       32'sd9,        -32'sd54);
        run_check("MULH_signed",  MULDIV_MULH,   32'h4000_0000, 32'h0000_0008, 32'h0000_0002);
        run_check("MULHSU_mix",   MULDIV_MULHSU, -32'sd2,       32'h8000_0000, -32'sd1);
        run_check("MULHU_unsgn",  MULDIV_MULHU,  32'hFFFF_FFFF, 32'h0000_0002, 32'h0000_0001);

        // Divide / Remainder checks
        run_check("DIV_signed",   MULDIV_DIV,    -32'sd45,      32'sd6,        -32'sd7);
        run_check("REM_signed",   MULDIV_REM,    -32'sd45,      32'sd6,        -32'sd3);
        run_check("DIVU_unsgn",   MULDIV_DIVU,   32'd45,        32'd6,         32'd7);
        run_check("REMU_unsgn",   MULDIV_REMU,   32'd45,        32'd6,         32'd3);

        // RISC-V edge cases: divide by zero & INT32_MIN / -1
        run_check("DIV_by_zero",  MULDIV_DIV,    32'd123,       32'd0,         32'hFFFF_FFFF);
        run_check("REM_by_zero",  MULDIV_REM,    -32'sd123,     32'd0,         -32'sd123);
        run_check("DIVU_by_zero", MULDIV_DIVU,   32'd123,       32'd0,         32'hFFFF_FFFF);
        run_check("REMU_by_zero", MULDIV_REMU,   32'd123,       32'd0,         32'd123);
        run_check("DIV_ovf",      MULDIV_DIV,    32'h8000_0000, 32'hFFFF_FFFF, 32'h8000_0000);
        run_check("REM_ovf",      MULDIV_REM,    32'h8000_0000, 32'hFFFF_FFFF, 32'd0);

        $display("----------------------------------------");
        $display("MULDIV TB: PASS=%0d FAIL=%0d", pass_cnt, fail_cnt);
        if (fail_cnt == 0)
            $display("ALL MULDIV TESTS PASSED!");
        else
            $display("MULDIV TESTS FAILED!");
        $display("----------------------------------------");
        $finish;
    end
endmodule


