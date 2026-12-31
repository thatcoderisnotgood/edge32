module apb_reg_slave #(
    parameter int ADDR_WIDTH = 8,
    parameter int DATA_WIDTH = 32
) (
    input  logic                    PCLK,
    input  logic                    PRESETn,
    input  logic                    PSEL,
    input  logic                    PENABLE,
    input  logic                    PWRITE,
    input  logic [ADDR_WIDTH-1:0]   PADDR,
    input  logic [DATA_WIDTH-1:0]   PWDATA,
    input  logic [(DATA_WIDTH/8)-1:0] PSTRB,
    output logic [DATA_WIDTH-1:0]   PRDATA,
    output logic                    PREADY,
    output logic                    PSLVERR
);
    // Register Map (word-aligned offsets)
    localparam logic [ADDR_WIDTH-1:0] ADDR_CTRL     = 8'h00; // R/W
    localparam logic [ADDR_WIDTH-1:0] ADDR_STATUS   = 8'h04; // RO
    localparam logic [ADDR_WIDTH-1:0] ADDR_DATA_IN  = 8'h08; // R/W
    localparam logic [ADDR_WIDTH-1:0] ADDR_DATA_OUT = 8'h0C; // R/W

    logic [DATA_WIDTH-1:0] reg_ctrl;
    logic [DATA_WIDTH-1:0] reg_status;
    logic [DATA_WIDTH-1:0] reg_data_in;
    logic [DATA_WIDTH-1:0] reg_data_out;

    // Zero wait-state slave: always ready during ACCESS phase
    assign PREADY = 1'b1;

    wire access_phase = PSEL && PENABLE && PREADY;
    wire valid_addr   = (PADDR == ADDR_CTRL) || (PADDR == ADDR_STATUS) ||
                        (PADDR == ADDR_DATA_IN) || (PADDR == ADDR_DATA_OUT);
    wire write_to_ro  = PWRITE && (PADDR == ADDR_STATUS);

    // Assert PSLVERR only on the completing cycle of an invalid transfer
    assign PSLVERR = access_phase && (!valid_addr || write_to_ro);

    // Byte-masked write logic
    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            reg_ctrl     <= 32'h0000_0000;
            reg_status   <= 32'h0000_00A5; // Default signature status value
            reg_data_in  <= 32'h0000_0000;
            reg_data_out <= 32'h0000_0000;
        end else if (access_phase && PWRITE && valid_addr && !write_to_ro) begin
            for (int i = 0; i < DATA_WIDTH/8; i++) begin
                if (PSTRB[i]) begin
                    case (PADDR)
                        ADDR_CTRL:     reg_ctrl[i*8 +: 8]     <= PWDATA[i*8 +: 8];
                        ADDR_DATA_IN:  reg_data_in[i*8 +: 8]  <= PWDATA[i*8 +: 8];
                        ADDR_DATA_OUT: reg_data_out[i*8 +: 8] <= PWDATA[i*8 +: 8];
                        default: ;
                    endcase
                end
            end
        end
    end

    // Read mux
    always_comb begin
        PRDATA = 32'h0000_0000;
        if (PSEL && !PWRITE) begin
            case (PADDR)
                ADDR_CTRL:     PRDATA = reg_ctrl;
                ADDR_STATUS:   PRDATA = reg_status;
                ADDR_DATA_IN:  PRDATA = reg_data_in;
                ADDR_DATA_OUT: PRDATA = reg_data_out;
                default:       PRDATA = 32'hDEAD_BEEF;
            endcase
        end
    end
endmodule
