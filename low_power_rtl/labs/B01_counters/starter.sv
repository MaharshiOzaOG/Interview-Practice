// Lab B01 · YOUR CODE.  Run: ./run.sh B01

// Step 1: 3-bit binary counter
module bin_cnt (input logic clk, rst_n, output logic [2:0] q);
  // TODO
endmodule

// Step 2: 8-bit one-hot ring (reset to 0000_0001, rotate left)
module onehot_cnt (input logic clk, rst_n, output logic [7:0] q);
  // TODO
endmodule

// Step 3: Gray counter (binary inside, Gray output register)
module gray_cnt (input logic clk, rst_n, output logic [2:0] g);
  logic [2:0] bin, bin_next;
  // TODO
endmodule
