`timescale 1ns / 1ps

import keccak_pkg::*;

module sha_3_256(
    input logic clk,
    input logic rst,
    
    input logic [63:0] data_in,
    input logic start,
    input logic is_last,
    input  logic [2:0] last_byte_cnt,
    
    output logic [255:0] hash_out,
    
    output logic valid_out 
    );
    
    typedef enum logic [1:0] {INIT, PERMUTE, DONE} state_t;
    state_t state_p, state_n;
    
    keccak_state matrix_p, matrix_n;
    logic [4:0] word_cnt_p, word_cnt_n;
    logic is_last_p, is_last_n;
    logic valid_p, valid_n;
    
    logic core_start;
    logic core_valid;
    keccak_state core_out;
    
    keccak_core sha_inst (
        .clk(clk),
        .rst(rst),
        .start(core_start),
        .valid(core_valid),
        .state_in(matrix_n),
        .state_out(core_out)
    );
    
    always_ff @(posedge clk or negedge rst) begin
        if (!rst) begin
            state_p <= INIT;
            matrix_p <= '0;
            word_cnt_p <= '0;
            is_last_p <= '0;
            valid_p <= 1'b0;
        end else begin
            state_p <= state_n;
            matrix_p <= matrix_n;
            word_cnt_p <= word_cnt_n;
            is_last_p <= is_last_n;
            valid_p <= valid_n;
        end
    end
    
    always_comb begin
        int x, y;
        logic [63:0] clean_data;
        state_n = state_p;
        matrix_n = matrix_p;
        word_cnt_n = word_cnt_p;
        is_last_n = is_last_p;
        valid_n = valid_p;
        core_start = 1'b0;
        
        case (state_p)
            INIT: begin            
                if (start || is_last) begin
                    valid_n = 1'b0;
                    
                    x = word_cnt_p % 5;
                    y = word_cnt_p / 5;
                    
                    matrix_n[x][y] = matrix_p[x][y] ^ (start ? data_in : 64'h0);
                    
                    if (is_last) begin
                        case (last_byte_cnt)
                            3'd0: clean_data = 64'h0000000000000000;
                            3'd1: clean_data = data_in & 64'h00000000000000FF;
                            3'd2: clean_data = data_in & 64'h000000000000FFFF;
                            3'd3: clean_data = data_in & 64'h0000000000FFFFFF;
                            3'd4: clean_data = data_in & 64'h00000000FFFFFFFF;
                            3'd5: clean_data = data_in & 64'h000000FFFFFFFFFF;
                            3'd6: clean_data = data_in & 64'h0000FFFFFFFFFFFF;
                            3'd7: clean_data = data_in & 64'h00FFFFFFFFFFFFFF;
                        endcase
                    end else begin
                        clean_data = start ? data_in : 64'h0;
                    end

                    matrix_n[x][y] = matrix_p[x][y] ^ clean_data;
                    
                    if (is_last) begin
                        matrix_n[x][y] = matrix_n[x][y] ^ (64'h0000000000000006 << (last_byte_cnt * 8));
                        
                        matrix_n[1][3] = matrix_n[1][3] ^ 64'h8000000000000000;
                        
                        core_start = 1'b1;
                        word_cnt_n = '0;
                        is_last_n = 1'b1;
                        state_n = PERMUTE;   
                    end else if (word_cnt_p == 5'd16) begin
                        core_start = 1'b1;
                        word_cnt_n = '0;
                        state_n = PERMUTE;
                    end else begin 
                        word_cnt_n = word_cnt_p + 1;
                    end
                 end
            end
            PERMUTE: begin
                if (core_valid == 1'b1) begin
                    matrix_n = core_out;
                    if (is_last_p) begin
                          state_n = DONE;
                    end else begin
                        state_n = INIT;
                    end
                end    
            end
            DONE: begin
                valid_n = 1'b1;
                is_last_n = 1'b0;
                state_n = INIT;
            end        
            default: begin
                state_n = INIT;
            end
        endcase
    end
    
    function automatic logic [63:0] bswap64(input logic [63:0] w);
        bswap64 = {w[7:0], w[15:8], w[23:16], w[31:24], w[39:32], w[47:40], w[55:48], w[63:56]};
    endfunction
    
    assign hash_out = {bswap64(matrix_p[0][0]), bswap64(matrix_p[1][0]), bswap64(matrix_p[2][0]), bswap64(matrix_p[3][0])};
    assign valid_out = valid_p;
    
    
endmodule
