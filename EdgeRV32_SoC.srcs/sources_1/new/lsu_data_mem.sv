`timescale 1ns / 1ps

module lsu_data_mem #(
    parameter int WORDS     = 4096, // 4096 x 4B = 16 KB (0x1000_0000 - 0x1000_3FFF)
    parameter     INIT_FILE = ""
)(
    input  logic        clk,
    input  logic        mem_read,
    input  logic        mem_write,
    input  logic [2:0]  funct3,
    input  logic [31:0] addr,
    input  logic [31:0] wdata,

    output logic [31:0] rdata,
    output logic        misaligned
);

    localparam int ADDR_W = $clog2(WORDS);

    logic [31:0] mem [0:WORDS-1];

    logic [ADDR_W-1:0] word_addr;
    logic [1:0]        byte_off;
    logic [31:0]       raw_word;
    logic [7:0]        selected_byte;
    logic [15:0]       selected_half;

    logic [3:0]        byte_we;
    logic [31:0]       wdata_aligned;
    logic              ld_misaligned;
    logic              st_misaligned;

    initial begin
        for (int i = 0; i < WORDS; i++) begin
            mem[i] = 32'd0;
        end
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, mem);
        end
    end

    assign word_addr = addr[ADDR_W+1:2];
    assign byte_off  = addr[1:0];
    assign raw_word  = mem[word_addr];

    // -------------------------
    // Store Formatter (SB / SH / SW, Little-Endian)
    // -------------------------
    always_comb begin
        byte_we       = 4'b0000;
        wdata_aligned = 32'd0;
        st_misaligned = 1'b0;

        if (mem_write) begin
            case (funct3)
                3'b000: begin // SB
                    case (byte_off)
                        2'b00: begin byte_we = 4'b0001; wdata_aligned = {24'd0, wdata[7:0]};        end
                        2'b01: begin byte_we = 4'b0010; wdata_aligned = {16'd0, wdata[7:0],  8'd0}; end
                        2'b10: begin byte_we = 4'b0100; wdata_aligned = {8'd0,  wdata[7:0], 16'd0}; end
                        2'b11: begin byte_we = 4'b1000; wdata_aligned = {wdata[7:0],        24'd0}; end
                    endcase
                end

                3'b001: begin // SH
                    if (byte_off[0]) begin
                        st_misaligned = 1'b1;
                    end else if (byte_off[1]) begin
                        byte_we       = 4'b1100;
                        wdata_aligned = {wdata[15:0], 16'd0};
                    end else begin
                        byte_we       = 4'b0011;
                        wdata_aligned = {16'd0, wdata[15:0]};
                    end
                end

                3'b010: begin // SW
                    if (byte_off != 2'b00) begin
                        st_misaligned = 1'b1;
                    end else begin
                        byte_we       = 4'b1111;
                        wdata_aligned = wdata;
                    end
                end

                default: begin
                    byte_we = 4'b0000;
                end
            endcase
        end
    end

    // Synchronous byte-masked write (suppressed if misaligned)
    always_ff @(posedge clk) begin
        if (mem_write && !st_misaligned) begin
            if (byte_we[0]) mem[word_addr][7:0]   <= wdata_aligned[7:0];
            if (byte_we[1]) mem[word_addr][15:8]  <= wdata_aligned[15:8];
            if (byte_we[2]) mem[word_addr][23:16] <= wdata_aligned[23:16];
            if (byte_we[3]) mem[word_addr][31:24] <= wdata_aligned[31:24];
        end
    end

    // -------------------------
    // Load Formatter (LB / LH / LW / LBU / LHU, Little-Endian)
    // -------------------------
    always_comb begin
        case (byte_off)
            2'b00: selected_byte = raw_word[7:0];
            2'b01: selected_byte = raw_word[15:8];
            2'b10: selected_byte = raw_word[23:16];
            2'b11: selected_byte = raw_word[31:24];
        endcase
    end

    assign selected_half = byte_off[1] ? raw_word[31:16] : raw_word[15:0];

    always_comb begin
        rdata         = 32'd0;
        ld_misaligned = 1'b0;

        if (mem_read) begin
            case (funct3)
                3'b000: rdata = {{24{selected_byte[7]}}, selected_byte}; // LB
                3'b001: begin                                             // LH
                    if (byte_off[0]) ld_misaligned = 1'b1;
                    else             rdata = {{16{selected_half[15]}}, selected_half};
                end
                3'b010: begin                                             // LW
                    if (byte_off != 2'b00) ld_misaligned = 1'b1;
                    else                   rdata = raw_word;
                end
                3'b100: rdata = {24'd0, selected_byte};                  // LBU
                3'b101: begin                                             // LHU
                    if (byte_off[0]) ld_misaligned = 1'b1;
                    else             rdata = {16'd0, selected_half};
                end
                default: rdata = 32'd0;
            endcase
        end
    end

    assign misaligned = ld_misaligned | st_misaligned;

endmodule
