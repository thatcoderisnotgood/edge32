`timescale 1ns/1ps

module tb_alu;
    reg  [31:0] a, b;
    reg  [3:0]  op;
    wire [31:0] result;
    wire        zero;

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    // Plug in our ALU
    alu dut (
        .a(a),
        .b(b),
        .op(op),
        .result(result),
        .zero(zero)
    );

    // Mini helper: feed inputs, wait 10ns, check if answer matches
    task check;
        input [31:0] in_a;
        input [31:0] in_b;
        input [3:0]  in_op;
        input [31:0] expected;
        input [63:0] name;
        begin
            a  = in_a;
            b  = in_b;
            op = in_op;
            #10;
            if (result === expected && zero === (expected == 32'd0)) begin
                $display("PASS | %s | got = %h", name, result);
                pass_cnt = pass_cnt + 1;
            end else begin
                $display("FAIL | %s | got = %h | expected = %h | zero = %b",
                         name, result, expected, zero);
                fail_cnt = fail_cnt + 1;
            end
        end
    endtask

    initial begin
        check(32'd10,        32'd5,         4'd0, 32'd15,        "ADD");
        check(32'd10,        32'd10,        4'd1, 32'd0,         "SUB_Z");
        check(32'hF0F0_00FF, 32'h0FF0_0F0F, 4'd2, 32'h00F0_000F, "AND");
        check(32'hF0F0_0000, 32'h0000_0F0F, 4'd3, 32'hF0F0_0F0F, "OR");
        check(32'hAAAA_AAAA, 32'hFFFF_0000, 4'd4, 32'h5555_AAAA, "XOR");
        check(32'd1,         32'd4,         4'd5, 32'd16,        "SLL");
        check(32'hFFFF_FFF0, 32'd2,         4'd6, 32'h3FFF_FFFC, "SRL");
        check(32'hFFFF_FFF0, 32'd2,         4'd7, 32'hFFFF_FFFC, "SRA");
        check(32'hFFFF_FFFF, 32'd1,         4'd8, 32'd1,         "SLT");
        check(32'hFFFF_FFFF, 32'd1,         4'd9, 32'd0,         "SLTU");

        $display("--------------------------------");
        $display("DONE: %0d PASSED, %0d FAILED", pass_cnt, fail_cnt);
        $finish;
    end
endmodule

