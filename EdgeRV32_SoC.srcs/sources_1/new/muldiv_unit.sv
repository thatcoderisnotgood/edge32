`timescale 1ns / 1ps

module muldiv_unit (
    input  logic                     clk,
    input  logic                     rst_n,     // Async active-low reset
    input  logic                     start,     // Pulse high for 1 cycle to begin op
    input  rv32im_pkg::muldiv_op_e   op,
    input  logic [31:0]              a,
    input  logic [31:0]              b,
    output logic [31:0]              result,
    output logic                     busy,
    output logic                     done
);
    import rv32im_pkg::*;

    typedef enum logic [2:0] {
        IDLE,
        MUL_RUN,
        DIV_RUN,
        DIV_SIGN,
        DONE_ST
    } state_e;

    state_e      state;
    logic [5:0]  cnt;
    logic [31:0] res_reg;

    // Registered multiply operands & staged product
    logic [31:0]        mul_a_reg;
    logic [31:0]        mul_b_reg;
    muldiv_op_e         mul_op_reg;
    logic [31:0]        mul_res_reg;
    logic signed [63:0] mul_ss_comb;
    logic signed [63:0] mul_su_comb;
    logic        [63:0] mul_uu_comb;

    // Division state registers
    logic        div_signed;
    logic        div_is_rem;
    logic        div_neg_q;
    logic        div_neg_r;
    logic        div_by_zero;
    logic        div_overflow;
    logic [31:0] dividend_u;
    logic [31:0] divisor_u;
    logic [31:0] quot_reg;
    logic [32:0] rem_reg;
    logic [31:0] q_raw_reg;
    logic [31:0] r_raw_reg;

    // Combinational step helpers for restoring unsigned division
    logic [32:0] rem_shifted;
    logic [32:0] rem_sub;
    logic        rem_ge_div;

    always_comb begin
        mul_ss_comb = $signed({{32{mul_a_reg[31]}}, mul_a_reg}) *
                      $signed({{32{mul_b_reg[31]}}, mul_b_reg});
        mul_su_comb = $signed({{32{mul_a_reg[31]}}, mul_a_reg}) *
                      $signed({32'd0, mul_b_reg});
        mul_uu_comb = {32'd0, mul_a_reg} * {32'd0, mul_b_reg};

        rem_shifted = {rem_reg[31:0], dividend_u[31]};
        rem_sub     = rem_shifted - {1'b0, divisor_u};
        rem_ge_div  = (rem_shifted >= {1'b0, divisor_u});
    end

    assign result = res_reg;
    assign busy   = (state == MUL_RUN) || (state == DIV_RUN) || (state == DIV_SIGN);
    assign done   = (state == DONE_ST);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= IDLE;
            cnt          <= 6'd0;
            res_reg      <= 32'd0;
            mul_a_reg    <= 32'd0;
            mul_b_reg    <= 32'd0;
            mul_op_reg   <= MULDIV_MUL;
            mul_res_reg  <= 32'd0;
            div_signed   <= 1'b0;
            div_is_rem   <= 1'b0;
            div_neg_q    <= 1'b0;
            div_neg_r    <= 1'b0;
            div_by_zero  <= 1'b0;
            div_overflow <= 1'b0;
            dividend_u   <= 32'd0;
            divisor_u    <= 32'd0;
            quot_reg     <= 32'd0;
            rem_reg      <= 33'd0;
            q_raw_reg    <= 32'd0;
            r_raw_reg    <= 32'd0;
        end else begin
            case (state)
                IDLE: begin
                    if (start) begin
                        unique case (op)
                            MULDIV_MUL,
                            MULDIV_MULH,
                            MULDIV_MULHSU,
                            MULDIV_MULHU: begin
                                mul_a_reg  <= a;
                                mul_b_reg  <= b;
                                mul_op_reg <= op;
                                cnt        <= 6'd1;
                                state      <= MUL_RUN;
                            end

                            default: begin // DIV, DIVU, REM, REMU
                                div_signed   <= (op == MULDIV_DIV) || (op == MULDIV_REM);
                                div_is_rem   <= (op == MULDIV_REM) || (op == MULDIV_REMU);
                                div_by_zero  <= (b == 32'd0);
                                div_overflow <= ((op == MULDIV_DIV) || (op == MULDIV_REM)) &&
                                                (a == 32'h8000_0000) && (b == 32'hFFFF_FFFF);

                                if ((op == MULDIV_DIV) || (op == MULDIV_REM)) begin
                                    dividend_u <= a[31] ? (~a + 32'd1) : a;
                                    divisor_u  <= b[31] ? (~b + 32'd1) : b;
                                    div_neg_q  <= (a[31] ^ b[31]) && (b != 32'd0);
                                    div_neg_r  <= a[31];
                                end else begin
                                    dividend_u <= a;
                                    divisor_u  <= b;
                                    div_neg_q  <= 1'b0;
                                    div_neg_r  <= 1'b0;
                                end

                                quot_reg  <= 32'd0;
                                rem_reg   <= 33'd0;
                                q_raw_reg <= 32'd0;
                                r_raw_reg <= 32'd0;
                                cnt       <= 6'd0;
                                state     <= DIV_RUN;
                            end
                        endcase
                    end
                end

                MUL_RUN: begin
                    if (cnt == 6'd1) begin
                        unique case (mul_op_reg)
                            MULDIV_MUL:    mul_res_reg <= mul_ss_comb[31:0];
                            MULDIV_MULH:   mul_res_reg <= mul_ss_comb[63:32];
                            MULDIV_MULHSU: mul_res_reg <= mul_su_comb[63:32];
                            MULDIV_MULHU:  mul_res_reg <= mul_uu_comb[63:32];
                            default:       mul_res_reg <= 32'd0;
                        endcase
                        cnt <= 6'd0;
                    end else begin
                        res_reg <= mul_res_reg;
                        state   <= DONE_ST;
                    end
                end

                DIV_RUN: begin
                    if (div_by_zero) begin
                        if (!div_is_rem) begin
                            res_reg <= 32'hFFFF_FFFF;
                        end else if (div_signed && div_neg_r) begin
                            res_reg <= ~dividend_u + 32'd1;
                        end else begin
                            res_reg <= dividend_u;
                        end
                        state <= DONE_ST;
                    end else if (div_overflow) begin
                        res_reg <= div_is_rem ? 32'd0 : 32'h8000_0000;
                        state   <= DONE_ST;
                    end else begin
                        if (rem_ge_div) begin
                            rem_reg  <= rem_sub;
                            quot_reg <= {quot_reg[30:0], 1'b1};
                        end else begin
                            rem_reg  <= rem_shifted;
                            quot_reg <= {quot_reg[30:0], 1'b0};
                        end
                        dividend_u <= {dividend_u[30:0], 1'b0};

                        if (cnt == 6'd31) begin
                            if (rem_ge_div) begin
                                r_raw_reg <= rem_sub[31:0];
                                q_raw_reg <= {quot_reg[30:0], 1'b1};
                            end else begin
                                r_raw_reg <= rem_shifted[31:0];
                                q_raw_reg <= {quot_reg[30:0], 1'b0};
                            end
                            state <= DIV_SIGN;
                        end else begin
                            cnt <= cnt + 6'd1;
                        end
                    end
                end

                DIV_SIGN: begin
                    if (div_is_rem) begin
                        res_reg <= (div_signed && div_neg_r) ? (~r_raw_reg + 32'd1) : r_raw_reg;
                    end else begin
                        res_reg <= (div_signed && div_neg_q) ? (~q_raw_reg + 32'd1) : q_raw_reg;
                    end
                    state <= DONE_ST;
                end

                DONE_ST: begin
                    state <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
