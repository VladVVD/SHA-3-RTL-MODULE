`timescale 1ns / 1ps

import keccak_pkg::*;

module keccak_core(
    input logic clk,
    input logic rst,
    input logic start,

    input keccak_state state_in,
    output keccak_state state_out,
    output logic valid
);

    typedef enum logic [1:0] {INIT, CALC, DONE} state_t;
    state_t state_p, state_n;
    
    keccak_state matrix_p, matrix_n;
    logic [4:0] round_p, round_n;
    logic valid_p, valid_n;
    
    keccak_state next_matrix;

    keccak_round round_inst (
        .state_in(matrix_p),
        .round(RC[round_p]),
        .state_out(next_matrix)
    );

    always_ff @(posedge clk or negedge rst) begin
        if (!rst) begin
            state_p <= INIT;
            matrix_p <= '0;
            round_p <= '0;
            valid_p <= 1'b0;
        end else begin
            state_p <= state_n;
            matrix_p <= matrix_n;
            round_p <= round_n;
            valid_p <= valid_n;
        end
    end
    
    always_comb begin
        state_n = state_p;
        matrix_n = matrix_p;
        round_n = round_p;
        valid_n = valid_p;
        
        case (state_p)
            INIT: begin
                valid_n = 1'b0;
                
                if (start) begin
                    matrix_n = state_in;
                    round_n = 5'd0;
                    state_n = CALC;
                 end
            end
            
            CALC: begin
                matrix_n = next_matrix;
                
                if (round_p == 5'd23) begin
                    state_n = DONE;
                end else begin
                    round_n = round_p + 1;
                end
            end
            
            DONE: begin
                valid_n = 1'b1;
                state_n = INIT;
            end
            default: begin
                state_n = INIT;
            end
        endcase
    end
    
    assign state_out = matrix_p;
    assign valid = valid_p;
endmodule
