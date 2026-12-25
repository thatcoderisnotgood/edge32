module alu (
    input  wire [31:0] a,       // first number
    input  wire [31:0] b,       // second number
    input  wire [3:0]  op,      // chooses which operation to do (0 to 9)
    output reg  [31:0] result,  // final answer
    output wire        zero     // becomes 1 if answer is 0
);
    // Readable names for each operation number
    localparam OP_ADD  = 4'd0;  // add
    localparam OP_SUB  = 4'd1;  // subtract
    localparam OP_AND  = 4'd2;
    localparam OP_OR   = 4'd3;
    localparam OP_XOR  = 4'd4;
    localparam OP_SLL  = 4'd5;  // shift left
    localparam OP_SRL  = 4'd6;  // shift right (fills left with 0)
    localparam OP_SRA  = 4'd7;  // shift right (keeps minus sign)
    localparam OP_SLT  = 4'd8;  // is a < b? (treats numbers as +/-)
    localparam OP_SLTU = 4'd9;  // is a < b? (treats numbers as positive only)

    always @(*) begin
        case (op)
            OP_ADD:  result = a + b;
            OP_SUB:  result = a - b;
            OP_AND:  result = a & b;
            OP_OR:   result = a | b;
            OP_XOR:  result = a ^ b;
            OP_SLL:  result = a << b[4:0];
            OP_SRL:  result = a >> b[4:0];
            OP_SRA:  result = $signed(a) >>> b[4:0];
            OP_SLT:  result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
            OP_SLTU: result = (a < b) ? 32'd1 : 32'd0;
            default: result = 32'd0;
        endcase
    end

    assign zero = (result == 32'd0);
endmodule

