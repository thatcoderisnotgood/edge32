`timescale 1ns/1ps

module tb_regfile;
    reg         clk = 1'b0;
    reg         rst_n;
    reg         we;
    reg  [4:0]  rs1_addr, rs2_addr, rd_addr;
    reg  [31:0] rd_data;
    wire [31:0] rs1_data, rs2_data;

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    // Clock toggles every 5ns (full tick every 10ns)
    always #5 clk = ~clk;

    // Plug in our register file
    regfile dut (
        .clk(clk),
        .rst_n(rst_n),
        .we(we),
        .rs1_addr(rs1_addr),
        .rs2_addr(rs2_addr),
        .rd_addr(rd_addr),
        .rd_data(rd_data),
        .rs1_data(rs1_data),
        .rs2_data(rs2_data)
    );

    // Helper: write one number into a slot on a clock edge
    task write_reg;
        input [4:0]  addr;
        input [31:0] data;
        begin
            @(negedge clk);
            we      = 1'b1;
            rd_addr = addr;
            rd_data = data;
            @(posedge clk);
            #1;
            we      = 1'b0;
        end
    endtask

    // Helper: read two slots at once and check both answers
    task check_read;
        input [4:0]   addr1;
        input [31:0]  exp1;
        input [4:0]   addr2;
        input [31:0]  exp2;
        input [127:0] name;
        begin
            rs1_addr = addr1;
            rs2_addr = addr2;
            #1;
            if (rs1_data === exp1 && rs2_data === exp2) begin
                $display("PASS | %0s | x%0d=%h x%0d=%h", name, addr1, rs1_data, addr2, rs2_data);
                pass_cnt = pass_cnt + 1;
            end else begin
                $display("FAIL | %0s | x%0d got %h (exp %h) | x%0d got %h (exp %h)",
                         name, addr1, rs1_data, exp1, addr2, rs2_data, exp2);
                fail_cnt = fail_cnt + 1;
            end
        end
    endtask

    initial begin
        // Start in reset
        rst_n    = 1'b0;
        we       = 1'b0;
        rs1_addr = 5'd0;
        rs2_addr = 5'd0;
        rd_addr  = 5'd0;
        rd_data  = 32'd0;

        repeat (2) @(posedge clk);
        #1;
        rst_n = 1'b1;
        #1;

        // 1. Everything should be 0 after reset
        check_read(5'd5, 32'd0, 5'd31, 32'd0, "RESET_ZERO");

        // 2. Write x1 and x2, then read both at the same time
        write_reg(5'd1, 32'h1234_5678);
        write_reg(5'd2, 32'hDEAD_BEEF);
        check_read(5'd1, 32'h1234_5678, 5'd2, 32'hDEAD_BEEF, "WR_RD_X1_X2");

        // 3. Try writing to x0 -> must still read 0
        write_reg(5'd0, 32'hFFFF_FFFF);
        check_read(5'd0, 32'd0, 5'd1, 32'h1234_5678, "X0_LOCKED_ZERO");

        // 4. With we = 0, x1 must NOT change
        @(negedge clk);
        we      = 1'b0;
        rd_addr = 5'd1;
        rd_data = 32'h9999_9999;
        @(posedge clk);
        #1;
        check_read(5'd1, 32'h1234_5678, 5'd2, 32'hDEAD_BEEF, "WE_LOW_HOLD");

        // 5. Overwrite x1 and read it from both ports
        write_reg(5'd1, 32'h0000_0042);
        check_read(5'd1, 32'h0000_0042, 5'd1, 32'h0000_0042, "OVERWRITE_X1");

        // 6. Test the last slot (x31)
        write_reg(5'd31, 32'hCAFE_BABE);
        check_read(5'd31, 32'hCAFE_BABE, 5'd0, 32'd0, "WR_RD_X31");

        // 7. Reset clears saved values back to 0
        @(negedge clk);
        rst_n = 1'b0;
        @(posedge clk);
        #1;
        rst_n = 1'b1;
        check_read(5'd1, 32'd0, 5'd31, 32'd0, "RESET_CLEAR");

        $display("--------------------------------");
        $display("DONE: %0d PASSED, %0d FAILED", pass_cnt, fail_cnt);
        $finish;
    end
endmodule
