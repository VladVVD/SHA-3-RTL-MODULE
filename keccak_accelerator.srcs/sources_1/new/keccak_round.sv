`timescale 1ns / 1ps

typedef logic [4:0][4:0][63:0] keccak_state;

module keccak_round(
    input  keccak_state state_in,
    input logic [63:0] round,
    output keccak_state state_out
    );
    
    keccak_state theta_out;
    
    logic [4:0][63:0] C;
    logic [4:0][63:0] D;
    
    // theta   
    always_comb begin
        for (int x = 0; x < 5; x++) begin
            C[x] = state_in[x][0] ^ state_in[x][1] ^ state_in[x][2] ^ state_in[x][3] ^ state_in[x][4];
        end
        for (int x = 0; x < 5; x++) begin
            automatic logic [63:0] shift = {C[(x+1)%5][62:0], C[(x+1)%5][63]};
            D[x] = C[(x+4)%5] ^ shift;
        end
        for (int x = 0; x < 5; x++) begin
            for (int y = 0; y < 5; y++) begin
                theta_out[x][y] = state_in[x][y] ^ D[x];
            end
        end
    end
    
    keccak_state rho_out;
    
    localparam int RHO_OFFSET[5][5] = '{
        '{0, 36, 3, 41, 18},
        '{1, 44, 10, 45, 2},
        '{62, 6, 43, 15, 61},
        '{28, 55, 25, 21, 56},
        '{27, 20, 39, 8, 14}
    };
    
    // Rho
    always_comb begin
        for (int x = 0; x < 5; x++) begin
            for (int y = 0; y < 5; y++) begin
                int S;
                S = RHO_OFFSET[x][y];
                rho_out[x][y] = (theta_out[x][y] << S) | (theta_out[x][y] >> (64 - S));
            end
        end
    end
    
    keccak_state pi_out;
    
    // Pi
    always_comb begin
        for (int x = 0; x < 5; x++) begin
            for (int y = 0; y < 5; y++) begin
                int x_new, y_new;
                x_new = (x + 3 * y) % 5;
                y_new = x;
                pi_out[x][y] = rho_out[x_new][y_new];
            end
        end
    end
    
    keccak_state chi_out;
    
    // Chi
    always_comb begin
        for (int x = 0; x < 5; x++) begin
            for (int y = 0; y < 5; y++) begin
                chi_out[x][y] = pi_out[x][y] ^ (~pi_out[(x + 1) % 5][y] & pi_out[(x + 2) % 5][y]);
            end
        end
    end
    
    // Iota
    always_comb begin
        state_out = chi_out;
        state_out[0][0] = chi_out[0][0] ^ round;
    end
endmodule
