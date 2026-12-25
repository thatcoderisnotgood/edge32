`timescale 1ns / 1ps

module instr_mem #(
    parameter int WORDS     = 4096, // 4096 x 4B = 16 KB (0x0000_0000 - 0x0000_3FFF)
    parameter     INIT_FILE = "rv32im_smoke.hex"
)(
    input  logic [31:0] addr,
    output logic [31:0] instr
);

    localparam int ADDR_W = $clog2(WORDS);

    logic [31:0] mem [0:WORDS-1];

    initial begin
        for (int i = 0; i < WORDS; i++) begin
            mem[i] = 32'h0000_0013; // NOP (addi x0, x0, 0)
        end
        if (INIT_FILE != "") begin
            $display("INSTR_MEM: loading hex from %s", INIT_FILE);
            $readmemh(INIT_FILE, mem);
            $display("INSTR_MEM: mem[0]=0x%08h mem[1]=0x%08h mem[2]=0x%08h",
                     mem[0], mem[1], mem[2]);
        end
    end

    // Word-aligned combinational fetch (maps 0x0000_0000..0x0000_3FFC)
    assign instr = mem[addr[ADDR_W+1:2]];

endmodule


