`timescale 1ns / 1ps

import keccak_pkg::*;

module sha_256(
    input logic clk,
    input logic rst,
    
    input logic [63:0] data_in,
    input logic valid_in,
    input logic is_last,
    
    output logic [255:0] hash_out,
    
    output logic valid_out 
    );
    
    typedef enum logic [1:0] {INIT, PERMUTE, SQUEEZE} state_t;
    state_t state_p, state_n;
    
    keccak_state matrix_p, matrix_n;
    logic [4:0] word_cnt_p, word_cnt_n;
    logic valid_p, valid_n;
    
    keccak_core sha_inst (
        .start(valid_in),
        .valid(valid_out),
        .state_in(matrix_p),
        .state_out(matrix_n)    
    );
    
    
endmodule
