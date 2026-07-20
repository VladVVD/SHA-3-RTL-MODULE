`timescale 1ns / 1ps

module tb_sha_3_256();

    logic clk;
    logic rst;
    
    logic [63:0] data_in;
    logic start;
    logic is_last;
    logic [2:0] last_byte_cnt;
    
    logic [255:0] hash_out;
    logic valid_out;

    sha_3_256 uut (
        .clk(clk),
        .rst(rst),
        .data_in(data_in),
        .start(start),
        .is_last(is_last),
        .last_byte_cnt(last_byte_cnt),
        .hash_out(hash_out),
        .valid_out(valid_out)
    );
        
    always #5 clk = ~clk;
    
    initial begin
        $display("Starting");
        
        clk = 0;
        rst = 0;
        start = 0;
        is_last = 0;
        data_in = 0;
        last_byte_cnt = 3'd0;
        
        #20;
        rst = 1'b1;
        #10;
        
        @(posedge clk);
        start = 1'b0; // no data
        data_in = 64'h0;
        is_last = 1'b1;
        last_byte_cnt = 3'd0;

        @(posedge clk);
        is_last = 1'b0;
        
        wait(valid_out == 1'b1);
        
        $display("------------------------------------------------------------------");

        if (hash_out == 256'ha7ffc6f8bf1ed76651c14756a061d662f580ff4de43b49fa82d80a4b80f8434a) begin
            $display("PASS");
            $display("Result: %h", hash_out);
        end else begin
            $display("FAIL");
            $display("Expected: a7ffc6f8bf1ed76651c14756a061d662f580ff4de43b49fa82d80a4b80f8434a");
            $display("Got: %h", hash_out);
        end
        $display("------------------------------------------------------------------");
       
        #50;
        $finish;
    end
endmodule