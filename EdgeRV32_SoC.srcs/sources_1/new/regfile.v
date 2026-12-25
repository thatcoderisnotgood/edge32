module regfile (
    input  wire        clk,       // clock (saves data on rising edge)
    input  wire        rst_n,     // reset: 0 = clear all to 0, 1 = normal run
    input  wire        we,        // write enable: 1 = save rd_data
    input  wire [4:0]  rs1_addr,  // read slot 1 (0 to 31)
    input  wire [4:0]  rs2_addr,  // read slot 2 (0 to 31)
    input  wire [4:0]  rd_addr,   // write slot (0 to 31)
    input  wire [31:0] rd_data,   // number to save
    output wire [31:0] rs1_data,  // number coming out of slot 1
    output wire [31:0] rs2_data   // number coming out of slot 2
);
    reg [31:0] regs [0:31];       // 32 slots, each 32 bits wide
    integer i;

    // Save on the rising edge of the clock
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1)
                regs[i] <= 32'd0;
        end else if (we && (rd_addr != 5'd0)) begin
            // Block writes to x0 (x0 must always stay 0 in RISC-V)
            regs[rd_addr] <= rd_data;
        end
    end

    // Read instantly; x0 always returns 0
    assign rs1_data = (rs1_addr == 5'd0) ? 32'd0 : regs[rs1_addr];
    assign rs2_data = (rs2_addr == 5'd0) ? 32'd0 : regs[rs2_addr];
endmodule
